"""Announcement, Event, Accommodation, Transport — mirrors
student_app/lib/data/models/{announcement,event,accommodation_listing,transport_provider}.dart
field-for-field.
"""

from datetime import datetime
from typing import Literal

from pydantic import BaseModel, Field, model_validator

AccommodationType = Literal["hostel", "rental"]
RoomSharing = Literal["shared", "private", "both"]


class AnnouncementCreate(BaseModel):
    title: str
    description: str
    category: str
    department: str | None = None  # falls back to the publisher's faculty/name
    is_important: bool = False
    image_url: str | None = None
    expires_at: datetime | None = None
    publish_at: datetime | None = None  # null = publish now
    draft_id: str | None = None  # set when publishing resumes a saved draft


class Announcement(BaseModel):
    id: str
    title: str
    description: str
    category: str
    publisher_name: str
    published_at: datetime
    is_important: bool = False
    image_url: str | None = None
    expires_at: datetime | None = None
    publish_at: datetime | None = None


class EventCreate(BaseModel):
    title: str
    description: str
    category: str
    organizer_name: str
    date_time: datetime
    venue: str
    end_date_time: datetime | None = None
    image_url: str | None = None
    capacity: int | None = None
    is_featured: bool = False
    publish_at: datetime | None = None  # null = publish now
    draft_id: str | None = None


class Event(BaseModel):
    id: str
    title: str
    description: str
    category: str
    organizer_name: str
    date_time: datetime
    venue: str
    end_date_time: datetime | None = None
    image_url: str | None = None
    capacity: int | None = None
    registered_count: int = 0
    is_featured: bool = False
    publish_at: datetime | None = None


AccommodationGender = Literal["mixed", "female", "male"]
PhotoLabel = Literal["exterior", "room", "bathroom", "kitchen", "common_area", "compound", "other"]
Amenity = Literal[
    "wifi", "water", "power_backup", "security", "cctv", "fence", "parking",
    "kitchen", "self_contained", "study_room", "laundry", "furnished", "meals",
    "shuttle", "tv",
]
ReportReason = Literal["scam", "wrong_info", "unavailable", "inappropriate", "other"]


class RoomOption(BaseModel):
    """One kind of room in a listing, e.g. "Double room, 2 per room"."""

    label: str = Field(min_length=1, max_length=60)
    occupants: int = Field(default=1, ge=1, le=8)
    price: int = Field(ge=0)
    available: int | None = Field(default=None, ge=0)  # null = not stated
    self_contained: bool = False


class _AccommodationDetails(BaseModel):
    """Fields shared by create, update and the response."""

    image_urls: list[str] = Field(default=[], max_length=30)
    image_labels: list[PhotoLabel] = []
    amenities: list[Amenity] = []
    room_options: list[RoomOption] = Field(default=[], max_length=10)
    gender_policy: AccommodationGender = "mixed"
    distance_km: float | None = Field(default=None, ge=0, le=100)
    map_url: str | None = Field(default=None, max_length=500)
    whatsapp_phone: str | None = None
    bills_included: bool = False
    deposit: int | None = Field(default=None, ge=0)
    house_rules: str | None = Field(default=None, max_length=2000)

    @model_validator(mode="after")
    def _align_labels(self):
        # One label per photo: pad missing ones with "other", drop extras.
        n = len(self.image_urls)
        self.image_labels = (list(self.image_labels) + ["other"] * n)[:n]
        self.amenities = list(dict.fromkeys(self.amenities))
        return self


class AccommodationCreate(_AccommodationDetails):
    name: str
    type: AccommodationType
    location: str
    price: int = Field(default=0, ge=0)  # derived from room_options when given
    is_gazetted: bool = False
    room_sharing: RoomSharing = "shared"
    contact_phone: str
    description: str | None = None
    is_available: bool = True
    draft_id: str | None = None


class AccommodationUpdate(BaseModel):
    """Partial update by the listing's owner — only fields sent are changed."""

    name: str | None = None
    type: AccommodationType | None = None
    location: str | None = None
    price: int | None = Field(default=None, ge=0)
    is_gazetted: bool | None = None
    room_sharing: RoomSharing | None = None
    contact_phone: str | None = None
    description: str | None = None
    is_available: bool | None = None
    image_urls: list[str] | None = Field(default=None, max_length=30)
    image_labels: list[PhotoLabel] | None = None
    amenities: list[Amenity] | None = None
    room_options: list[RoomOption] | None = Field(default=None, max_length=10)
    gender_policy: AccommodationGender | None = None
    distance_km: float | None = Field(default=None, ge=0, le=100)
    map_url: str | None = Field(default=None, max_length=500)
    whatsapp_phone: str | None = None
    bills_included: bool | None = None
    deposit: int | None = Field(default=None, ge=0)
    house_rules: str | None = Field(default=None, max_length=2000)


class Accommodation(_AccommodationDetails):
    id: str
    name: str
    type: AccommodationType
    location: str
    price: int
    is_gazetted: bool = False
    room_sharing: RoomSharing = "shared"
    contact_phone: str
    description: str | None = None
    publisher_name: str | None = None
    publisher_id: str | None = None
    is_available: bool = True
    rating: float = 0
    rating_count: int = 0
    created_at: datetime | None = None
    updated_at: datetime | None = None


class AccommodationReview(BaseModel):
    user_id: str
    user_name: str | None = None
    stars: int
    comment: str | None = None
    updated_at: datetime | None = None


class AccommodationReviewRequest(BaseModel):
    stars: int = Field(ge=1, le=5)
    comment: str | None = Field(default=None, max_length=600)


class AccommodationReportRequest(BaseModel):
    reason: ReportReason
    details: str | None = Field(default=None, max_length=600)


class TransportProviderCreate(BaseModel):
    name: str
    phone_number: str
    contact_person: str | None = None
    operating_hours: str | None = None
    service_areas: list[str] = []
    image_url: str | None = None
    draft_id: str | None = None


class TransportProvider(BaseModel):
    id: str
    name: str
    phone_number: str
    service_type: str = "boda"
    contact_person: str | None = None
    operating_hours: str | None = None
    service_areas: list[str] = []
    image_url: str | None = None
    is_verified: bool = False
    rating: float = 0
    rating_count: int = 0


class BusSchedule(BaseModel):
    id: str
    route_name: str
    departure_point: str
    destination: str
    departure_time: str
    estimated_duration_minutes: int
    operating_days: str
    status: str = "active"
    notes: str | None = None
