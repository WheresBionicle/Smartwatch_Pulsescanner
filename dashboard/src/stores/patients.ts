import { defineStore } from 'pinia'
import { ref } from 'vue'
import axios from 'axios'
import { useAuthStore } from './auth'

export interface TrackedPatient {
  patient_id: string
  notes: string | null
  added_at: string
  latest_bpm: number | null
  latest_recorded_at: string | null
}

export const usePatientsStore = defineStore('patients', () => {
  const patients = ref<TrackedPatient[]>([])
  const auth = useAuthStore()

  async function fetchPatients() {
    const { data } = await axios.get<TrackedPatient[]>('/api/specialist/patients', {
      headers: auth.authHeader(),
    })
    patients.value = data
  }

  async function addPatient(userId: string, notes?: string) {
    await axios.post(
      `/api/specialist/patients/${userId}`,
      { notes: notes ?? null },
      { headers: auth.authHeader() },
    )
    await fetchPatients()
  }

  async function removePatient(userId: string) {
    await axios.delete(`/api/specialist/patients/${userId}`, { headers: auth.authHeader() })
    patients.value = patients.value.filter((p) => p.patient_id !== userId)
  }

  function isTracked(userId: string) {
    return patients.value.some((p) => p.patient_id === userId)
  }

  return { patients, fetchPatients, addPatient, removePatient, isTracked }
})
