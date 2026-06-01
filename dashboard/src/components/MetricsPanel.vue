<template>
  <div class="panel">
    <h3>Метрики за сегодня</h3>
    <div class="grid">
      <div class="card" v-for="item in cards" :key="item.label">
        <span class="val">{{ item.value }}</span>
        <span class="lbl">{{ item.label }}</span>
      </div>
    </div>
  </div>
</template>

<script setup lang="ts">
import { computed } from 'vue'
import type { Metrics } from '../composables/usePatientSocket'

const props = defineProps<{ metrics: Metrics }>()

const cards = computed(() => [
  { label: 'Замеров', value: props.metrics.count },
  { label: 'Среднее', value: `${props.metrics.average} bpm` },
  { label: 'Медиана', value: `${props.metrics.median} bpm` },
  { label: 'Мин / Макс', value: `${props.metrics.min} / ${props.metrics.max}` },
  { label: 'HRV SDNN', value: `${props.metrics.hrv_sdnn} мс` },
  { label: 'Выбросы', value: `${props.metrics.outlier_count} (${props.metrics.outlier_percent}%)` },
])
</script>

<style scoped>
.panel { background: white; border-radius: 12px; padding: 20px; box-shadow: 0 1px 4px rgba(0,0,0,0.06); }
h3 { margin: 0 0 16px; font-size: 1rem; color: #4a5568; }
.grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(140px, 1fr)); gap: 12px; }
.card { background: #f7fafc; border-radius: 8px; padding: 14px 12px; display: flex; flex-direction: column; gap: 4px; }
.val { font-size: 1.2rem; font-weight: 700; color: #2d3748; }
.lbl { font-size: 0.75rem; color: #718096; }
</style>
