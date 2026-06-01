<template>
  <div class="shell">
    <!-- ── Sidebar ── -->
    <aside class="sidebar">
      <div class="sidebar-header">
        <span class="sidebar-title">Мои пациенты</span>
        <span class="sidebar-count">{{ store.patients.length }}</span>
      </div>

      <ul class="patient-list">
        <li
          v-for="p in store.patients"
          :key="p.patient_id"
          :class="['patient-item', { active: p.patient_id === activeUserId }]"
          @click="selectPatient(p.patient_id)"
        >
          <div class="patient-info">
            <span class="patient-uid">{{ shortUid(p.patient_id) }}</span>
            <span v-if="p.latest_bpm" class="patient-bpm">{{ p.latest_bpm }} bpm</span>
            <span v-else class="patient-bpm muted">нет данных</span>
          </div>
          <button class="remove-btn" title="Убрать из списка" @click.stop="removePatient(p.patient_id)">×</button>
        </li>
        <li v-if="store.patients.length === 0" class="list-empty">Список пуст</li>
      </ul>

      <div class="add-area">
        <div class="add-form">
          <input
            v-model="addInput"
            class="add-input"
            placeholder="UUID для добавления"
            @keyup.enter="addPatient"
          />
          <button class="add-btn" :disabled="adding" @click="addPatient">
            {{ adding ? '…' : '+' }}
          </button>
        </div>
        <p v-if="addError" class="add-error">{{ addError }}</p>
      </div>
    </aside>

    <!-- ── Main area ── -->
    <div class="main">
      <header class="topbar">
        <span class="brand">Smartwatch Monitor</span>
        <div class="search-row">
          <input
            v-model="inputUserId"
            placeholder="UUID пациента"
            @keyup.enter="loadPatient"
          />
          <button @click="loadPatient">Найти</button>
        </div>
        <template v-if="activeUserId">
          <button
            :class="['track-btn', { tracked: store.isTracked(activeUserId) }]"
            @click="toggleTracking"
          >
            {{ store.isTracked(activeUserId) ? '✓ В списке' : '+ В список' }}
          </button>
          <span v-if="trackError" class="track-error">{{ trackError }}</span>
        </template>
        <button class="logout" @click="doLogout">Выйти</button>
      </header>

      <main v-if="activeUserId" class="content">
        <div class="status-bar">
          <span :class="['dot', connected ? 'green' : 'red']" />
          <span>{{ connected ? 'Подключено (реальное время)' : 'Нет соединения' }}</span>
          <span class="uid">{{ activeUserId }}</span>
        </div>

        <div class="bpm-hero">
          <span class="bpm-value">{{ latestBpm ?? '—' }}</span>
          <span class="bpm-label">bpm</span>
        </div>

        <MetricsPanel v-if="metrics" :metrics="metrics" />
        <AssessmentBadge v-if="assessment" :assessment="assessment" />
        <HeartRateChart :readings="readings" />
        <ReadingsFeed :readings="readings" />
      </main>

      <main v-else class="empty">
        <p>Выберите пациента из списка слева или введите UUID в строке поиска.</p>
      </main>
    </div>
  </div>
</template>

<script setup lang="ts">
import { ref, watch, onMounted } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { useAuthStore } from '../stores/auth'
import { usePatientsStore } from '../stores/patients'
import { usePatientSocket } from '../composables/usePatientSocket'
import MetricsPanel from '../components/MetricsPanel.vue'
import AssessmentBadge from '../components/AssessmentBadge.vue'
import HeartRateChart from '../components/HeartRateChart.vue'
import ReadingsFeed from '../components/ReadingsFeed.vue'

const route = useRoute()
const router = useRouter()
const auth = useAuthStore()
const store = usePatientsStore()

const initialUid = route.params.userId as string
const inputUserId = ref(initialUid === 'search' ? '' : (initialUid ?? ''))
const activeUserId = ref(inputUserId.value)

const addInput = ref('')
const addError = ref('')
const adding = ref(false)
const trackError = ref('')

onMounted(() => store.fetchPatients())

watch(
  () => route.params.userId as string,
  (uid) => {
    if (uid && uid !== 'search') {
      activeUserId.value = uid
      inputUserId.value = uid
    }
  },
)

const { latestBpm, metrics, assessment, readings, connected } = usePatientSocket(activeUserId)

function loadPatient() {
  const uid = inputUserId.value.trim()
  if (!uid) return
  router.push(`/patient/${uid}`)
}

function selectPatient(uid: string) {
  router.push(`/patient/${uid}`)
}

function shortUid(uid: string) {
  return uid.slice(0, 8) + '…'
}

async function addPatient() {
  const uid = addInput.value.trim()
  if (!uid) return
  adding.value = true
  addError.value = ''
  try {
    await store.addPatient(uid)
    addInput.value = ''
  } catch (e: any) {
    addError.value = e.response?.data?.detail ?? 'Ошибка: проверьте UUID'
  } finally {
    adding.value = false
  }
}

async function removePatient(uid: string) {
  await store.removePatient(uid)
}

async function toggleTracking() {
  if (!activeUserId.value) return
  trackError.value = ''
  if (store.isTracked(activeUserId.value)) {
    await store.removePatient(activeUserId.value)
  } else {
    try {
      await store.addPatient(activeUserId.value)
    } catch (e: any) {
      trackError.value = e.response?.data?.detail ?? 'Ошибка добавления'
    }
  }
}

function doLogout() {
  auth.logout()
  router.push('/login')
}
</script>

<style scoped>
/* ── Shell layout ── */
.shell { display: flex; height: 100vh; overflow: hidden; background: #f7f8fc; }

/* ── Sidebar ── */
.sidebar {
  width: 260px;
  flex-shrink: 0;
  background: white;
  border-right: 1px solid #e2e8f0;
  display: flex;
  flex-direction: column;
  overflow: hidden;
}
.sidebar-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 16px;
  border-bottom: 1px solid #e2e8f0;
  flex-shrink: 0;
  font-weight: 700;
  font-size: 0.9rem;
  color: #2d3748;
}
.sidebar-count {
  background: #667eea;
  color: white;
  border-radius: 12px;
  padding: 2px 8px;
  font-size: 0.75rem;
  font-weight: 700;
}

.patient-list {
  list-style: none;
  margin: 0;
  padding: 6px 0;
  flex: 1;
  overflow-y: auto;
}
.patient-item {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 10px 16px;
  cursor: pointer;
  transition: background 0.12s;
  border-left: 3px solid transparent;
}
.patient-item:hover { background: #f7f8fc; }
.patient-item.active {
  background: #ebf4ff;
  border-left-color: #667eea;
}
.patient-info {
  display: flex;
  flex-direction: column;
  gap: 2px;
  flex: 1;
  min-width: 0;
}
.patient-uid { font-family: monospace; font-size: 0.82rem; color: #2d3748; }
.patient-bpm { font-size: 0.75rem; color: #e53e3e; font-weight: 600; }
.patient-bpm.muted { color: #a0aec0; font-weight: 400; }
.remove-btn {
  background: none;
  border: none;
  color: #a0aec0;
  cursor: pointer;
  font-size: 1.15rem;
  line-height: 1;
  padding: 2px 6px;
  border-radius: 4px;
  flex-shrink: 0;
  transition: background 0.12s, color 0.12s;
}
.remove-btn:hover { background: #fed7d7; color: #e53e3e; }
.list-empty {
  padding: 20px 16px;
  color: #a0aec0;
  font-size: 0.85rem;
  text-align: center;
}

.add-area {
  border-top: 1px solid #e2e8f0;
  flex-shrink: 0;
  padding: 12px 16px;
}
.add-form { display: flex; gap: 6px; }
.add-input {
  flex: 1;
  min-width: 0;
  padding: 7px 10px;
  border: 1.5px solid #e2e8f0;
  border-radius: 8px;
  font-size: 0.78rem;
  font-family: monospace;
}
.add-input:focus { outline: none; border-color: #667eea; }
.add-btn {
  padding: 7px 14px;
  background: #667eea;
  color: white;
  border: none;
  border-radius: 8px;
  cursor: pointer;
  font-size: 1.1rem;
  font-weight: 700;
  flex-shrink: 0;
}
.add-btn:disabled { opacity: 0.5; cursor: default; }
.add-error { margin: 6px 0 0; font-size: 0.75rem; color: #e53e3e; }

/* ── Main area ── */
.main { flex: 1; display: flex; flex-direction: column; overflow: hidden; }

.topbar {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 12px 24px;
  background: white;
  box-shadow: 0 1px 4px rgba(0, 0, 0, 0.08);
  flex-shrink: 0;
  flex-wrap: wrap;
}
.brand { font-weight: 700; font-size: 1.1rem; color: #667eea; flex: 1; }
.search-row { display: flex; gap: 8px; }
.search-row input {
  padding: 8px 12px;
  border: 1.5px solid #e2e8f0;
  border-radius: 8px;
  width: 280px;
  font-size: 0.9rem;
}
.search-row input:focus { outline: none; border-color: #667eea; }
.search-row button, .logout, .track-btn {
  padding: 8px 16px;
  background: #667eea;
  color: white;
  border: none;
  border-radius: 8px;
  cursor: pointer;
  font-weight: 600;
}
.logout { background: #e53e3e; }
.track-btn { background: #48bb78; font-size: 0.85rem; white-space: nowrap; }
.track-btn.tracked { background: #a0aec0; }

.content {
  flex: 1;
  overflow-y: auto;
  padding: 24px;
  display: flex;
  flex-direction: column;
  gap: 20px;
  max-width: 860px;
  margin: 0 auto;
  width: 100%;
}
.empty {
  flex: 1;
  display: flex;
  align-items: center;
  justify-content: center;
  color: #718096;
  font-size: 1.1rem;
  padding: 24px;
  text-align: center;
}

.status-bar { display: flex; align-items: center; gap: 8px; font-size: 0.85rem; color: #718096; }
.dot { width: 10px; height: 10px; border-radius: 50%; flex-shrink: 0; }
.dot.green { background: #48bb78; }
.dot.red { background: #fc8181; }
.uid {
  margin-left: auto;
  font-family: monospace;
  font-size: 0.75rem;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
  max-width: 340px;
}

.bpm-hero { display: flex; align-items: baseline; gap: 8px; }
.bpm-value { font-size: 5rem; font-weight: 800; color: #e53e3e; line-height: 1; }
.bpm-label { font-size: 1.5rem; color: #718096; }
.track-error { font-size: 0.78rem; color: #e53e3e; white-space: nowrap; }
</style>
