import { defineStore } from 'pinia'
import { ref } from 'vue'
import axios from 'axios'

export const useAuthStore = defineStore('auth', () => {
  const token = ref<string | null>(localStorage.getItem('specialist_token'))
  const specialistId = ref<string | null>(localStorage.getItem('specialist_id'))
  const error = ref<string | null>(null)

  async function login(email: string, password: string): Promise<boolean> {
    error.value = null
    try {
      const { data } = await axios.post('/api/specialist/login', { email, password })
      token.value = data.access_token
      specialistId.value = data.specialist_id
      localStorage.setItem('specialist_token', data.access_token)
      localStorage.setItem('specialist_id', data.specialist_id)
      return true
    } catch (e: any) {
      error.value = e.response?.data?.detail ?? 'Ошибка входа'
      return false
    }
  }

  function logout() {
    token.value = null
    specialistId.value = null
    localStorage.removeItem('specialist_token')
    localStorage.removeItem('specialist_id')
  }

  function authHeader(): Record<string, string> {
    return token.value ? { Authorization: `Bearer ${token.value}` } : {}
  }

  return { token, specialistId, error, login, logout, authHeader }
})
