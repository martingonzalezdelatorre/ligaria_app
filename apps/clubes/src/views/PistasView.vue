<script setup lang="ts">
import { onMounted, ref } from 'vue'
import { useRouter } from 'vue-router'
import { api, type DatosPista, type Pista } from '../api'
import Cabecera from '../components/Cabecera.vue'
import FormPista from '../components/FormPista.vue'

const router = useRouter()
const pistas = ref<Pista[] | null>(null)
const nueva = ref<DatosPista | null>(null)
const error = ref('')
const guardando = ref(false)

const vacia = (): DatosPista => ({ nombre: '', deporte: 'Pádel', cubierta: false, duracionMin: 90, precioHora: 20, latitud: null, longitud: null, activa: false })

async function cargar() {
  error.value = ''
  try {
    pistas.value = await api.pistas()
  } catch (e) {
    error.value = (e as Error).message
  }
}

async function crear() {
  if (!nueva.value) return
  error.value = ''
  guardando.value = true
  try {
    const { id } = await api.crearPista(nueva.value)
    await router.push({ path: `/pistas/${id}`, query: { ver: 'horarios' } })
  } catch (e) {
    error.value = (e as Error).message
  } finally {
    guardando.value = false
  }
}

onMounted(cargar)
</script>
<template>
  <Cabecera />
  <main class="pagina col gap-l">
    <div class="row wrap between">
      <h1>Pistas</h1>
      <button v-if="!nueva" class="btn" @click="nueva = vacia()">Nueva pista</button>
    </div>
    <form v-if="nueva" class="card col" @submit.prevent="crear">
      <h2>Nueva pista</h2>
      <FormPista v-model="nueva" />
      <div class="row wrap">
        <button class="btn" :disabled="guardando">{{ guardando ? 'Creando…' : 'Crear y poner horarios' }}</button>
        <button type="button" class="btn text" @click="nueva = null">Cancelar</button>
      </div>
    </form>
    <p v-if="error" class="error-text" role="alert">{{ error }}</p>
    <p v-if="!pistas && !error" class="muted">Cargando…</p>
    <p v-else-if="pistas && !pistas.length && !nueva" class="muted">Todavía no hay pistas. Los jugadores verán tu club cuando publiques la primera.</p>
    <div class="grid c3">
      <RouterLink v-for="p in pistas" :key="p.id" :to="`/pistas/${p.id}`" class="card hover col gap-s tarjeta">
        <span class="strong">{{ p.nombre }}</span>
        <span class="sub">{{ p.deporte }} · {{ p.duracionMin }} min{{ p.cubierta ? ' · cubierta' : '' }}</span>
        <span class="small" :class="p.activa ? 'publicada' : 'muted'">{{ p.activa ? 'Publicada' : 'Sin publicar' }}</span>
      </RouterLink>
    </div>
  </main>
</template>
<style scoped>
.tarjeta { color: var(--texto); }
.tarjeta:hover { text-decoration: none; }
.publicada { color: var(--lima); font-weight: 800; }
</style>
