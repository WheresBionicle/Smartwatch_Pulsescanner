import { createRouter, createWebHistory } from 'vue-router'
import { useAuthStore } from '../stores/auth'
import LoginPage from '../pages/LoginPage.vue'
import PatientDashboard from '../pages/PatientDashboard.vue'

const router = createRouter({
  history: createWebHistory(),
  routes: [
    { path: '/', redirect: '/login' },
    { path: '/login', component: LoginPage },
    {
      path: '/patient/:userId',
      component: PatientDashboard,
      beforeEnter: () => {
        const auth = useAuthStore()
        if (!auth.token) return '/login'
      },
    },
    {
      path: '/patient/search',
      component: PatientDashboard,
      beforeEnter: () => {
        const auth = useAuthStore()
        if (!auth.token) return '/login'
      },
    },
  ],
})

export default router
