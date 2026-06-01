import uuid

from fastapi import APIRouter, Depends, Header, HTTPException, status
from jose import JWTError
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from auth import decode_token
from database import get_db
from models import UserProfileData
from schemas import ProfileIn, ProfileOut

router = APIRouter(prefix="/profile", tags=["profile"])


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


@router.post("", response_model=ProfileOut, status_code=200)
async def upsert_profile(
    body: ProfileIn,
    user_id: uuid.UUID = Depends(get_user_id),
    db: AsyncSession = Depends(get_db),
):
    """Create or update the authenticated user's health profile."""
    existing = await db.scalar(
        select(UserProfileData).where(UserProfileData.user_id == user_id)
    )
    if existing:
        existing.gender       = body.gender
        existing.age          = body.age
        existing.height_cm    = body.height_cm
        existing.weight_kg    = body.weight_kg
        existing.smokes       = body.smokes
        existing.alcohol      = body.alcohol
        existing.low_activity = body.low_activity
        row = existing
    else:
        row = UserProfileData(user_id=user_id, **body.model_dump())
        db.add(row)

    await db.commit()
    await db.refresh(row)
    return ProfileOut(
        user_id=row.user_id,
        gender=row.gender,
        age=row.age,
        height_cm=row.height_cm,
        weight_kg=row.weight_kg,
        smokes=row.smokes,
        alcohol=row.alcohol,
        low_activity=row.low_activity,
        updated_at=row.updated_at,
    )


@router.get("", response_model=ProfileOut)
async def get_profile(
    user_id: uuid.UUID = Depends(get_user_id),
    db: AsyncSession = Depends(get_db),
):
    """Return the authenticated user's stored health profile."""
    row = await db.scalar(
        select(UserProfileData).where(UserProfileData.user_id == user_id)
    )
    if not row:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Profile not found")
    return ProfileOut(
        user_id=row.user_id,
        gender=row.gender,
        age=row.age,
        height_cm=row.height_cm,
        weight_kg=row.weight_kg,
        smokes=row.smokes,
        alcohol=row.alcohol,
        low_activity=row.low_activity,
        updated_at=row.updated_at,
    )
