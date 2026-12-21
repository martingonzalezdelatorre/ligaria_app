<script setup lang="ts">
import { computed, onBeforeUnmount, onMounted, ref } from 'vue'
import { onBeforeRouteLeave } from 'vue-router'
import { MapPin, Phone, Search } from 'lucide-vue-next'
import { api, type Club, type Pista } from '../api'
import { avisar, club as clubGlobal } from '../lib/estado'
import MapaUbicacion, { type Punto } from '../components/MapaUbicacion.vue'

const club = ref<Club | null>(null)
const pistas = ref<Pista[]>([])
const error = ref('')
const aviso = ref('')
const guardando = ref(false)
const original = ref('')
const foto = (c: Club | null) => JSON.stringify([c?.nombre, c?.telefono, c?.direccion, c?.ciudad, c?.descripcion, c?.latitud, c?.longitud])
const cambios = computed(() => !!club.value && foto(club.value) !== original.value)
const sinUbicar = computed(() => !!club.value && (club.value.latitud == null || club.value.longitud == null))
const publicadas = computed(() => pistas.value.filter((p) => p.activa).length)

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
    original.value = foto(club.value)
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
    clubGlobal.value = club.value
    original.value = foto(club.value)
    aviso.value = ''
    avisar('Datos del club guardados.')
  } catch (e) {
    error.value = (e as Error).message
  } finally {
    guardando.value = false
  }
}

const mac = /Mac|iPhone|iPad/.test(navigator.platform)
const buscando = ref(false)
/** Busca la dirección escrita y pone el marcador del mapa: así no hay que localizarla a mano. */
async function ubicar() {
  const c = club.value
  if (!c) return
  const q = [c.direccion, c.ciudad].filter(Boolean).join(', ')
  if (!q) return void avisar('Escribe antes la dirección y la ciudad.', 'error')
  buscando.value = true
  try {
    const r = await fetch(`https://nominatim.openstreetmap.org/search?format=json&limit=1&q=${encodeURIComponent(q)}`, { headers: { Accept: 'application/json' }, signal: AbortSignal.timeout(10000) })
    const [primero] = (await r.json()) as { lat: string; lon: string }[]
    if (!primero) return void avisar('No encuentro esa dirección. Márcala en el mapa a mano.', 'error')
    punto.value = { lat: Number(primero.lat), lng: Number(primero.lon) }
    avisar('Dirección ubicada. Revisa el marcador y guarda.')
  } catch {
    avisar('No se pudo buscar la dirección. Márcala en el mapa a mano.', 'error')
  } finally {
    buscando.value = false
  }
}

function atajo(e: KeyboardEvent) {
  if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === 's') {
    e.preventDefault()
    guardar()
  }
}
onMounted(() => {
  cargar()
  addEventListener('keydown', atajo)
})
onBeforeUnmount(() => removeEventListener('keydown', atajo))
onBeforeRouteLeave(() => !cambios.value || confirm('Tienes cambios sin guardar. ¿Salir sin guardarlos?'))
</script>
<template>
  <main class="pagina ancha col">
    <p v-if="!club && !error" class="muted">Cargando…</p>
    <div v-if="!club && error" class="card col">
      <p class="error-text" role="alert">{{ error }}</p>
      <button class="btn outline" @click="cargar">Reintentar</button>
    </div>
    <form v-if="club" class="col gap-l" @submit.prevent="guardar" @input="aviso = ''">
      <header class="cabecera">
        <div>
          <h1>Mi club</h1>
          <p class="sub">Así te ven los jugadores en Ligaria Friends · {{ pistas.length }} {{ pistas.length === 1 ? 'pista' : 'pistas' }}, {{ publicadas }} {{ publicadas === 1 ? 'publicada' : 'publicadas' }}.</p>
        </div>
        <div class="row">
          <span v-if="cambios" class="hint sin-guardar"><i /> Cambios sin guardar</span>
          <span v-else class="hint solo-escritorio"><kbd>{{ mac ? '⌘' : 'Ctrl' }}</kbd> <kbd>S</kbd> guarda</span>
          <button class="btn" :disabled="guardando || !cambios">{{ guardando ? 'Guardando…' : 'Guardar cambios' }}</button>
        </div>
      </header>

      <div class="card dos">
        <div class="col lado">
          <div class="field">
            <label for="nombre">Nombre</label>
            <input id="nombre" v-model="club.nombre" class="input" maxlength="160" required />
          </div>
          <div class="field">
            <label for="telefono">Teléfono</label>
            <input id="telefono" v-model="club.telefono" class="input" type="tel" maxlength="30" placeholder="Para que te contacten los jugadores" />
          </div>
          <div class="field">
            <label for="descripcion">Descripción</label>
            <textarea id="descripcion" v-model="club.descripcion" class="textarea" rows="4" maxlength="1000" placeholder="Qué ofrece tu club: pistas, servicios, ambiente…" />
            <span class="hint contador num">{{ (club.descripcion ?? '').length }}/1000</span>
          </div>

          <div class="vista" aria-label="Vista previa">
            <span class="label">Así lo verán los jugadores</span>
            <div class="ficha">
              <b>{{ club.nombre || 'Nombre del club' }}</b>
              <span v-if="club.direccion || club.ciudad" class="linea"><MapPin :size="14" /> {{ [club.direccion, club.ciudad].filter(Boolean).join(', ') }}</span>
              <span v-if="club.telefono" class="linea"><Phone :size="14" /> {{ club.telefono }}</span>
              <p v-if="club.descripcion" class="desc">{{ club.descripcion }}</p>
              <p v-else class="desc vacia">Añade una descripción para presentar tu club.</p>
              <span v-if="sinUbicar" class="chip aviso-chip">Sin ubicar en el mapa: no aparecerás en las búsquedas cercanas</span>
            </div>
          </div>
        </div>

        <div class="col lado">
          <div class="direccion">
            <div class="field grow">
              <label for="direccion">Dirección</label>
              <input id="direccion" v-model="club.direccion" class="input" maxlength="250" autocomplete="street-address" />
            </div>
            <div class="field ciudad">
              <label for="ciudad">Ciudad</label>
              <input id="ciudad" v-model="club.ciudad" class="input" maxlength="120" />
            </div>
          </div>
          <MapaUbicacion v-model="punto">
            <template #accion><button type="button" class="btn outline s" :disabled="buscando" @click="ubicar"><Search :size="15" /> {{ buscando ? 'Buscando…' : 'Ubicar mi dirección' }}</button></template>
          </MapaUbicacion>
        </div>
      </div>

      <p v-if="error" class="error-text" role="alert">{{ error }}</p>
    </form>
  </main>
</template>
<style scoped>
.ancha { max-width: 1040px; }
.cabecera { display: flex; align-items: flex-end; justify-content: space-between; gap: 12px 24px; flex-wrap: wrap; }
.cabecera h1 { margin: 0; }
.cabecera .sub { margin-top: 4px; }
.dos { display: grid; grid-template-columns: minmax(0, 1fr); gap: 24px 36px; padding: 24px; }
.lado { gap: 16px; align-content: start; }
.direccion { display: flex; gap: 14px; }
.ciudad { width: 38%; }
.contador { align-self: flex-end; margin-top: -4px; }
.sin-guardar { display: inline-flex; align-items: center; gap: 6px; color: #8a5a00; font-weight: 650; }
.sin-guardar i { width: 8px; height: 8px; border-radius: 50%; background: #e0a100; }
.vista { display: flex; flex-direction: column; gap: 8px; padding: 14px; border-radius: 12px; background: var(--superficie-2); }
.ficha { display: flex; flex-direction: column; gap: 6px; padding: 14px 16px; border-radius: 12px; background: var(--superficie); box-shadow: var(--sombra-tarjeta); }
.ficha b { font-size: 16px; }
.linea { display: inline-flex; align-items: center; gap: 6px; color: var(--texto-2); font-size: 13.5px; }
.desc { margin: 4px 0 0; font-size: 13.5px; color: var(--texto-2); display: -webkit-box; -webkit-line-clamp: 3; -webkit-box-orient: vertical; overflow: hidden; white-space: pre-line; }
.desc.vacia { color: var(--texto-3); font-style: italic; }
.aviso-chip { background: #fdf0d6; color: #8a5a00; align-self: flex-start; white-space: normal; }
@media (min-width: 900px) { .dos { grid-template-columns: minmax(0, 5fr) minmax(0, 6fr); } }
</style>
