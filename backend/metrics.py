"""Heart rate metrics with personalized HRV assessment.

HRV reference model (multiplicative factors on healthy 25-yo male baseline):
  Base SDNN ≈ 50 ms  — Nunan et al. 2010, meta-analysis of short-term HRV
  Age decline        — Umetani et al. 1998: ≈1.5 % / year after age 25
  Gender             — Koenig & Thayer 2016: women ≈7 % lower
  BMI                — Schrader et al. 2020: nonlinear curve, −12 % overweight,
                       −22 % obese I, −32 % obese II+
  Lifestyle          — Hayano et al. 2011: smoking −17 %, alcohol −10 %,
                       sedentary −13 %

Scoring weights (total 100 pts):
  Resting BPM vs gender norm  — 30 pts
  HRV vs personal reference   — 40 pts
  Heart-rate stability         — 20 pts
  Sample adequacy             — 10 pts
"""

import math
from dataclasses import dataclass
from typing import Sequence

from models import PulseReading
from schemas import AssessmentOut, PulseMetricsOut


# ── Utility ───────────────────────────────────────────────────────────────────

def _percentile(sorted_values: list[int], p: float) -> float:
    if not sorted_values:
        return 0.0
    idx = (len(sorted_values) - 1) * p
    lo, hi = int(idx), math.ceil(idx)
    if lo == hi:
        return float(sorted_values[lo])
    return sorted_values[lo] * (1 - (idx - lo)) + sorted_values[hi] * (idx - lo)


def _stddev(values: list[float]) -> float:
    if len(values) < 2:
        return 0.0
    mean = sum(values) / len(values)
    variance = sum((v - mean) ** 2 for v in values) / (len(values) - 1)
    return math.sqrt(variance)


def _hrv_sdnn(readings: Sequence[PulseReading]) -> float:
    """SDNN of mean RR intervals derived from successive BPM readings.

    Each BPM value is converted to the mean RR interval (ms) for that window.
    A median-based filter (±250 ms) removes artefact readings before SDNN is
    computed.  The result is clamped to [0, 160] ms to match clinical ranges.
    """
    rr = [60_000 / r.bpm for r in readings if 35 <= r.bpm <= 220]
    if len(rr) < 2:
        return 0.0
    sorted_rr = sorted(rr)
    mid = len(sorted_rr) // 2
    median_rr = (sorted_rr[mid] if len(sorted_rr) % 2
                 else (sorted_rr[mid - 1] + sorted_rr[mid]) / 2)
    denoised = [v for v in rr if abs(v - median_rr) <= 250]
    if len(denoised) < 2:
        return 0.0
    return max(0.0, min(160.0, _stddev(denoised)))


# ── Profile container ─────────────────────────────────────────────────────────

@dataclass
class ProfileData:
    gender: str       # 'Мужской' | 'Женский'
    age: int
    height_cm: float
    weight_kg: float
    smokes: bool
    alcohol: bool
    low_activity: bool


# ── Personalized HRV reference ────────────────────────────────────────────────

def personal_reference_sdnn(p: ProfileData) -> float:
    """Expected short-term SDNN (ms) for a person with the given profile.

    All factors are multiplicative; the floor of 10 ms prevents degenerate
    denominators and reflects the physiological minimum detectable variability.
    """
    ref = 50.0  # Nunan 2010: healthy 25-yo male short-term monitoring

    # Gender (Koenig & Thayer 2016)
    if p.gender == 'Женский':
        ref *= 0.93

    # Age decline (Umetani 1998: ≈1.5 %/yr after 25, floor at 35 % of base)
    if p.age > 25:
        ref *= max(0.35, 1.0 - (p.age - 25) * 0.015)

    # BMI (Schrader 2020)
    if p.height_cm > 0 and p.weight_kg > 0:
        bmi = p.weight_kg / (p.height_cm / 100.0) ** 2
        if bmi < 18.5:
            ref *= 0.95   # underweight: mild deficit
        elif bmi < 25.0:
            pass          # normal weight: reference
        elif bmi < 30.0:
            ref *= 0.88   # overweight
        elif bmi < 35.0:
            ref *= 0.78   # obese I
        else:
            ref *= 0.68   # obese II+

    # Lifestyle (independent, cumulative — Hayano 2011)
    if p.smokes:        ref *= 0.83
    if p.alcohol:       ref *= 0.90
    if p.low_activity:  ref *= 0.87

    return max(10.0, ref)


# ── Score sub-components ──────────────────────────────────────────────────────

def _bpm_score(median: float, profile: ProfileData | None) -> int:
    """0–30 pts: resting HR vs gender-specific optimal range.

    Optimal range is narrower for men; women have a physiologically higher
    average resting HR (Maheshwari et al. 2020).
    """
    if profile and profile.gender == 'Женский':
        ideal_lo, ideal_hi = 65, 82
        ok_lo,    ok_hi    = 55, 95
    else:                               # Мужской or unknown
        ideal_lo, ideal_hi = 60, 78
        ok_lo,    ok_hi    = 50, 92

    if ideal_lo <= median <= ideal_hi:  return 30
    if ok_lo    <= median <= ok_hi:     return 20
    if 44       <= median <= 108:       return 10
    return 3


def _hrv_component(
    sdnn: float, profile: ProfileData | None
) -> tuple[int, float | None, float | None]:
    """Returns (score 0–40, reference_sdnn_ms, ratio) for the HRV component.

    When a profile is supplied the score reflects how the measured SDNN
    compares to the user's personal reference (ratio = measured / expected).
    Without a profile, absolute thresholds are used as a fallback.
    """
    if profile is not None:
        reference = personal_reference_sdnn(profile)
        if sdnn < 0.5:
            return 3, round(reference, 1), None
        ratio = sdnn / reference
        if   ratio >= 1.30:  pts = 40
        elif ratio >= 1.05:  pts = 35
        elif ratio >= 0.80:  pts = 27
        elif ratio >= 0.55:  pts = 15
        elif ratio >= 0.35:  pts = 8
        else:                pts = 3
        return pts, round(reference, 1), round(ratio, 2)

    # Fallback — no profile
    if   30 <= sdnn <= 110:  pts = 35
    elif 20 <= sdnn <= 130:  pts = 20
    else:                    pts = 5
    return pts, None, None


def _stability_score(outlier_percent: float) -> int:
    """0–20 pts: proportion of outlier readings (IQR-based)."""
    if outlier_percent < 10:  return 20
    if outlier_percent < 20:  return 10
    if outlier_percent < 35:  return 5
    return 0


def _count_score(count: int) -> int:
    """0–10 pts: sample adequacy for reliable metric estimation."""
    if count >= 30:  return 10
    if count >= 10:  return 5
    return 0


# ── Public API ────────────────────────────────────────────────────────────────

def calculate_metrics(readings: Sequence[PulseReading]) -> PulseMetricsOut:
    if not readings:
        return PulseMetricsOut(
            count=0, average=0, median=0, min=0, max=0,
            outlier_count=0, outlier_percent=0, hrv_sdnn=0,
        )

    values = sorted(r.bpm for r in readings)
    count  = len(values)
    avg    = sum(values) / count
    mid    = count // 2
    median = values[mid] if count % 2 else (values[mid - 1] + values[mid]) / 2

    q1 = _percentile(values, 0.25)
    q3 = _percentile(values, 0.75)
    iqr = q3 - q1
    lo, hi = q1 - 1.5 * iqr, q3 + 1.5 * iqr
    outlier_count   = sum(1 for v in values if v < lo or v > hi)
    outlier_percent = (outlier_count / count) * 100

    return PulseMetricsOut(
        count=count,
        average=round(avg, 1),
        median=median,
        min=values[0],
        max=values[-1],
        outlier_count=outlier_count,
        outlier_percent=round(outlier_percent, 1),
        hrv_sdnn=round(_hrv_sdnn(readings), 1),
    )


def evaluate(
    metrics: PulseMetricsOut,
    profile: ProfileData | None = None,
) -> AssessmentOut:
    """Compute a 0–100 wellness score and textual assessment.

    When *profile* is provided the HRV component uses a personalised reference
    (age, gender, BMI, lifestyle); otherwise absolute thresholds are applied.
    The other components (BPM, stability, count) are always profile-aware when
    a profile is present.
    """
    if metrics.count == 0:
        return AssessmentOut(
            score=0,
            label="Недостаточно данных",
            recommendation="Нет замеров для оценки.",
        )

    bpm_pts              = _bpm_score(metrics.median, profile)
    hrv_pts, ref, ratio  = _hrv_component(metrics.hrv_sdnn, profile)
    stab_pts             = _stability_score(metrics.outlier_percent)
    cnt_pts              = _count_score(metrics.count)

    score = max(0, min(100, bpm_pts + hrv_pts + stab_pts + cnt_pts))

    if score >= 80:
        label = "Хорошее состояние"
        rec   = "Показатели стабильны. Продолжайте текущий режим активности."
    elif score >= 65:
        label = "Удовлетворительное состояние"
        rec   = ("Умеренные отклонения. Рекомендуются регулярные прогулки "
                 "и контроль уровня стресса.")
    elif score >= 45:
        label = "Требуется внимание"
        rec   = ("Метрики ниже персональной нормы. Снизьте интенсивность "
                 "нагрузок и проконсультируйтесь со специалистом.")
    else:
        label = "Низкая устойчивость"
        rec   = ("Значительные отклонения от нормы. "
                 "Рекомендована очная консультация кардиолога.")

    return AssessmentOut(
        score=score,
        label=label,
        recommendation=rec,
        hrv_reference=ref,
        hrv_ratio=ratio,
    )
