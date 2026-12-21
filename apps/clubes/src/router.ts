import { createRouter, createWebHistory } from 'vue-router'
import { alPerderSesion, sesion } from './api'
import LoginView from './views/LoginView.vue'
import RegistroView from './views/RegistroView.vue'
import HoyView from './views/HoyView.vue'
import ClubView from './views/ClubView.vue'
import PistasView from './views/PistasView.vue'
import PistaView from './views/PistaView.vue'
import NuevaPistaView from './views/NuevaPistaView.vue'
import TarifasView from './views/TarifasView.vue'
import TarifaView from './views/TarifaView.vue'
import ReservasView from './views/ReservasView.vue'

export const router = createRouter({
  history: createWebHistory(),
  routes: [
    { path: '/', component: HoyView, meta: { privada: true } },
    { path: '/club', component: ClubView, meta: { privada: true } },
    { path: '/pistas', component: PistasView, meta: { privada: true } },
    { path: '/pistas/nueva', component: NuevaPistaView, meta: { privada: true } },
    { path: '/pistas/:id', component: PistaView, meta: { privada: true } },
    { path: '/tarifas', component: TarifasView, meta: { privada: true } },
    { path: '/tarifas/:id', component: TarifaView, meta: { privada: true } },
    { path: '/reservas', component: ReservasView, meta: { privada: true } },
    { path: '/entrar', component: LoginView },
    { path: '/inscribir', component: RegistroView },
    { path: '/:resto(.*)*', redirect: '/' },
  ],
})

router.beforeEach((a) => {
  if (a.meta.privada && !sesion.token) return '/entrar'
  if (!a.meta.privada && sesion.token) return '/'
})

alPerderSesion.fn = () => router.push('/entrar')
