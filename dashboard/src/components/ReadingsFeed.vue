<template>
  <div class="feed">
    <h3>Последние замеры</h3>
    <div v-if="recent.length === 0" class="empty">Нет данных</div>
    <ul v-else>
      <li v-for="(r, i) in recent" :key="i" :class="bpmClass(r.bpm)">
        <span class="bpm">{{ r.bpm }} bpm</span>
        <span class="meta">{{ formatTime(r.recorded_at) }} · {{ r.source ?? '—' }}</span>
      </li>
    </ul>
  </div>
</template>

<script setup lang="ts">
import { computed } from 'vue'
import type { WsReading } from '../composables/usePatientSocket'

const props = defineProps<{ readings: WsReading[] }>()

const recent = computed(() => [...props.readings].reverse().slice(0, 30))

function formatTime(iso: string): string {
  return new Date(iso).toLocaleTimeString('ru-RU')
}

function bpmClass(bpm: number): string {
  if (bpm > 100 || bpm < 50) return 'alert'
  return ''
}
</script>

<style scoped>
.feed { background: white; border-radius: 12px; padding: 20px; box-shadow: 0 1px 4px rgba(0,0,0,0.06); }
h3 { margin: 0 0 12px; font-size: 1rem; color: #4a5568; }
.empty { color: #a0aec0; font-size: 0.9rem; }
ul { list-style: none; margin: 0; padding: 0; display: flex; flex-direction: column; gap: 6px; }
li {
  display: flex; align-items: center; gap: 12px;
  padding: 8px 12px; border-radius: 8px; background: #f7fafc;
}
li.alert { background: #fff5f5; }
.bpm { font-weight: 700; font-size: 1rem; min-width: 70px; }
li.alert .bpm { color: #e53e3e; }
.meta { font-size: 0.8rem; color: #718096; }
</style>
