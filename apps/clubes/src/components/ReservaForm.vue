<script setup lang="ts">
import { computed, onMounted, ref } from 'vue'
import { Repeat } from 'lucide-vue-next'
import { api, type Pista, type Turno } from '../api'
import { enZona, sumar, texto } from '../fechas'
import { avisar, cargarClientes, clientes, recordarCliente, zonaClub } from '../lib/estado'

const props = defineProps<{ pista: Pista; turno: Pick<Turno, 'inicio' | 'precio'> }>()
const emit = defineEmits<{ hecho: [] }>()

const nombre = ref('')
const semanas = ref(1)
const ocupado = ref(false)
const error = ref('')
const entrada = ref<HTMLInputElement>()
const dia = computed(() => enZona(props.turno.inicio, zonaClub()))
const total = computed(() => Math.round(props.turno.precio * semanas.value * 100) / 100)
// Los nombres más habituales aparecen como atajos: un toque en vez de teclear.
const atajos = computed(() => clientes.value.filter((c) => !nombre.value || c.toLowerCase().includes(nombre.value.toLowerCase())).slice(0, 5))

async function reservar() {
  const quien = nombre.value.trim()
  if (!quien || ocupado.value) return
  error.value = ''
  ocupado.value = true
  try {
    await api.reservar(props.pista.id, props.turno.inicio, quien)
    let hechas = 1
    const omitidas: string[] = []
    // Cada semana se busca el turno de la misma hora: así un cambio de horario (verano/invierno) no descuadra la serie.
    for (let k = 1; k < semanas.value; k++) {
      const fecha = sumar(dia.value.fecha, 7 * k)
      try {
        const t = (await api.turnos(props.pista.id, fecha, 1)).find((x) => {
          const z = enZona(x.inicio, zonaClub())
          return z.fecha === fecha && z.minutos === dia.value.minutos
        })
        if (t?.estado !== 'LIBRE') throw new Error('ocupado')
        await api.reservar(props.pista.id, t.inicio, quien)
        hechas++
      } catch {
        omitidas.push(texto(fecha, { day: 'numeric', month: 'short' }))
      }
    }
    recordarCliente(quien)
    avisar(
      hechas > 1 || omitidas.length
        ? `${hechas} ${hechas === 1 ? 'reserva creada' : 'reservas creadas'} para ${quien}.${omitidas.length ? ` Sin hueco: ${omitidas.join(', ')}.` : ''}`
        : `Reserva de ${quien} creada.`,
    )
    emit('hecho')
  } catch (e) {
    error.value = (e as Error).message
  } finally {
    ocupado.value = false
  }
}

onMounted(() => {
  cargarClientes()
  entrada.value?.focus()
})
</script>
<template>
  <form class="col" @submit.prevent="reservar">
    <div class="field">
      <label for="rf-cliente">Reservar a nombre de</label>
      <input id="rf-cliente" ref="entrada" v-model="nombre" class="input" maxlength="120" required autocomplete="off" placeholder="Nombre del jugador" />
      <div v-if="atajos.length" class="atajos" role="group" aria-label="Clientes habituales">
        <button v-for="c in atajos" :key="c" type="button" class="atajo" @click="nombre = c">{{ c }}</button>
      </div>
    </div>
    <div class="field">
      <label for="rf-repetir"><Repeat :size="13" class="ico" /> Repetir</label>
      <select id="rf-repetir" v-model.number="semanas" class="select">
        <option :value="1">Solo este día</option>
        <option :value="4">Cada semana · 4 semanas</option>
        <option :value="8">Cada semana · 8 semanas</option>
        <option :value="12">Cada semana · 12 semanas</option>
      </select>
      <p v-if="semanas > 1" class="hint">Se reserva el mismo día y hora. Si algún día ya está ocupado, se salta y te lo digo.</p>
    </div>
    <p v-if="error" class="error-text" role="alert">{{ error }}</p>
    <button class="btn" :disabled="ocupado || !nombre.trim()">{{ ocupado ? 'Reservando…' : `Reservar · ${total.toLocaleString('es-ES')} €` }}</button>
  </form>
</template>
<style scoped>
.ico { vertical-align: -2px; margin-right: 2px; }
.atajos { display: flex; flex-wrap: wrap; gap: 6px; }
.atajo { border: 1px solid var(--borde); background: var(--superficie-2); border-radius: 999px; padding: 3px 11px; font-size: 12.5px; font-weight: 650; color: var(--texto-2); }
.atajo:hover { background: var(--lima-suave); border-color: rgba(37, 99, 235, .3); color: var(--lima); }
</style>
