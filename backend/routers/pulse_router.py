import uuid
from datetime import date, datetime, timezone

from fastapi import APIRouter, Depends, HTTPException, status
from jose import JWTError
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from auth import decode_token
from connection_manager import manager
from database import get_db
from models import PulseReading
from schemas import PulseIn, PulseOut, WsMessage

router = APIRouter(prefix="/pulse", tags=["pulse"])


async def _current_user_id(
    authorization: str | None = None,
    db: AsyncSession = Depends(get_db),
) -> uuid.UUID:
    from fastapi import Header
    raise NotImplementedError  # replaced by dependency below


async def _get_user_id(
    db: AsyncSession = Depends(get_db),
    authorization: str | None = None,
) -> uuid.UUID:
    """Extract user UUID from Bearer token."""
    if not authorization or not authorization.startswith("Bearer "):
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Missing token")
    try:
        payload = decode_token(authorization.removeprefix("Bearer ").strip())
        if payload.get("role") != "user":
            raise JWTError
        return uuid.UUID(payload["sub"])
    except (JWTError, ValueError):
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Invalid token")


from fastapi import Header


async def get_user_id(
    authorization: str | None = Header(default=None),
) -> uuid.UUID:
    if not authorization or not authorization.startswith("Bearer "):
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Missing token")
    try:
        payload = decode_token(authorization.removeprefix("Bearer ").strip())
        if payload.get("role") != "user":
            raise JWTError
        return uuid.UUID(payload["sub"])
    except (JWTError, ValueError):
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Invalid token")


@router.post("", status_code=status.HTTP_201_CREATED)
async def add_pulse(
    body: PulseIn,
    user_id: uuid.UUID = Depends(get_user_id),
    db: AsyncSession = Depends(get_db),
):
    reading = PulseReading(
        user_id=user_id,
        bpm=body.bpm,
        source=body.source,
        recorded_at=body.recorded_at,
    )
    db.add(reading)
    await db.commit()

    # broadcast to any specialist WebSocket watching this user
    msg = WsMessage(bpm=body.bpm, source=body.source, recorded_at=body.recorded_at)
    await manager.broadcast(str(user_id), msg.model_dump_json())

    return {"status": "ok"}


@router.get("/today", response_model=list[PulseOut])
async def get_today(
    user_id: uuid.UUID = Depends(get_user_id),
    db: AsyncSession = Depends(get_db),
):
    today_start = datetime.combine(date.today(), datetime.min.time()).replace(
        tzinfo=timezone.utc
    )
    result = await db.scalars(
        select(PulseReading)
        .where(PulseReading.user_id == user_id, PulseReading.recorded_at >= today_start)
        .order_by(PulseReading.recorded_at)
    )
    return result.all()
