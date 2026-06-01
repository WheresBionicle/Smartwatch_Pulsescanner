<template>
  <div class="chart-wrap">
    <h3>График пульса (реальное время)</h3>
    <Line v-if="readings.length" :data="chartData" :options="chartOptions" />
    <p v-else class="empty">Ожидание данных…</p>
  </div>
</template>

<script setup lang="ts">
import { computed } from 'vue'
import {
  Chart as ChartJS,
  CategoryScale,
  LinearScale,
  PointElement,
  LineElement,
  Title,
  Tooltip,
  Filler,
} from 'chart.js'
import { Line } from 'vue-chartjs'
import type { WsReading } from '../composables/usePatientSocket'

ChartJS.register(CategoryScale, LinearScale, PointElement, LineElement, Title, Tooltip, Filler)

const props = defineProps<{ readings: WsReading[] }>()

const last60 = computed(() => props.readings.slice(-60))

const chartData = computed(() => ({
  labels: last60.value.map((r) =>
    new Date(r.recorded_at).toLocaleTimeString('ru-RU', { hour: '2-digit', minute: '2-digit', second: '2-digit' })
  ),
  datasets: [
    {
      label: 'Пульс (bpm)',
      data: last60.value.map((r) => r.bpm),
      borderColor: '#e53e3e',
      backgroundColor: 'rgba(229,62,62,0.1)',
      fill: true,
      tension: 0.3,
      pointRadius: 3,
    },
  ],
}))

const chartOptions = {
  responsive: true,
  animation: { duration: 300 },
  scales: {
    y: { min: 40, suggestedMax: 140, title: { display: true, text: 'bpm' } },
  },
  plugins: { legend: { display: false } },
}
</script>

<style scoped>
.chart-wrap { background: white; border-radius: 12px; padding: 20px; box-shadow: 0 1px 4px rgba(0,0,0,0.06); }
h3 { margin: 0 0 16px; font-size: 1rem; color: #4a5568; }
.empty { color: #a0aec0; text-align: center; margin: 40px 0; }
</style>
