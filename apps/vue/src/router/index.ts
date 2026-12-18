import { createRouter, createWebHistory } from 'vue-router'
import { useAuth } from '@/stores/auth'

const router = createRouter({
  history: createWebHistory(),
  routes: [
    { path: '/login', name: 'login', component: () => import('@/views/LoginView.vue'), meta: { publica: true } },
    { path: '/recuperar', name: 'recuperar', component: () => import('@/views/RecuperarView.vue'), meta: { publica: true } },
    { path: '/nueva-password', name: 'nueva-password', component: () => import('@/views/NuevaPasswordView.vue'), meta: { publica: true } },
    {
      path: '/',
      component: () => import('@/layouts/ShellLayout.vue'),
      children: [
        { path: '', name: 'home', component: () => import('@/views/HomeView.vue') },
        { path: 'area/:areaId', name: 'area', component: () => import('@/views/AreaView.vue'), props: true },
        { path: 'liga/:ligaId', name: 'liga', component: () => import('@/areas/organizador/LigaDetalleView.vue'), props: true },
        { path: 'partido/:encuentroId', name: 'partido', component: () => import('@/views/PartidoView.vue'), props: true },
        { path: 'cuenta', name: 'cuenta', component: () => import('@/views/CuentaView.vue') },
        { path: 'tutorial', name: 'tutorial', component: () => import('@/views/TutorialView.vue') },
      ],
    },
    { path: '/:pathMatch(.*)*', redirect: '/' },
  ],
  scrollBehavior: () => ({ top: 0 }),
})

router.beforeEach((to) => {
  const a = useAuth()
  // Enlace del correo de recuperación: /?email=…&token=…  o  /nueva-password?email=…&token=…
  const email = to.query.email as string | undefined
  const token = to.query.token as string | undefined
  if (email && token) {
    a.recuperacion = { email, token }
    return { name: 'nueva-password', query: {} }
  }
  if (a.recuperacion) return to.name === 'nueva-password' ? true : { name: 'nueva-password' }
  if (!a.autenticado) return to.meta.publica ? true : { name: 'login' }
  if (to.meta.publica) return { name: 'home' }
  return true
})
export default router
