<script setup lang="ts">
import { computed, ref, watch } from 'vue'
import { CalendarPlus, X } from 'lucide-vue-next'
import { api, type Turno } from '../api'
import { enZona, reloj, sumar, texto } from '../fechas'
import { cargarPistas, hoyClub, nuevaReserva, pistas, zonaClub } from '../lib/estado'
import ReservaForm from './ReservaForm.vue'

const emit = defineEmits<{ cambio: [] }>()
const dialogo = ref<HTMLDialogElement>()
const pistaId = ref('')
const fecha = ref('')
const turnos = ref<Turno[] | null>(null)
const elegido = ref<Turno | null>(null)
const error = ref('')

const activas = computed(() => (pistas.value ?? []).filter((p) => p.activa))
const pista = computed(() => activas.value.find((p) => p.id === pistaId.value) ?? null)
const libres = computed(() => (turnos.value ?? []).filter((t) => t.estado === 'LIBRE' && enZona(t.inicio, zonaClub()).fecha === fecha.value))
const hora = (t: Turno) => reloj(enZona(t.inicio, zonaClub()).minutos)
const proximos = computed(() => Array.from({ length: 7 }, (_, i) => sumar(hoyClub(), i)))

async function cargarTurnos() {
  turnos.value = null
  elegido.value = null
  error.value = ''
  if (!pistaId.value || !fecha.value) return
  const quien = pistaId.value + fecha.value
  try {
    const t = await api.turnos(pistaId.value, fecha.value, 1)
    if (quien === pistaId.value + fecha.value) turnos.value = t
  } catch (e) {
    error.value = (e as Error).message
    turnos.value = []
  }
}

watch(nuevaReserva, async (v) => {
  if (!v) return void (dialogo.value?.open && dialogo.value.close())
  if (!pistas.value) await cargarPistas().catch(() => {})
  pistaId.value = v.pistaId && activas.value.some((p) => p.id === v.pistaId) ? v.pistaId : (activas.value[0]?.id ?? '')
  fecha.value = v.fecha ?? hoyClub()
  dialogo.value?.showModal()
  cargarTurnos()
})
watch([pistaId, fecha], cargarTurnos)

const hecho = () => {
  emit('cambio')
  dialogo.value?.close()
}
</script>
<template>
  <dialog ref="dialogo" class="dialogo" @close="nuevaReserva = null" @click.self="dialogo?.close()">
    <header class="cab">
      <span class="icono"><CalendarPlus :size="19" /></span>
      <h3 class="grow">Nueva reserva</h3>
      <button class="btn icon" aria-label="Cerrar" @click="dialogo?.close()"><X :size="18" /></button>
    </header>
    <div class="cuerpo">
      <div v-if="!activas.length" class="info">
        Aún no hay pistas publicadas. <RouterLink to="/pistas" @click="dialogo?.close()">Crea y publica una pista</RouterLink> para poder reservar.
      </div>
      <template v-else>
        <div class="form-grid">
          <div class="field">
            <label for="nr-pista">Pista</label>
            <select id="nr-pista" v-model="pistaId" class="select">
              <option v-for="p in activas" :key="p.id" :value="p.id">{{ p.nombre }} · {{ p.deporte }}</option>
            </select>
          </div>
          <div class="field">
            <label for="nr-fecha">Día</label>
            <input id="nr-fecha" v-model="fecha" class="input" type="date" :min="hoyClub()" />
          </div>
        </div>
        <div class="dias" role="group" aria-label="Próximos días">
          <button v-for="d in proximos" :key="d" type="button" class="dia" :class="{ on: fecha === d }" @click="fecha = d">
            <span>{{ texto(d, { weekday: 'short' }) }}</span><b>{{ texto(d, { day: 'numeric' }) }}</b>
          </button>
        </div>

        <div class="field">
          <span class="label">Hora</span>
          <div v-if="!turnos" class="huecos"><i v-for="n in 8" :key="n" class="skeleton" /></div>
          <p v-else-if="!libres.length" class="sub">No quedan turnos libres ese día. Prueba con otro día o con otra pista.</p>
          <div v-else class="huecos" role="group" aria-label="Turnos libres">
            <button v-for="t in libres" :key="t.inicio" type="button" class="hueco num" :class="{ on: elegido?.inicio === t.inicio }" @click="elegido = t">
              {{ hora(t) }}<small>{{ t.precio }} €</small>
            </button>
          </div>
        </div>
        <ReservaForm v-if="pista && elegido" :key="elegido.inicio" :pista="pista" :turno="elegido" @hecho="hecho" />
        <p v-if="error" class="error-text" role="alert">{{ error }}</p>
      </template>
    </div>
  </dialog>
</template>
<style scoped>
dialog.dialogo { width: min(94vw, 540px); }
.cab { display: flex; align-items: center; gap: 12px; padding: 18px 14px 6px 22px; }
.cab h3 { font-size: 19px; }
.cuerpo { display: flex; flex-direction: column; gap: 14px; padding: 12px 22px 22px; overflow-y: auto; }
.dias { display: grid; grid-template-columns: repeat(7, 1fr); gap: 6px; }
.dia { display: flex; flex-direction: column; align-items: center; gap: 1px; padding: 7px 0; border-radius: 10px; border: 1px solid var(--borde); background: var(--superficie); font-size: 11.5px; color: var(--texto-3); }
.dia span::first-letter { text-transform: uppercase; }
.dia b { font-size: 15px; color: var(--texto); }
.dia:hover { border-color: var(--borde-fuerte); }
.dia.on { background: var(--lima); border-color: var(--lima); color: rgba(255, 255, 255, .8); }
.dia.on b { color: #fff; }
.huecos { display: grid; grid-template-columns: repeat(auto-fill, minmax(78px, 1fr)); gap: 6px; }
.huecos .skeleton { height: 46px; }
.hueco { display: flex; flex-direction: column; align-items: center; padding: 7px 0; border-radius: 10px; border: 1px solid var(--borde-fuerte); background: var(--superficie); font-weight: 750; font-size: 14.5px; }
.hueco small { font-size: 11.5px; font-weight: 600; color: var(--texto-3); }
.hueco:hover { border-color: var(--lima); }
.hueco.on { background: var(--lima-suave); border-color: var(--lima); color: var(--lima); box-shadow: inset 0 0 0 1px var(--lima); }
</style>
