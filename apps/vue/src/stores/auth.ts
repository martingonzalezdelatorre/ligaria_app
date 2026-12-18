import { defineStore } from 'pinia'
import { computed, ref } from 'vue'
import { auth } from '@/api'
import { sesion } from '@/api/client'
import type { Pertenencia } from '@/api/types'

export interface Area {
  id: string
  tipo: 'familia' | 'entrenador' | 'escuela' | 'organizador' | 'coorg' | 'admin' | 'plataforma'
  titulo: string
  subtitulo?: string | null
  orgId?: string
  orgTipo?: string | null
}

export function areasDe(perts: Pertenencia[]): Area[] {
  const areas: Area[] = []
  if (perts.some((p) => p.rol === 'JUGADOR' || p.rol === 'TUTOR')) areas.push({ id: 'familia', tipo: 'familia', titulo: 'Mi liga' })
  if (perts.some((p) => p.rol === 'ENTRENADOR')) areas.push({ id: 'entrenador', tipo: 'entrenador', titulo: 'Entrenador' })
  for (const p of perts.filter((p) => p.rol === 'ADMIN_ESCUELAS' && p.organizacionId))
    areas.push({ id: `escuela-${p.organizacionId}`, tipo: 'escuela', titulo: 'Escuela', subtitulo: p.organizacion, orgId: p.organizacionId!, orgTipo: p.organizacionTipo })
  for (const p of perts.filter((p) => p.rol === 'ORGANIZADOR_LIGAS' && p.organizacionId))
    areas.push({
      id: p.coorganizador ? `coorg-${p.organizacionId}` : `org-${p.organizacionId}`,
      tipo: p.coorganizador ? 'coorg' : 'organizador',
      titulo: p.coorganizador ? 'Co-organizo' : p.organizacionTipo === 'AYUNTAMIENTO' ? 'Ayuntamiento' : 'Organización',
      subtitulo: p.organizacion, orgId: p.organizacionId!, orgTipo: p.organizacionTipo,
    })
  const conAdmin = new Set<string>()
  for (const p of perts.filter((p) => p.organizacionId && (p.rol === 'ADMIN_ESCUELAS' || (p.rol === 'ORGANIZADOR_LIGAS' && !p.coorganizador)))) {
    if (conAdmin.has(p.organizacionId!)) continue
    conAdmin.add(p.organizacionId!)
    areas.push({ id: `admin-${p.organizacionId}`, tipo: 'admin', titulo: 'Administración', subtitulo: p.organizacion, orgId: p.organizacionId!, orgTipo: p.organizacionTipo })
  }
  if (perts.some((p) => p.rol === 'ADMINISTRADOR')) areas.push({ id: 'plataforma', tipo: 'plataforma', titulo: 'Plataforma' })
  return areas
}

export const useAuth = defineStore('auth', () => {
  const token = ref<string | null>(sesion.token)
  const pertenencias = ref<Pertenencia[]>([])
  const cargadas = ref(false)
  const recuperacion = ref<{ email: string; token: string } | null>(null)

  sesion.alCambiar(() => {
    token.value = sesion.token
    if (!sesion.token) { pertenencias.value = []; cargadas.value = false }
  })

  const autenticado = computed(() => !!token.value && sesion.hay)
  const email = computed(() => (token.value ? sesion.email : null))
  const areas = computed(() => areasDe(pertenencias.value))

  async function cargarPertenencias(forzar = false) {
    if (cargadas.value && !forzar) return
    pertenencias.value = await auth.me()
    cargadas.value = true
  }
  async function login(e: string, p: string) { await auth.login(e, p); await cargarPertenencias(true) }
  function logout() { auth.logout() }
  return { token, pertenencias, cargadas, recuperacion, autenticado, email, areas, cargarPertenencias, login, logout }
})
