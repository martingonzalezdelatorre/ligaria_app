<script setup lang="ts">
import { computed, nextTick, ref, watch } from 'vue'
import { useRouter } from 'vue-router'
import { CalendarDays, CalendarPlus, LayoutDashboard, LayoutGrid, LogOut, Plus, Search, Store, Tags } from 'lucide-vue-next'
import { sesion } from '../api'
import { cargarPistas, nuevaReserva, paletaAbierta, pistas } from '../lib/estado'

const router = useRouter()
const dialogo = ref<HTMLDialogElement>()
const q = ref('')
const activo = ref(0)
const entrada = ref<HTMLInputElement>()

interface Orden { texto: string; ayuda?: string; icono: unknown; hacer: () => void }
const ir = (ruta: string) => () => void router.push(ruta)
const base = computed<Orden[]>(() => [
  { texto: 'Nueva reserva', ayuda: 'N', icono: CalendarPlus, hacer: () => (nuevaReserva.value = {}) },
  { texto: 'Ir a Hoy', icono: LayoutDashboard, hacer: ir('/') },
  { texto: 'Ir a Reservas', icono: CalendarDays, hacer: ir('/reservas') },
  { texto: 'Ir a Pistas', icono: LayoutGrid, hacer: ir('/pistas') },
  { texto: 'Crear pistas', ayuda: 'Varias de una vez', icono: Plus, hacer: ir('/pistas/nueva') },
  { texto: 'Ir a Tarifas', icono: Tags, hacer: ir('/tarifas') },
  { texto: 'Ir a Mi club', icono: Store, hacer: ir('/club') },
  ...(pistas.value ?? []).map((p) => ({ texto: p.nombre, ayuda: `${p.deporte} · abrir pista`, icono: LayoutGrid, hacer: ir(`/pistas/${p.id}`) })),
  { texto: 'Cerrar sesión', icono: LogOut, hacer: () => { sesion.fijar(null); void router.push('/entrar') } },
])
const sin = (s: string) => s.normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase()
const lista = computed(() => base.value.filter((o) => !q.value || sin(o.texto + ' ' + (o.ayuda ?? '')).includes(sin(q.value))))
watch(q, () => (activo.value = 0))

watch(paletaAbierta, async (v) => {
  if (v) {
    q.value = ''
    activo.value = 0
    if (!pistas.value) cargarPistas().catch(() => {})
    dialogo.value?.showModal()
    await nextTick()
    entrada.value?.focus()
  } else if (dialogo.value?.open) dialogo.value.close()
})

function tecla(e: KeyboardEvent) {
  if (e.key === 'ArrowDown') { e.preventDefault(); activo.value = Math.min(activo.value + 1, lista.value.length - 1) }
  else if (e.key === 'ArrowUp') { e.preventDefault(); activo.value = Math.max(activo.value - 1, 0) }
  else if (e.key === 'Enter') { e.preventDefault(); elegir(lista.value[activo.value]) }
}
function elegir(o?: Orden) {
  if (!o) return
  dialogo.value?.close()
  o.hacer()
}
</script>
<template>
  <dialog ref="dialogo" class="dialogo paleta" aria-label="Buscar o ir a" @close="paletaAbierta = false" @click.self="dialogo?.close()">
    <div class="buscar">
      <Search :size="18" />
      <input ref="entrada" v-model="q" placeholder="Busca una pista o di qué quieres hacer…" aria-label="Buscar" autocomplete="off" @keydown="tecla" />
      <kbd>esc</kbd>
    </div>
    <ul class="lista" role="listbox">
      <li v-for="(o, i) in lista" :key="o.texto" role="option" :aria-selected="i === activo" :class="{ on: i === activo }" @mousemove="activo = i" @click="elegir(o)">
        <component :is="o.icono" :size="17" />
        <span class="grow">{{ o.texto }}</span>
        <small v-if="o.ayuda">{{ o.ayuda }}</small>
      </li>
      <li v-if="!lista.length" class="nada">Nada que coincida con «{{ q }}».</li>
    </ul>
  </dialog>
</template>
<style scoped>
dialog.paleta { width: min(94vw, 560px); margin-top: 12vh; margin-bottom: auto; border-radius: 16px; }
.buscar { display: flex; align-items: center; gap: 12px; padding: 14px 16px; border-bottom: 1px solid var(--borde); color: var(--texto-3); }
.buscar input { flex: 1; border: 0; outline: 0; background: transparent; font: inherit; font-size: 16px; color: var(--texto); }
.lista { list-style: none; margin: 0; padding: 6px; max-height: min(52vh, 380px); overflow-y: auto; }
.lista li { display: flex; align-items: center; gap: 12px; padding: 10px 12px; border-radius: 10px; cursor: pointer; font-weight: 600; color: var(--texto-2); }
.lista li.on { background: var(--lima-suave); color: var(--lima); }
.lista small { font-weight: 600; color: var(--texto-3); }
.lista .nada { cursor: default; color: var(--texto-3); }
@media (max-width: 600px) { dialog.paleta { width: 100vw; margin: 0; max-height: 100dvh; border-radius: 0; } }
</style>
