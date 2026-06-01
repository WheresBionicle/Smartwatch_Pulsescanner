import { onUnmounted, ref, watch, type Ref } from 'vue'
import { useAuthStore } from '../stores/auth'

export interface WsReading {
  bpm: number
  source: string | null
  recorded_at: string
}

export interface Metrics {
  count: number
  average: number
  median: number
  min: number
  max: number
  outlier_count: number
  outlier_percent: number
  hrv_sdnn: number
}

export interface Assessment {
  score: number
  label: string
  recommendation: string
  hrv_reference: number | null
  hrv_ratio: number | null
}

export function usePatientSocket(userId: Ref<string>) {
  const auth = useAuthStore()
  const latestBpm = ref<number | null>(null)
  const metrics = ref<Metrics | null>(null)
  const assessment = ref<Assessment | null>(null)
  const readings = ref<WsReading[]>([])
  const connected = ref(false)

  let ws: WebSocket | null = null
  let pingInterval: ReturnType<typeof setInterval> | null = null

  function disconnect() {
    if (pingInterval) clearInterval(pingInterval)
    pingInterval = null
    ws?.close()
    ws = null
    connected.value = false
  }

  function connect(uid: string) {
    if (!uid) return
    disconnect()

    const wsBase = window.location.protocol === 'https:' ? 'wss' : 'ws'
    const url = `${wsBase}://${window.location.host}/ws/patients/${uid}?token=${auth.token}`

    ws = new WebSocket(url)

    ws.onopen = () => { connected.value = true }
    ws.onclose = () => { connected.value = false }

    ws.onmessage = (event) => {
      const data = JSON.parse(event.data)
      if (data.type === 'snapshot') {
        metrics.value = data.metrics
        assessment.value = data.assessment
        latestBpm.value = data.latest_bpm
        readings.value = []
      } else {
        const reading: WsReading = {
          bpm: data.bpm,
          source: data.source,
          recorded_at: data.recorded_at,
        }
        readings.value.push(reading)
        latestBpm.value = data.bpm
        if (readings.value.length > 200) readings.value.shift()
      }
    }

    pingInterval = setInterval(() => {
      if (ws?.readyState === WebSocket.OPEN) ws.send('ping')
    }, 30_000)
  }

  watch(
    userId,
    (uid) => {
      latestBpm.value = null
      metrics.value = null
      assessment.value = null
      readings.value = []
      connect(uid)
    },
    { immediate: true },
  )

  onUnmounted(disconnect)

  return { latestBpm, metrics, assessment, readings, connected }
}
