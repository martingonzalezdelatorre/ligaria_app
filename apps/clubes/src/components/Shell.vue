<script setup lang="ts">
import { onBeforeUnmount, onMounted, computed } from 'vue'
import { useRouter } from 'vue-router'
import { CalendarDays, CalendarPlus, LayoutDashboard, LayoutGrid, LogOut, Search, Store, Tags } from 'lucide-vue-next'
import { sesion } from '../api'
import { cambios, cargarClub, club, nuevaReserva, paletaAbierta } from '../lib/estado'
import Avisos from './Avisos.vue'
import NuevaReserva from './NuevaReserva.vue'
import Paleta from './Paleta.vue'
import Marca from './Marca.vue'

const router = useRouter()
const menu = [
  { a: '/', t: 'Hoy', i: LayoutDashboard },
  { a: '/reservas', t: 'Reservas', i: CalendarDays },
  { a: '/pistas', t: 'Pistas', i: LayoutGrid },
  { a: '/tarifas', t: 'Tarifas', i: Tags },
  { a: '/club', t: 'Mi club', i: Store },
]
const iniciales = computed(() => (club.value?.nombre ?? 'Club').split(/\s+/).slice(0, 2).map((p) => p[0]).join('').toUpperCase())
const mac = typeof navigator !== 'undefined' && /Mac|iPhone|iPad/.test(navigator.platform)

function salir() {
  sesion.fijar(null)
  router.push('/entrar')
}

function tecla(e: KeyboardEvent) {
  if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === 'k') {
    e.preventDefault()
    paletaAbierta.value = !paletaAbierta.value
    return
  }
  const t = e.target as HTMLElement
  const escribiendo = /^(INPUT|TEXTAREA|SELECT)$/.test(t.tagName) || t.isContentEditable
  if (!escribiendo && !e.metaKey && !e.ctrlKey && !e.altKey && !document.querySelector('dialog[open]') && e.key.toLowerCase() === 'n') {
    e.preventDefault()
    nuevaReserva.value = {}
  }
}
onMounted(() => {
  cargarClub().catch(() => {})
  addEventListener('keydown', tecla)
})
onBeforeUnmount(() => removeEventListener('keydown', tecla))
</script>
<template>
  <div class="shell">
    <aside class="lateral">
      <RouterLink to="/" class="marca" aria-label="Ligaria Clubes"><Marca claro /></RouterLink>
      <button class="buscador" @click="paletaAbierta = true">
        <Search :size="16" /><span class="grow">Buscar o ir a…</span><kbd>{{ mac ? '⌘' : 'Ctrl' }} K</kbd>
      </button>
      <nav aria-label="Secciones">
        <RouterLink v-for="m in menu" :key="m.a" :to="m.a" :exact-active-class="m.a === '/' ? 'activo' : ''" :active-class="m.a === '/' ? '' : 'activo'" class="enlace">
          <component :is="m.i" :size="18" /><span>{{ m.t }}</span>
        </RouterLink>
      </nav>
      <div class="spacer" />
      <button class="btn nueva" @click="nuevaReserva = {}"><CalendarPlus :size="17" /> Nueva reserva <kbd>N</kbd></button>
      <div class="persona">
        <span class="inicial">{{ iniciales }}</span>
        <div class="grow">
          <b class="ellipsis">{{ club?.nombre ?? 'Tu club' }}</b>
          <small class="ellipsis">{{ club?.ciudad ?? '' }}</small>
        </div>
        <button class="salir" aria-label="Cerrar sesión" title="Cerrar sesión" @click="salir"><LogOut :size="17" /></button>
      </div>
    </aside>

    <header class="movil">
      <RouterLink to="/" aria-label="Ligaria Clubes"><Marca claro /></RouterLink>
      <span class="spacer" />
      <button class="btn icon" aria-label="Buscar" @click="paletaAbierta = true"><Search :size="19" /></button>
      <button class="btn icon" aria-label="Cerrar sesión" @click="salir"><LogOut :size="19" /></button>
    </header>

    <div class="contenido"><slot /></div>

    <nav class="pestanas" aria-label="Secciones">
      <RouterLink v-for="m in menu" :key="m.a" :to="m.a" :exact-active-class="m.a === '/' ? 'activo' : ''" :active-class="m.a === '/' ? '' : 'activo'">
        <component :is="m.i" :size="21" /><span>{{ m.t }}</span>
      </RouterLink>
    </nav>
    <button class="flota" aria-label="Nueva reserva" @click="nuevaReserva = {}"><CalendarPlus :size="22" /></button>

    <Paleta />
    <NuevaReserva @cambio="cambios++" />
    <Avisos />
  </div>
</template>
<style scoped>
.shell { display: grid; grid-template-columns: var(--lateral) minmax(0, 1fr); min-height: 100dvh; }
.lateral { position: sticky; top: 0; height: 100dvh; display: flex; flex-direction: column; gap: 14px; padding: 18px 14px 14px; background: var(--tinta); color: #b9cfc5; }
.marca { padding: 2px 6px 6px; color: #fff; }
.marca:hover { text-decoration: none; }
.buscador { display: flex; align-items: center; gap: 10px; padding: 9px 10px; border-radius: 10px; border: 1px solid rgba(255, 255, 255, .09); background: rgba(255, 255, 255, .05); color: #8fa89c; font-size: 13.5px; text-align: left; transition: .15s; }
.buscador:hover { background: rgba(255, 255, 255, .09); color: #d6e6de; }
.buscador kbd, .nueva kbd { background: rgba(255, 255, 255, .08); border-color: rgba(255, 255, 255, .14); color: #9db5a9; }
nav { display: flex; flex-direction: column; gap: 2px; }
.enlace { position: relative; display: flex; align-items: center; gap: 12px; padding: 9px 12px; border-radius: 10px; color: #b9cfc5; font-weight: 600; font-size: 14.5px; transition: background .15s, color .15s; }
.enlace:hover { background: rgba(255, 255, 255, .06); color: #fff; text-decoration: none; }
.enlace.activo { background: rgba(255, 255, 255, .1); color: #fff; }
.enlace.activo::before { content: ''; position: absolute; left: -14px; top: 9px; bottom: 9px; width: 4px; border-radius: 0 4px 4px 0; background: var(--bola); }
.nueva { background: #fff; color: var(--tinta); justify-content: flex-start; padding: 0 12px; min-height: 42px; font-weight: 750; }
.nueva:hover:not(:disabled) { background: #eaf4ef; }
.nueva kbd { margin-left: auto; background: var(--superficie-3); border-color: var(--borde-fuerte); color: var(--texto-3); }
.persona { display: flex; align-items: center; gap: 10px; padding: 10px 6px 0; border-top: 1px solid rgba(255, 255, 255, .08); }
.persona b { display: block; color: #fff; font-size: 13.5px; }
.persona small { display: block; color: #7f9a8d; font-size: 12px; }
.inicial { flex: none; width: 34px; height: 34px; border-radius: 10px; display: grid; place-items: center; font-weight: 800; font-size: 13px; background: var(--bola); color: var(--tinta); }
.salir { border: 0; background: transparent; color: #8fa89c; width: 32px; height: 32px; border-radius: 8px; display: grid; place-items: center; }
.salir:hover { background: rgba(255, 255, 255, .08); color: #fff; }
.contenido { min-width: 0; }
.movil, .pestanas, .flota { display: none; }

@media (max-width: 860px) {
  .shell { grid-template-columns: minmax(0, 1fr); grid-template-rows: auto minmax(0, 1fr); }
  .lateral { display: none; }
  .movil { position: sticky; top: 0; z-index: 30; display: flex; align-items: center; gap: 4px; padding: 8px 12px; background: var(--tinta); }
  .movil .btn.icon { color: #cfe0d8; }
  .movil .btn.icon:hover:not(:disabled) { background: rgba(255, 255, 255, .1); color: #fff; }
  .pestanas { position: fixed; z-index: 40; left: 0; right: 0; bottom: 0; display: grid; grid-template-columns: repeat(5, 1fr); padding: 6px 6px calc(6px + env(safe-area-inset-bottom)); background: rgba(255, 255, 255, .94); backdrop-filter: blur(14px); border-top: 1px solid var(--borde); }
  .pestanas a { display: flex; flex-direction: column; align-items: center; gap: 2px; padding: 6px 0; border-radius: 10px; color: var(--texto-3); font-size: 11px; font-weight: 650; }
  .pestanas a:hover { text-decoration: none; }
  .pestanas a.activo { color: var(--lima); background: var(--lima-suave); }
  .flota { position: fixed; z-index: 41; right: 16px; bottom: 82px; width: 54px; height: 54px; border-radius: 50%; border: 0; display: grid; place-items: center; background: var(--lima); color: #fff; box-shadow: 0 10px 24px rgba(15, 92, 66, .4); }
}
</style>
