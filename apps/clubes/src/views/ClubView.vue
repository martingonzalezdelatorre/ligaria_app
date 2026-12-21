<script setup lang="ts">
import { computed, onMounted, ref } from 'vue'
import { MapPin, Store } from 'lucide-vue-next'
import { api, type Club, type Pista } from '../api'
import Cabecera from '../components/Cabecera.vue'
import MapaUbicacion, { type Punto } from '../components/MapaUbicacion.vue'

const club = ref<Club | null>(null)
const pistas = ref<Pista[]>([])
const error = ref('')
const aviso = ref('')
const guardando = ref(false)

const punto = computed<Punto | null>({
  get: () => (club.value?.latitud != null && club.value.longitud != null ? { lat: club.value.latitud, lng: club.value.longitud } : null),
  set: (p) => {
    if (!club.value) return
    club.value.latitud = p?.lat ?? null
    club.value.longitud = p?.lng ?? null
    aviso.value = ''
  },
})

async function cargar() {
  error.value = ''
  try {
    club.value = await api.miClub()
    pistas.value = await api.pistas().catch(() => [])
  } catch (e) {
    error.value = (e as Error).message
  }
}

async function guardar() {
  if (!club.value) return
  error.value = aviso.value = ''
  guardando.value = true
  try {
    club.value = await api.guardarClub(club.value)
    aviso.value = 'Datos guardados.'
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
    <p v-if="!club && !error" class="muted">Cargando…</p>
    <div v-if="!club && error" class="card col">
      <p class="error-text" role="alert">{{ error }}</p>
      <button class="btn outline" @click="cargar">Reintentar</button>
    </div>
    <form v-if="club" class="col gap-l" @submit.prevent="guardar" @input="aviso = ''">
      <section class="hero">
        <p class="sobre">Mi club</p>
        <h1>{{ club.nombre }}</h1>
        <p class="sub mt-s">Así verán tu club los jugadores en Ligaria Friends.</p>
        <div class="hero-datos">
          <div class="dato"><b>{{ pistas.length }}</b><span>{{ pistas.length === 1 ? 'pista' : 'pistas' }}</span></div>
          <div class="dato"><b>{{ pistas.filter((p) => p.activa).length }}</b><span>publicadas</span></div>
          <div class="dato"><b>{{ club.ciudad || '—' }}</b><span>ciudad</span></div>
        </div>
      </section>
      <section class="card seccion">
        <div class="seccion-cab">
          <span class="icono"><Store :size="20" /></span>
          <div><h2>Datos del club</h2><p>Contacto y descripción que ven los jugadores.</p></div>
        </div>
        <div class="form-grid">
          <div class="field">
            <label for="nombre">Nombre</label>
            <input id="nombre" v-model="club.nombre" class="input" maxlength="160" required />
          </div>
          <div class="field">
            <label for="telefono">Teléfono</label>
            <input id="telefono" v-model="club.telefono" class="input" type="tel" maxlength="30" />
          </div>
          <div class="field">
            <label for="direccion">Dirección</label>
            <input id="direccion" v-model="club.direccion" class="input" maxlength="250" autocomplete="street-address" />
          </div>
          <div class="field">
            <label for="ciudad">Ciudad</label>
            <input id="ciudad" v-model="club.ciudad" class="input" maxlength="120" />
          </div>
        </div>
        <div class="field">
          <label for="descripcion">Descripción</label>
          <textarea id="descripcion" v-model="club.descripcion" class="textarea" rows="3" maxlength="1000" />
        </div>
      </section>
      <section class="card seccion">
        <div class="seccion-cab">
          <span class="icono"><MapPin :size="20" /></span>
          <div><h2>Ubicación</h2><p>Marca en el mapa dónde está tu club.</p></div>
        </div>
        <MapaUbicacion v-model="punto" />
      </section>
      <p v-if="error" class="error-text" role="alert">{{ error }}</p>
      <div class="row wrap">
        <button class="btn" :disabled="guardando">{{ guardando ? 'Guardando…' : 'Guardar' }}</button>
        <span v-if="aviso" class="sub" role="status">{{ aviso }}</span>
      </div>
    </form>
  </main>
</template>
