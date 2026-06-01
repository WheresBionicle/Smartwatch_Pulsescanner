<template>
  <div class="login-wrap">
    <div class="card">
      <h1>Дашборд специалиста</h1>
      <p class="subtitle">Smartwatch Monitor</p>

      <form @submit.prevent="submit">
        <label>Email
          <input v-model="email" type="email" placeholder="doctor@clinic.ru" required />
        </label>
        <label>Пароль
          <input v-model="password" type="password" placeholder="••••••••" required />
        </label>
        <p v-if="auth.error" class="error">{{ auth.error }}</p>
        <button type="submit" :disabled="loading">
          {{ loading ? 'Вход…' : 'Войти' }}
        </button>
      </form>

      <div class="divider" />

      <p class="hint">
        Нет аккаунта?
        <a href="#" @click.prevent="registerMode = !registerMode">
          {{ registerMode ? 'Назад ко входу' : 'Зарегистрироваться' }}
        </a>
      </p>
      <form v-if="registerMode" @submit.prevent="submitRegister">
        <label>Email
          <input v-model="regEmail" type="email" required />
        </label>
        <label>Пароль
          <input v-model="regPassword" type="password" required />
        </label>
        <p v-if="regError" class="error">{{ regError }}</p>
        <button type="submit">Создать аккаунт специалиста</button>
      </form>
    </div>
  </div>
</template>

<script setup lang="ts">
import { ref } from 'vue'
import { useRouter } from 'vue-router'
import axios from 'axios'
import { useAuthStore } from '../stores/auth'

const auth = useAuthStore()
const router = useRouter()

const email = ref('')
const password = ref('')
const loading = ref(false)

const registerMode = ref(false)
const regEmail = ref('')
const regPassword = ref('')
const regError = ref<string | null>(null)

async function submit() {
  loading.value = true
  const ok = await auth.login(email.value, password.value)
  loading.value = false
  if (ok) router.push('/patient/search')
}

async function submitRegister() {
  regError.value = null
  try {
    await axios.post('/api/specialist/register', { email: regEmail.value, password: regPassword.value })
    registerMode.value = false
    email.value = regEmail.value
  } catch (e: any) {
    regError.value = e.response?.data?.detail ?? 'Ошибка регистрации'
  }
}
</script>

<style scoped>
.login-wrap {
  min-height: 100vh;
  display: flex;
  align-items: center;
  justify-content: center;
  background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
}
.card {
  background: white;
  border-radius: 16px;
  padding: 40px;
  width: 100%;
  max-width: 420px;
  box-shadow: 0 20px 60px rgba(0,0,0,0.15);
}
h1 { margin: 0 0 4px; font-size: 1.6rem; }
.subtitle { color: #718096; margin: 0 0 28px; }
form { display: flex; flex-direction: column; gap: 14px; }
label { display: flex; flex-direction: column; gap: 4px; font-size: 0.85rem; font-weight: 600; color: #4a5568; }
input {
  padding: 10px 14px; border: 1.5px solid #e2e8f0;
  border-radius: 8px; font-size: 1rem; outline: none;
  transition: border-color 0.2s;
}
input:focus { border-color: #667eea; }
button {
  padding: 12px; background: #667eea; color: white; border: none;
  border-radius: 8px; font-size: 1rem; font-weight: 600; cursor: pointer;
  transition: background 0.2s;
}
button:hover { background: #5a67d8; }
button:disabled { background: #a0aec0; cursor: not-allowed; }
.error { color: #e53e3e; font-size: 0.85rem; margin: 0; }
.divider { border: none; border-top: 1px solid #e2e8f0; margin: 20px 0; }
.hint { text-align: center; color: #718096; font-size: 0.85rem; }
.hint a { color: #667eea; text-decoration: none; font-weight: 600; }
</style>
