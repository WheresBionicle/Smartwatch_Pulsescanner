import uuid
from datetime import datetime

from pydantic import BaseModel, EmailStr


# ── Auth ──────────────────────────────────────────────────────────────────────

class RegisterRequest(BaseModel):
    email: EmailStr
    password: str


class LoginRequest(BaseModel):
    email: EmailStr
    password: str


class TokenResponse(BaseModel):
    access_token: str
    refresh_token: str
    token_type: str = "bearer"
    user_id: uuid.UUID


class RefreshRequest(BaseModel):
    refresh_token: str


class AccessTokenResponse(BaseModel):
    access_token: str
    token_type: str = "bearer"


# ── Pulse ─────────────────────────────────────────────────────────────────────

class PulseIn(BaseModel):
    bpm: int
    source: str | None = None
    recorded_at: datetime


class PulseOut(BaseModel):
    id: int
    bpm: int
    source: str | None
    recorded_at: datetime

    model_config = {"from_attributes": True}


# ── Metrics (computed on backend) ─────────────────────────────────────────────

class PulseMetricsOut(BaseModel):
    count: int
    average: float
    median: float
    min: int
    max: int
    outlier_count: int
    outlier_percent: float
    hrv_sdnn: float


class AssessmentOut(BaseModel):
    score: int
    label: str
    recommendation: str
    hrv_reference: float | None = None   # personal expected SDNN (ms)
    hrv_ratio: float | None = None       # measured SDNN / expected


class PatientMetricsResponse(BaseModel):
    user_id: uuid.UUID
    date: str
    metrics: PulseMetricsOut
    assessment: AssessmentOut
    latest_bpm: int | None


# ── Specialist ────────────────────────────────────────────────────────────────

class SpecialistLoginRequest(BaseModel):
    email: EmailStr
    password: str


class SpecialistTokenResponse(BaseModel):
    access_token: str
    token_type: str = "bearer"
    specialist_id: uuid.UUID


# ── User profile ──────────────────────────────────────────────────────────────

class ProfileIn(BaseModel):
    gender: str
    age: int
    height_cm: float
    weight_kg: float
    smokes: bool
    alcohol: bool
    low_activity: bool


class ProfileOut(ProfileIn):
    user_id: uuid.UUID
    updated_at: datetime


# ── Tracked patients (specialist) ─────────────────────────────────────────────

class AddPatientRequest(BaseModel):
    notes: str | None = None


class TrackedPatientOut(BaseModel):
    patient_id: uuid.UUID
    notes: str | None
    added_at: datetime
    latest_bpm: int | None
    latest_recorded_at: datetime | None


# ── WebSocket message ─────────────────────────────────────────────────────────

class WsMessage(BaseModel):
    bpm: int
    source: str | None
    recorded_at: datetime
