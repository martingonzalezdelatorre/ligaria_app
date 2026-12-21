<script setup lang="ts">
import { onMounted, ref } from 'vue'
import { api, type Excepcion, type Pista } from '../api'
import { medias } from '../horario'

const props = defineProps<{ pista: Pista }>()

const lista = ref<Excepcion[] | null>(null)
const error = ref('')
const guardando = ref(false)

const ahora = new Date()
const hoy = `${ahora.getFullYear()}-${String(ahora.getMonth() + 1).padStart(2, '0')}-${String(ahora.getDate()).padStart(2, '0')}`
const fecha = ref('')
const todoElDia = ref(true)
const desde = ref('09:00')
const hasta = ref('14:00')
const tipo = ref<'cerrar' | 'precio'>('cerrar')
const precio = ref(props.pista.precioHora)
const motivo = ref('')

async function cargar() {
  error.value = ''
  try {
    lista.value = await api.excepciones(props.pista.id)
  } catch (e) {
    error.value = (e as Error).message
  }
}

async function anadir() {
  error.value = ''
  guardando.value = true
  try {
    await api.crearExcepcion(props.pista.id, {
      fecha: fecha.value,
      desde: todoElDia.value ? '00:00' : desde.value,
      hasta: todoElDia.value ? '24:00' : hasta.value,
      disponible: tipo.value === 'precio',
      precioHora: tipo.value === 'precio' ? precio.value : null,
      motivo: motivo.value.trim() || null,
    })
    motivo.value = ''
    await cargar()
  } catch (e) {
    error.value = (e as Error).message
  } finally {
    guardando.value = false
  }
}

async function quitar(x: Excepcion) {
  error.value = ''
  try {
    await api.borrarExcepcion(props.pista.id, x.id)
    await cargar()
  } catch (e) {
    error.value = (e as Error).message
  }
}

const dia = (f: string) => new Date(`${f}T12:00:00`).toLocaleDateString('es-ES', { weekday: 'short', day: 'numeric', month: 'long', year: 'numeric' })

onMounted(cargar)
</script>
<template>
  <div class="col gap-l">
    <form class="card col" @submit.prevent="anadir">
      <h3>Nueva excepción</h3>
      <p class="sub">Para una fecha concreta: festivo, mantenimiento, torneo o precio especial. Cambia los turnos del horario semanal; no abre horas nuevas.</p>
      <div class="form-grid">
        <div class="field">
          <label for="e-fecha">Fecha</label>
          <input id="e-fecha" v-model="fecha" class="input" type="date" :min="hoy" required />
        </div>
        <div class="field">
          <label for="e-tipo">Qué pasa</label>
          <select id="e-tipo" v-model="tipo" class="select">
            <option value="cerrar">No se puede reservar</option>
            <option value="precio">Precio especial</option>
          </select>
        </div>
        <div v-if="tipo === 'precio'" class="field">
          <label for="e-precio">Precio por hora (€)</label>
          <input id="e-precio" v-model.number="precio" class="input" type="number" min="0" max="99999" step="0.5" required />
        </div>
        <div class="field">
          <label for="e-motivo">Motivo (opcional)</label>
          <input id="e-motivo" v-model="motivo" class="input" maxlength="120" />
        </div>
      </div>
      <label class="check"><input v-model="todoElDia" type="checkbox" /> Todo el día</label>
      <div v-if="!todoElDia" class="form-grid">
        <div class="field">
          <label for="e-desde">Desde</label>
          <select id="e-desde" v-model="desde" class="select">
            <option v-for="m in medias.slice(0, 48)" :key="m" :value="m">{{ m }}</option>
          </select>
        </div>
        <div class="field">
          <label for="e-hasta">Hasta</label>
          <select id="e-hasta" v-model="hasta" class="select">
            <option v-for="m in medias.slice(1)" :key="m" :value="m">{{ m }}</option>
          </select>
        </div>
      </div>
      <button class="btn" :disabled="guardando">Añadir</button>
    </form>
    <p v-if="error" class="error-text" role="alert">{{ error }}</p>
    <p v-if="lista && !lista.length" class="muted">No hay excepciones próximas.</p>
    <div v-if="lista?.length" class="card flat list">
      <div v-for="x in lista" :key="x.id" class="list-item">
        <div class="grow">
          <div class="strong">{{ dia(x.fecha) }} · {{ x.desde === '00:00' && x.hasta === '24:00' ? 'todo el día' : `${x.desde}–${x.hasta}` }}</div>
          <div class="sub">{{ x.disponible ? `Precio especial: ${x.precioHora} €/h` : 'No se puede reservar' }}{{ x.motivo ? ` · ${x.motivo}` : '' }}</div>
        </div>
        <button type="button" class="btn text s" @click="quitar(x)">Quitar</button>
      </div>
    </div>
  </div>
</template>
