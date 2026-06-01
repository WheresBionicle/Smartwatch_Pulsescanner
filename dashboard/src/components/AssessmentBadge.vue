<template>
  <div class="badge" :class="colorClass">
    <div class="score">{{ assessment.score }}</div>
    <div class="info">
      <strong>{{ assessment.label }}</strong>
      <p>{{ assessment.recommendation }}</p>
      <div v-if="assessment.hrv_ratio !== null" class="hrv-row">
        <span class="hrv-label">HRV vs норма:</span>
        <span class="hrv-value" :class="ratioClass">{{ ratioText }}</span>
        <span v-if="assessment.hrv_reference !== null" class="hrv-ref">
          (норма {{ assessment.hrv_reference }} мс)
        </span>
      </div>
    </div>
  </div>
</template>

<script setup lang="ts">
import { computed } from 'vue'
import type { Assessment } from '../composables/usePatientSocket'

const props = defineProps<{ assessment: Assessment }>()

const colorClass = computed(() => {
  if (props.assessment.score >= 80) return 'good'
  if (props.assessment.score >= 65) return 'ok'
  if (props.assessment.score >= 45) return 'warn'
  return 'bad'
})

const ratioText = computed(() => {
  const r = props.assessment.hrv_ratio
  if (r === null) return '—'
  const pct = Math.round((r - 1) * 100)
  return pct >= 0 ? `+${pct}%` : `${pct}%`
})

const ratioClass = computed(() => {
  const r = props.assessment.hrv_ratio
  if (r === null) return ''
  if (r >= 1.05) return 'ratio-good'
  if (r >= 0.80) return 'ratio-ok'
  return 'ratio-low'
})
</script>

<style scoped>
.badge {
  display: flex; align-items: flex-start; gap: 20px;
  padding: 20px 24px; border-radius: 12px; color: white;
}
.good { background: linear-gradient(135deg, #48bb78, #38a169); }
.ok   { background: linear-gradient(135deg, #ed8936, #dd6b20); }
.warn { background: linear-gradient(135deg, #f6ad55, #ed8936); color: #2d3748; }
.bad  { background: linear-gradient(135deg, #fc8181, #e53e3e); }

.score {
  font-size: 3rem; font-weight: 800; min-width: 72px;
  text-align: center; line-height: 1; flex-shrink: 0;
}
.info { flex: 1; }
.info strong { font-size: 1.1rem; display: block; margin-bottom: 4px; }
.info p { margin: 0 0 8px; font-size: 0.88rem; opacity: 0.9; }

.hrv-row {
  display: flex; align-items: center; gap: 6px;
  font-size: 0.8rem; opacity: 0.92; flex-wrap: wrap;
}
.hrv-label { font-weight: 600; }
.hrv-value { font-weight: 800; font-size: 0.9rem; }
.ratio-good { color: #c6f6d5; }
.ratio-ok   { color: #fefcbf; }
.ratio-low  { color: #fed7d7; }
.hrv-ref    { opacity: 0.75; }

/* Adjust ratio text color for warn (dark text) */
.warn .ratio-good { color: #276749; }
.warn .ratio-ok   { color: #744210; }
.warn .ratio-low  { color: #9b2c2c; }
.warn .hrv-label  { color: #2d3748; }
.warn .hrv-ref    { color: #4a5568; }
</style>
