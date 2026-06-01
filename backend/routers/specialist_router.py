import uuid
from datetime import date, datetime, timezone

from fastapi import APIRouter, Depends, HTTPException, Query, WebSocket, WebSocketDisconnect, status
from jose import JWTError
from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from auth import create_access_token, decode_token, hash_password, verify_password
from connection_manager import manager
from database import get_db
from metrics import calculate_metrics, evaluate
from models import PulseReading, Specialist, SpecialistPatient, User, UserProfileData
from metrics import ProfileData
from schemas import (
    AddPatientRequest,
    PatientMetricsResponse,
    PulseOut,
    SpecialistLoginRequest,
    SpecialistTokenResponse,
    TrackedPatientOut,
)

router = APIRouter(tags=["specialist"])


# ── Specialist auth ───────────────────────────────────────────────────────────

@router.post("/specialist/register", response_model=SpecialistTokenResponse, status_code=201)
async def specialist_register(body: SpecialistLoginRequest, db: AsyncSession = Depends(get_db)):
    existing = await db.scalar(select(Specialist).where(Specialist.email == body.email))
    if existing:
        raise HTTPException(status.HTTP_409_CONFLICT, "Email already registered")
    sp = Specialist(email=body.email, password_hash=hash_password(body.password))
    db.add(sp)
    await db.commit()
    await db.refresh(sp)
    return SpecialistTokenResponse(
        access_token=create_access_token(str(sp.id), role="specialist"),
        specialist_id=sp.id,
    )


@router.post("/specialist/login", response_model=SpecialistTokenResponse)
async def specialist_login(body: SpecialistLoginRequest, db: AsyncSession = Depends(get_db)):
    sp = await db.scalar(select(Specialist).where(Specialist.email == body.email))
    if not sp or not verify_password(body.password, sp.password_hash):
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Invalid credentials")
    return SpecialistTokenResponse(
        access_token=create_access_token(str(sp.id), role="specialist"),
        specialist_id=sp.id,
    )


# ── Dependency ────────────────────────────────────────────────────────────────

from fastapi import Header


async def get_specialist_id(
    authorization: str | None = Header(default=None),
) -> uuid.UUID:
    if not authorization or not authorization.startswith("Bearer "):
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Missing token")
    try:
        payload = decode_token(authorization.removeprefix("Bearer ").strip())
        if payload.get("role") != "specialist":
            raise JWTError
        return uuid.UUID(payload["sub"])
    except (JWTError, ValueError):
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Invalid token")


def _today_start() -> datetime:
    return datetime.combine(date.today(), datetime.min.time()).replace(tzinfo=timezone.utc)


async def _load_profile(user_id: uuid.UUID, db: AsyncSession) -> ProfileData | None:
    row = await db.scalar(select(UserProfileData).where(UserProfileData.user_id == user_id))
    if not row:
        return None
    return ProfileData(
        gender=row.gender,
        age=row.age,
        height_cm=row.height_cm,
        weight_kg=row.weight_kg,
        smokes=row.smokes,
        alcohol=row.alcohol,
        low_activity=row.low_activity,
    )


# ── Patient metrics ───────────────────────────────────────────────────────────

@router.get("/patients/{user_id}/metrics", response_model=PatientMetricsResponse)
async def patient_metrics(
    user_id: uuid.UUID,
    _: uuid.UUID = Depends(get_specialist_id),
    db: AsyncSession = Depends(get_db),
):
    readings = (
        await db.scalars(
            select(PulseReading)
            .where(PulseReading.user_id == user_id, PulseReading.recorded_at >= _today_start())
            .order_by(PulseReading.recorded_at)
        )
    ).all()

    metrics = calculate_metrics(readings)
    profile = await _load_profile(user_id, db)
    assessment = evaluate(metrics, profile)
    latest = readings[-1].bpm if readings else None

    return PatientMetricsResponse(
        user_id=user_id,
        date=date.today().isoformat(),
        metrics=metrics,
        assessment=assessment,
        latest_bpm=latest,
    )


@router.get("/patients/{user_id}/readings", response_model=list[PulseOut])
async def patient_readings(
    user_id: uuid.UUID,
    limit: int = Query(default=100, le=500),
    _: uuid.UUID = Depends(get_specialist_id),
    db: AsyncSession = Depends(get_db),
):
    result = await db.scalars(
        select(PulseReading)
        .where(PulseReading.user_id == user_id)
        .order_by(PulseReading.recorded_at.desc())
        .limit(limit)
    )
    return result.all()


# ── Tracked patients list ─────────────────────────────────────────────────────

@router.post("/specialist/patients/{user_id}", status_code=201)
async def add_tracked_patient(
    user_id: uuid.UUID,
    body: AddPatientRequest,
    specialist_id: uuid.UUID = Depends(get_specialist_id),
    db: AsyncSession = Depends(get_db),
):
    patient = await db.scalar(select(User).where(User.id == user_id))
    if not patient:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Patient not found")
    existing = await db.scalar(
        select(SpecialistPatient).where(
            SpecialistPatient.specialist_id == specialist_id,
            SpecialistPatient.patient_id == user_id,
        )
    )
    if existing:
        return {"detail": "Already tracked"}
    db.add(SpecialistPatient(specialist_id=specialist_id, patient_id=user_id, notes=body.notes))
    await db.commit()
    return {"detail": "Added"}


@router.get("/specialist/patients", response_model=list[TrackedPatientOut])
async def list_tracked_patients(
    specialist_id: uuid.UUID = Depends(get_specialist_id),
    db: AsyncSession = Depends(get_db),
):
    sp_rows = (
        await db.scalars(
            select(SpecialistPatient)
            .where(SpecialistPatient.specialist_id == specialist_id)
            .order_by(SpecialistPatient.added_at)
        )
    ).all()

    if not sp_rows:
        return []

    patient_ids = [r.patient_id for r in sp_rows]

    rn = func.row_number().over(
        partition_by=PulseReading.user_id,
        order_by=PulseReading.recorded_at.desc(),
    ).label("rn")
    subq = (
        select(PulseReading.user_id, PulseReading.bpm, PulseReading.recorded_at, rn)
        .where(PulseReading.user_id.in_(patient_ids))
        .subquery()
    )
    latest_rows = (await db.execute(select(subq).where(subq.c.rn == 1))).all()
    latest_map = {row.user_id: row for row in latest_rows}

    return [
        TrackedPatientOut(
            patient_id=r.patient_id,
            notes=r.notes,
            added_at=r.added_at,
            latest_bpm=latest_map[r.patient_id].bpm if r.patient_id in latest_map else None,
            latest_recorded_at=latest_map[r.patient_id].recorded_at if r.patient_id in latest_map else None,
        )
        for r in sp_rows
    ]


@router.delete("/specialist/patients/{user_id}", status_code=204)
async def remove_tracked_patient(
    user_id: uuid.UUID,
    specialist_id: uuid.UUID = Depends(get_specialist_id),
    db: AsyncSession = Depends(get_db),
):
    row = await db.scalar(
        select(SpecialistPatient).where(
            SpecialistPatient.specialist_id == specialist_id,
            SpecialistPatient.patient_id == user_id,
        )
    )
    if not row:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Not tracked")
    await db.delete(row)
    await db.commit()


# ── WebSocket realtime ────────────────────────────────────────────────────────

@router.websocket("/ws/patients/{user_id}")
async def patient_ws(
    user_id: uuid.UUID,
    ws: WebSocket,
    token: str = Query(...),
    db: AsyncSession = Depends(get_db),
):
    try:
        payload = decode_token(token)
        if payload.get("role") != "specialist":
            await ws.close(code=4001)
            return
    except JWTError:
        await ws.close(code=4001)
        return

    uid_str = str(user_id)
    await manager.connect(uid_str, ws)

    # send current metrics snapshot on connection
    readings = (
        await db.scalars(
            select(PulseReading)
            .where(PulseReading.user_id == user_id, PulseReading.recorded_at >= _today_start())
            .order_by(PulseReading.recorded_at)
        )
    ).all()
    metrics = calculate_metrics(readings)
    profile = await _load_profile(user_id, db)
    assessment = evaluate(metrics, profile)
    import json
    await ws.send_text(json.dumps({
        "type": "snapshot",
        "metrics": metrics.model_dump(),
        "assessment": assessment.model_dump(),
        "latest_bpm": readings[-1].bpm if readings else None,
    }))

    try:
        while True:
            await ws.receive_text()  # keep connection alive; client can send pings
    except WebSocketDisconnect:
        await manager.disconnect(uid_str, ws)
