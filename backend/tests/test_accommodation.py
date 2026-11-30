"""Accommodation: richer listings, filters/sorting, owner edits, reviews and
reports, against the same tiny in-memory Supabase as the booking tests."""

import pytest

from app.api.v1 import accommodation as accommodation_module
from app.services import audit as audit_module
from app.services import notify as notify_module
from app.services import publisher_service as publisher_module
from app.services import table_repo as table_repo_module
from tests.test_booking_rating_services import _Db


def _listing(id, **extra):
    return {
        "id": id, "name": f"Hostel {id}", "type": "hostel", "location": "Main Gate",
        "price": 500000, "contact_phone": "0700", "is_available": True, "is_gazetted": False,
        "image_urls": [], "image_labels": [], "amenities": [], "room_options": [],
        "gender_policy": "mixed", "distance_km": None, "rating": 0, "rating_count": 0,
        "publisher_id": "p1", "created_at": "2026-10-01T00:00:00+00:00", **extra,
    }


@pytest.fixture
def db(monkeypatch):
    d = _Db()
    d.tables["accommodation_listings"] = [
        _listing(
            "a1", price=400000, is_gazetted=True, gender_policy="female", distance_km=0.5,
            amenities=["wifi", "water", "security"], image_urls=["u1"], image_labels=["room"],
            room_options=[
                {"label": "Single", "occupants": 1, "price": 900000, "available": 2},
                {"label": "Double", "occupants": 2, "price": 400000, "available": 0},
            ],
            rating=4.5, rating_count=4, created_at="2026-10-02T00:00:00+00:00",
        ),
        _listing("a2", price=300000, gender_policy="male", distance_km=2.0, amenities=["wifi"]),
        _listing("a3", type="rental", price=700000, is_available=False, distance_km=1.0,
                 publisher_id=None, created_at="2026-10-03T00:00:00+00:00"),
    ]
    d.tables["profiles"] = [
        {"id": "s1", "name": "Student", "role": "student"},
        {"id": "p1", "name": "Pub", "role": "publisher"},
        {"id": "ad1", "name": "Admin", "role": "admin"},
    ]
    d.tables["publisher_submissions"] = [
        {"id": "sub3", "type": "accommodation", "content_id": "a3", "status": "published",
         "publisher_id": "p2", "title": "Hostel a3"},
    ]
    for mod in (accommodation_module, notify_module, publisher_module, table_repo_module, audit_module):
        monkeypatch.setattr(mod, "get_supabase_admin", lambda: d, raising=False)
    monkeypatch.setattr(notify_module.fcm, "is_configured", lambda: False)
    return d


def _ids(res):
    assert res.status_code == 200, res.text
    return [i["id"] for i in res.json()]


# ── listing, filters, sorting ────────────────────────────────────────────
def test_recommended_puts_available_and_gazetted_first(client, db):
    assert _ids(client.get("/api/v1/accommodation")) == ["a1", "a2", "a3"]


def test_gender_filter_keeps_mixed_listings(client, db):
    assert _ids(client.get("/api/v1/accommodation?gender=female")) == ["a1", "a3"]


def test_price_filter_matches_room_types_not_just_the_cheapest(client, db):
    # a1's single room is 900k, so a "single under 500k" search skips it.
    assert _ids(client.get("/api/v1/accommodation?occupants=1&max_price=500000")) == []
    assert _ids(client.get("/api/v1/accommodation?occupants=1&min_price=800000")) == ["a1"]
    assert _ids(client.get("/api/v1/accommodation?max_price=350000")) == ["a2"]
    assert _ids(client.get("/api/v1/accommodation?min_price=500000&max_price=800000")) == ["a3"]


def test_available_filter_requires_a_free_matching_room(client, db):
    assert _ids(client.get("/api/v1/accommodation?occupants=2&available_only=true")) == []
    assert _ids(client.get("/api/v1/accommodation?max_price=450000&available_only=true")) == ["a2"]


def test_amenities_must_all_match(client, db):
    assert _ids(client.get("/api/v1/accommodation?amenities=wifi,water")) == ["a1"]
    assert _ids(client.get("/api/v1/accommodation?amenities=wifi")) == ["a1", "a2"]


def test_available_gazetted_and_distance_filters(client, db):
    assert _ids(client.get("/api/v1/accommodation?available_only=true")) == ["a1", "a2"]
    assert _ids(client.get("/api/v1/accommodation?gazetted_only=true")) == ["a1"]
    assert _ids(client.get("/api/v1/accommodation?max_distance_km=1")) == ["a1", "a3"]


@pytest.mark.parametrize(
    "sort,expected",
    [
        ("price_asc", ["a2", "a1", "a3"]),
        ("price_desc", ["a3", "a1", "a2"]),
        ("newest", ["a3", "a1", "a2"]),
        ("rating", ["a1", "a2", "a3"]),
        ("distance", ["a1", "a3", "a2"]),
    ],
)
def test_sorting(client, db, sort, expected):
    assert _ids(client.get(f"/api/v1/accommodation?sort={sort}")) == expected


def test_old_rows_without_labels_get_one_label_per_photo(client, db):
    db.tables["accommodation_listings"].append(
        _listing("a4", image_urls=["x", "y"], image_labels=[])
    )
    res = client.get("/api/v1/accommodation/a4")
    assert res.json()["image_labels"] == ["other", "other"]


# ── create & edit ────────────────────────────────────────────────────────
NEW = {
    "name": "Sunrise", "type": "hostel", "location": "Arapai", "contact_phone": "0700",
    "image_urls": ["a", "b", "c"], "image_labels": ["exterior"],
    "amenities": ["wifi", "wifi", "water"],
    "room_options": [
        {"label": "Single", "occupants": 1, "price": 800000},
        {"label": "Triple", "occupants": 3, "price": 450000, "available": 5},
    ],
}


def test_create_derives_price_owner_and_labels(client, as_role, db):
    as_role("publisher", "p1")
    res = client.post("/api/v1/accommodation", json=NEW)
    assert res.status_code == 200, res.text
    body = res.json()
    assert body["price"] == 450000
    assert body["publisher_id"] == "p1"
    assert body["image_labels"] == ["exterior", "other", "other"]
    assert body["amenities"] == ["wifi", "water"]
    assert body["is_gazetted"] is False


def test_publishers_cannot_claim_university_registration(client, as_role, db):
    as_role("publisher", "p1")
    res = client.post("/api/v1/accommodation", json={**NEW, "is_gazetted": True})
    assert res.json()["is_gazetted"] is False
    res = client.patch("/api/v1/accommodation/a1", json={"is_gazetted": False})
    assert res.json()["is_gazetted"] is True


def test_admin_can_confirm_or_remove_registration(client, as_role, db):
    as_role("student", "s1")
    url = "/api/v1/admin/accommodation/a2/gazetted"
    assert client.patch(url, json={"is_verified": True}).status_code == 403
    as_role("minor_admin", "ad1")
    res = client.patch(url, json={"is_verified": True})
    assert res.status_code == 200, res.text
    assert res.json()["is_gazetted"] is True
    assert db.tables["audit_log"][-1]["action"] == "verify_toggle"


def test_create_rejects_unknown_amenity(client, as_role, db):
    as_role("publisher", "p1")
    bad = {**NEW, "amenities": ["swimming_pool"]}
    assert client.post("/api/v1/accommodation", json=bad).status_code == 422


def test_owner_can_mark_listing_full(client, as_role, db):
    as_role("publisher", "p1")
    res = client.patch("/api/v1/accommodation/a1", json={"is_available": False})
    assert res.status_code == 200
    assert res.json()["is_available"] is False
    assert "updated_at" in db.tables["accommodation_listings"][0]


def test_edit_recomputes_price_from_rooms(client, as_role, db):
    as_role("publisher", "p1")
    res = client.patch(
        "/api/v1/accommodation/a1",
        json={"room_options": [{"label": "Single", "occupants": 1, "price": 650000}]},
    )
    assert res.json()["price"] == 650000


def test_non_owner_cannot_edit(client, as_role, db):
    as_role("publisher", "someone-else")
    assert client.patch("/api/v1/accommodation/a1", json={"name": "x"}).status_code == 403


def test_owner_of_old_listing_found_through_submissions(client, as_role, db):
    as_role("publisher", "p2")
    res = client.patch("/api/v1/accommodation/a3", json={"name": "Renamed"})
    assert res.status_code == 200
    assert db.tables["publisher_submissions"][0]["title"] == "Renamed"


# ── reviews ──────────────────────────────────────────────────────────────
def test_review_calls_rpc_with_reviewer_name(client, as_role, db):
    db.rpc_result = {"status": "ok", "rating": 4.0, "rating_count": 5}
    as_role("student", "s1")
    res = client.post("/api/v1/accommodation/a1/reviews", json={"stars": 4, "comment": "  Quiet  "})
    assert res.json() == {"rating": 4.0, "rating_count": 5, "my_stars": 4}
    fn, params = db.rpc_calls[0]
    assert fn == "rate_accommodation"
    assert params["p_user_name"] == "Test User"
    assert params["p_comment"] == "Quiet"


def test_cannot_review_own_listing(client, as_role, db):
    as_role("publisher", "p1")
    assert client.post("/api/v1/accommodation/a1/reviews", json={"stars": 5}).status_code == 403
    as_role("publisher", "p2")
    assert client.post("/api/v1/accommodation/a3/reviews", json={"stars": 5}).status_code == 403


def test_review_requires_login(client, db):
    assert client.post("/api/v1/accommodation/a1/reviews", json={"stars": 5}).status_code in (401, 403)


def test_list_reviews(client, db):
    db.tables["accommodation_reviews"] = [
        {"listing_id": "a1", "user_id": "s1", "user_name": "Student", "stars": 5, "comment": "Great"},
        {"listing_id": "a2", "user_id": "s1", "user_name": "Student", "stars": 1},
    ]
    res = client.get("/api/v1/accommodation/a1/reviews")
    assert [r["stars"] for r in res.json()] == [5]


# ── reports ──────────────────────────────────────────────────────────────
def test_report_notifies_admins_once(client, as_role, db):
    as_role("student", "s1")
    body = {"reason": "scam", "details": "Asked for money before viewing"}
    assert client.post("/api/v1/accommodation/a1/report", json=body).status_code == 204
    assert client.post("/api/v1/accommodation/a1/report", json=body).status_code == 204
    assert len(db.tables["accommodation_reports"]) == 1
    notes = db.tables["notifications"]
    assert [n["user_id"] for n in notes] == ["ad1"]
    assert notes[0]["type"] == "accommodation" and notes[0]["related_id"] == "a1"


def test_report_rejects_unknown_reason(client, as_role, db):
    as_role("student", "s1")
    assert client.post("/api/v1/accommodation/a1/report", json={"reason": "meh"}).status_code == 422
