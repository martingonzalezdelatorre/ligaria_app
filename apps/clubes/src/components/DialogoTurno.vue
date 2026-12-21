<script setup lang="ts">
import { computed, ref, watch } from 'vue'
import { Ban, CalendarX2, Lock, LockOpen, X } from 'lucide-vue-next'
import { api, type Excepcion } from '../api'
import { reloj, texto } from '../fechas'
import { avisar } from '../lib/estado'
import type { Bloque } from '../tipos'
import ReservaForm from './ReservaForm.vue'

const props = defineProps<{ bloque: Bloque | null }>()
const emit = defineEmits<{ cerrar: []; cambio: [] }>()

const dialogo = ref<HTMLDialogElement>()
const excepciones = ref<Excepcion[]>([])
const motivo = ref('')
const error = ref('')
const ocupado = ref(false)
const confirmar = ref(false)

const queCierran = computed(() => {
  const b = props.bloque
  if (!b?.turno || b.turno.estado !== 'NO_DISPONIBLE') return []
  return excepciones.value.filter((x) => !x.disponible && x.fecha === b.fecha && x.desde < reloj(b.hasta) && x.hasta > reloj(b.desde))
})

watch(
  () => props.bloque,
  async (b) => {
    motivo.value = error.value = ''
    confirmar.value = false
    excepciones.value = []
    if (!b) return void (dialogo.value?.open && dialogo.value.close())
    if (!dialogo.value?.open) dialogo.value?.showModal()
    if (b.turno?.estado === 'NO_DISPONIBLE') {
      try {
        excepciones.value = await api.excepciones(b.pista.id)
      } catch (e) {
        error.value = (e as Error).message
      }
    }
  },
)

async function accion(f: () => Promise<unknown>, hecho: string) {
  error.value = ''
  ocupado.value = true
  try {
    await f()
    avisar(hecho)
    emit('cambio')
    emit('cerrar')
  } catch (e) {
    error.value = (e as Error).message
    emit('cambio')
  } finally {
    ocupado.value = false
  }
}
const cancelar = () => accion(() => api.cancelarReserva(props.bloque!.reserva!.id), 'Reserva cancelada.')
const bloquear = () => {
  const b = props.bloque!
  return accion(() => api.crearExcepcion(b.pista.id, { fecha: b.fecha, desde: reloj(b.desde), hasta: reloj(b.hasta), disponible: false, precioHora: null, motivo: motivo.value.trim() || null }), 'Turno bloqueado.')
}
const desbloquear = () =>
  accion(async () => {
    for (const x of queCierran.value) await api.borrarExcepcion(props.bloque!.pista.id, x.id)
  }, 'Turno desbloqueado.')
</script>
<template>
  <dialog ref="dialogo" class="dialogo" @close="emit('cerrar')" @click.self="dialogo?.close()">
    <template v-if="bloque">
      <header class="cab">
        <div class="grow">
          <h3>{{ bloque.pista.nombre }}</h3>
          <p class="sub num">{{ texto(bloque.fecha, { weekday: 'long', day: 'numeric', month: 'long' }) }} · {{ reloj(bloque.desde) }}–{{ reloj(bloque.hasta) }}</p>
        </div>
        <button class="btn icon" aria-label="Cerrar" @click="dialogo?.close()"><X :size="18" /></button>
      </header>
      <div class="cuerpo">
        <template v-if="bloque.reserva">
          <div class="ficha">
            <span class="avatar" :class="bloque.reserva.origen === 'APP' ? 'menta' : ''">{{ (bloque.reserva.cliente ?? '?').slice(0, 2).toUpperCase() }}</span>
            <div class="grow">
              <b>{{ bloque.reserva.cliente ?? 'Sin nombre' }}</b>
              <p class="small muted">{{ bloque.reserva.origen === 'APP' ? 'Reservó desde la app' : 'Apuntada por el club' }}</p>
            </div>
            <b class="num">{{ bloque.reserva.precio.toLocaleString('es-ES') }} €</b>
          </div>
          <template v-if="!confirmar">
            <button class="btn danger" @click="confirmar = true"><CalendarX2 :size="17" /> Cancelar reserva</button>
          </template>
          <template v-else>
            <p class="sub">{{ bloque.reserva.origen === 'APP' ? 'Se avisará al jugador y el turno quedará libre.' : 'El turno volverá a quedar libre.' }}</p>
            <div class="row">
              <button class="btn danger grow" :disabled="ocupado" @click="cancelar">Sí, cancelar la reserva</button>
              <button class="btn ghost" @click="confirmar = false">No</button>
            </div>
          </template>
        </template>

        <template v-else-if="bloque.turno?.estado === 'LIBRE'">
          <ReservaForm :pista="bloque.pista" :turno="bloque.turno" @hecho="emit('cambio'); emit('cerrar')" />
          <details class="bloqueo">
            <summary><Ban :size="15" /> Bloquear este turno</summary>
            <div class="col mt-s">
              <input v-model="motivo" class="input" maxlength="120" placeholder="Motivo (opcional): clase, torneo, mantenimiento…" aria-label="Motivo del bloqueo" />
              <button class="btn ghost" :disabled="ocupado" @click="bloquear"><Lock :size="16" /> Bloquear</button>
            </div>
          </details>
        </template>

        <template v-else>
          <template v-if="queCierran.length">
            <p v-for="x in queCierran" :key="x.id" class="sub">Cerrado de {{ x.desde }} a {{ x.hasta }}{{ x.motivo ? `: ${x.motivo}` : '' }}. Al desbloquear se quita entera.</p>
            <button class="btn outline" :disabled="ocupado" @click="desbloquear"><LockOpen :size="16" /> Desbloquear</button>
          </template>
          <p v-else class="sub">Cerrado por el horario semanal. Se cambia en <RouterLink :to="`/pistas/${bloque.pista.id}?ver=horarios`">los horarios de la pista</RouterLink>.</p>
        </template>
        <p v-if="error" class="error-text" role="alert">{{ error }}</p>
      </div>
    </template>
  </dialog>
</template>
<style scoped>
.cab { display: flex; align-items: flex-start; gap: 10px; padding: 18px 14px 4px 22px; }
.cab h3 { font-size: 19px; }
.cab p::first-letter { text-transform: uppercase; }
.cuerpo { display: flex; flex-direction: column; gap: 14px; padding: 12px 22px 22px; overflow-y: auto; }
.ficha { display: flex; align-items: center; gap: 12px; padding: 12px; border-radius: 12px; background: var(--superficie-2); }
.bloqueo { border-top: 1px solid var(--borde); padding-top: 12px; }
.bloqueo summary { display: inline-flex; align-items: center; gap: 6px; cursor: pointer; color: var(--texto-2); font-weight: 650; font-size: 13.5px; list-style: none; }
.bloqueo summary::-webkit-details-marker { display: none; }
.bloqueo summary:hover { color: var(--texto); }
</style>
