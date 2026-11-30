from datetime import datetime, timezone
from typing import Literal

from fastapi import APIRouter, Depends, HTTPException, Query, status

from app.core.security import get_current_user, require_publisher
from app.core.supabase_client import get_supabase_admin
from app.schemas.content import (
    Accommodation,
    AccommodationCreate,
    AccommodationGender,
    AccommodationReportRequest,
    AccommodationReview,
    AccommodationReviewRequest,
    AccommodationType,
    AccommodationUpdate,
)
from app.schemas.booking import RatingResult
from app.schemas.user import UserProfile
from app.services.notify import notify_users
from app.services.publisher_service import record_publish, remove_own_content, submissions_repo
from app.services.table_repo import TableRepo

router = APIRouter(prefix="/accommodation", tags=["accommodation"])
repo = TableRepo("accommodation_listings")

AccommodationSort = Literal["recommended", "price_asc", "price_desc", "newest", "rating", "distance"]

_REPORT_REASONS = {
    "scam": "Looks like a scam",
    "wrong_info": "Wrong price, photos or details",
    "unavailable": "No longer available",
    "inappropriate": "Inappropriate content",
    "other": "Other",
}


def _min_price(room_options: list[dict], fallback: int) -> int:
    prices = [r["price"] for r in room_options if r.get("price")]
    return min(prices) if prices else fallback


def _matches(
    item: dict,
    *,
    gender: str | None,
    min_price: int | None,
    max_price: int | None,
    occupants: int | None,
    amenities: list[str],
    available_only: bool,
    gazetted_only: bool,
    max_distance_km: float | None,
) -> bool:
    if gender and item.get("gender_policy", "mixed") not in (gender, "mixed"):
        return False
    rooms = item.get("room_options") or []
    # Price and room size are checked per room type when the listing has them,
    # so "single room under 500k" doesn't match a hostel whose only cheap
    # option is a 4-person room.
    candidates = [r for r in rooms if occupants is None or r.get("occupants") == occupants]
    if occupants is not None and not candidates:
        return False
    if available_only and rooms:
        candidates = [r for r in candidates if r.get("available") is None or r["available"] > 0]
        if not candidates:
            return False
    prices = [r["price"] for r in candidates] if candidates else [item.get("price", 0)]
    if not any(
        (min_price is None or p >= min_price) and (max_price is None or p <= max_price)
        for p in prices
    ):
        return False
    if amenities and not set(amenities) <= set(item.get("amenities") or []):
        return False
    if available_only and not item.get("is_available", True):
        return False
    if gazetted_only and not item.get("is_gazetted"):
        return False
    if max_distance_km is not None:
        distance = item.get("distance_km")
        if distance is None or float(distance) > max_distance_km:
            return False
    return True


def _sorted(items: list[dict], sort: str) -> list[dict]:
    def created(i: dict) -> str:
        return str(i.get("created_at") or "")

    if sort == "price_asc":
        return sorted(items, key=lambda i: i.get("price", 0))
    if sort == "price_desc":
        return sorted(items, key=lambda i: -i.get("price", 0))
    if sort == "newest":
        return sorted(items, key=created, reverse=True)
    if sort == "rating":
        return sorted(items, key=lambda i: (-float(i.get("rating") or 0), -(i.get("rating_count") or 0)))
    if sort == "distance":
        return sorted(
            items,
            key=lambda i: float(i["distance_km"]) if i.get("distance_km") is not None else float("inf"),
        )
    # recommended: rooms still free first, then university-gazetted, then
    # listings with photos, then newest.
    items = sorted(items, key=created, reverse=True)
    return sorted(
        items,
        key=lambda i: (
            not i.get("is_available", True),
            not i.get("is_gazetted"),
            not i.get("image_urls"),
        ),
    )


@router.get("", response_model=list[Accommodation])
def list_accommodation(
    type: AccommodationType | None = None,
    gender: AccommodationGender | None = None,
    min_price: int | None = Query(default=None, ge=0),
    max_price: int | None = Query(default=None, ge=0),
    occupants: int | None = Query(default=None, ge=1, le=8),
    amenities: str | None = Query(default=None, description="Comma-separated amenity keys; all must match"),
    available_only: bool = False,
    gazetted_only: bool = False,
    max_distance_km: float | None = Query(default=None, ge=0),
    sort: AccommodationSort = "recommended",
) -> list[dict]:
    """Filtering happens here rather than in PostgREST: a campus has tens of
    listings, not thousands, and room-level price matching needs the jsonb."""
    items = repo.list(order_by="id", desc=True, type=type)
    wanted = [a.strip() for a in (amenities or "").split(",") if a.strip()]
    items = [
        i
        for i in items
        if _matches(
            i,
            gender=gender,
            min_price=min_price,
            max_price=max_price,
            occupants=occupants,
            amenities=wanted,
            available_only=available_only,
            gazetted_only=gazetted_only,
            max_distance_km=max_distance_km,
        )
    ]
    return _sorted(items, sort)


@router.get("/{id}", response_model=Accommodation)
def get_accommodation(id: str) -> dict:
    return repo.get(id)


@router.post("", response_model=Accommodation)
def create_accommodation(
    body: AccommodationCreate, user: UserProfile = Depends(require_publisher)
) -> dict:
    """Publishes immediately, unverified/gazetted status as submitted — an
    admin can still remove it later (§5.1)."""
    payload = body.model_dump(mode="json", exclude={"draft_id"})
    # Gazetted is a university assertion; publisher supplied values are never trusted.
    payload["is_gazetted"] = False
    payload["price"] = _min_price(payload["room_options"], payload["price"])
    payload["publisher_name"] = user.faculty or user.name
    payload["publisher_id"] = user.id
    created = repo.create(payload)
    record_publish(
        publisher_id=user.id,
        publisher_name=payload["publisher_name"],
        type="accommodation",
        title=created["name"],
        content_id=created["id"],
        draft_id=body.draft_id,
    )
    return created


def _is_owner(listing: dict, user_id: str) -> bool:
    if listing.get("publisher_id"):
        return listing["publisher_id"] == user_id
    # Listings from before publisher_id existed: fall back to the submissions log.
    return bool(
        submissions_repo.list(content_id=listing["id"], publisher_id=user_id, type="accommodation")
    )


@router.patch("/{id}", response_model=Accommodation)
def update_accommodation(
    id: str, body: AccommodationUpdate, user: UserProfile = Depends(get_current_user)
) -> dict:
    """The owner editing their listing, including marking it full/available."""
    listing = repo.get(id)
    if not _is_owner(listing, user.id):
        raise HTTPException(status.HTTP_403_FORBIDDEN, "You can only edit your own listings.")
    changes = body.model_dump(mode="json", exclude_unset=True)
    changes.pop("is_gazetted", None)
    if "image_urls" in changes:
        n = len(changes["image_urls"])
        labels = changes.get("image_labels", listing.get("image_labels") or [])
        changes["image_labels"] = (list(labels) + ["other"] * n)[:n]
    if "amenities" in changes:
        changes["amenities"] = list(dict.fromkeys(changes["amenities"]))
    if "room_options" in changes or "price" in changes:
        rooms = changes.get("room_options", listing.get("room_options") or [])
        changes["price"] = _min_price(rooms, changes.get("price", listing.get("price", 0)))
    if not changes:
        return listing
    changes["updated_at"] = datetime.now(timezone.utc).isoformat()
    updated = repo.update(id, changes)
    if "name" in changes:
        for s in submissions_repo.list(content_id=id, type="accommodation"):
            submissions_repo.update(s["id"], {"title": changes["name"]})
    return updated


@router.delete("/{id}", status_code=204)
def delete_accommodation(id: str, user: UserProfile = Depends(get_current_user)) -> None:
    remove_own_content(user.id, "accommodation", id)


@router.get("/{id}/reviews", response_model=list[AccommodationReview])
def list_reviews(id: str) -> list[dict]:
    return (
        get_supabase_admin()
        .table("accommodation_reviews")
        .select("user_id, user_name, stars, comment, updated_at")
        .eq("listing_id", id)
        .order("updated_at", desc=True)
        .execute()
        .data
    )


@router.post("/{id}/reviews", response_model=RatingResult)
def review_accommodation(
    id: str, body: AccommodationReviewRequest, user: UserProfile = Depends(get_current_user)
) -> dict:
    """One review per user per listing; reviewing again replaces it."""
    listing = repo.get(id)
    if _is_owner(listing, user.id):
        raise HTTPException(status.HTTP_403_FORBIDDEN, "You can't review your own listing.")
    comment = (body.comment or "").strip() or None
    result = (
        get_supabase_admin()
        .rpc(
            "rate_accommodation",
            {
                "p_listing_id": id,
                "p_user_id": user.id,
                "p_user_name": user.name,
                "p_stars": body.stars,
                "p_comment": comment,
            },
        )
        .execute()
        .data
    )
    if result["status"] == "not_found":
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Listing not found")
    return {"rating": result["rating"], "rating_count": result["rating_count"], "my_stars": body.stars}


@router.post("/{id}/report", status_code=204)
def report_accommodation(
    id: str, body: AccommodationReportRequest, user: UserProfile = Depends(get_current_user)
) -> None:
    """Flags a listing for the admins, who can then remove it through the
    normal moderation flow. Repeat reports from the same user are ignored."""
    listing = repo.get(id)
    db = get_supabase_admin()
    already = (
        db.table("accommodation_reports").select("id")
        .eq("listing_id", id).eq("reporter_id", user.id).execute().data
    )
    if already:
        return
    db.table("accommodation_reports").insert(
        {"listing_id": id, "reporter_id": user.id, "reason": body.reason, "details": body.details}
    ).execute()
    admins = [
        r["id"]
        for role in ("admin", "minor_admin")
        for r in db.table("profiles").select("id").eq("role", role).execute().data
    ]
    if admins:
        detail = f" — {body.details}" if body.details else ""
        notify_users(
            admins,
            title="Accommodation listing reported",
            body=f"\"{listing['name']}\": {_REPORT_REASONS[body.reason]}{detail}",
            type="accommodation",
            related_id=id,
        )
