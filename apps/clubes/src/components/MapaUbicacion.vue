<script setup lang="ts">
import L from 'leaflet'
import { onBeforeUnmount, onMounted, ref, watch } from 'vue'

export interface Punto { lat: number; lng: number }

const punto = defineModel<Punto | null>({ required: true })
const props = withDefaults(defineProps<{ titulo?: string; ayuda?: string }>(), {
  titulo: 'Ubicación del club',
  ayuda: 'Pulsa en el mapa para marcar el club.',
})
const caja = ref<HTMLElement>()
const aviso = ref('')
let mapa: L.Map
let marca: L.Marker | null = null

const icono = L.divIcon({ className: 'pin', iconSize: [22, 22], iconAnchor: [11, 11] })
const redondear = (n: number) => Math.round(n * 1e6) / 1e6
const fijar = (p: L.LatLng) => {
  const q = p.wrap()
  punto.value = { lat: redondear(q.lat), lng: redondear(q.lng) }
}

function pintar() {
  const p = punto.value
  if (!p) {
    marca?.remove()
    marca = null
    return
  }
  if (marca) marca.setLatLng(p)
  else marca = L.marker(p, { icon: icono, draggable: true, title: props.titulo })
    .addTo(mapa)
    .on('dragend', () => fijar(marca!.getLatLng()))
}

function miPosicion() {
  aviso.value = ''
  navigator.geolocation.getCurrentPosition(
    (g) => {
      punto.value = { lat: redondear(g.coords.latitude), lng: redondear(g.coords.longitude) }
      mapa.setView(punto.value, 16)
    },
    () => (aviso.value = 'No se pudo obtener tu posición. Marca el punto en el mapa.'),
  )
}

onMounted(() => {
  // Sin punto marcado se enseña España entera.
  mapa = L.map(caja.value!).setView(punto.value ?? [40.2, -3.7], punto.value ? 16 : 5)
  L.tileLayer('https://tile.openstreetmap.org/{z}/{x}/{y}.png', {
    maxZoom: 19,
    attribution: '&copy; colaboradores de <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a>',
  }).addTo(mapa)
  mapa.on('click', (e: L.LeafletMouseEvent) => fijar(e.latlng))
  pintar()
})
onBeforeUnmount(() => mapa.remove())
watch(punto, pintar)
</script>
<template>
  <div class="col">
    <div ref="caja" class="mapa" />
    <div class="row wrap">
      <slot name="accion" />
      <span class="sub mapa-ayuda">{{ punto ? `${punto.lat}, ${punto.lng}` : ayuda }}</span>
      <button type="button" class="btn ghost s" @click="miPosicion">Usar mi posición</button>
      <button v-if="punto" type="button" class="btn text s" @click="punto = null">Quitar</button>
    </div>
    <p v-if="aviso" class="error-text">{{ aviso }}</p>
  </div>
</template>
<style>
.mapa { height: 300px; border-radius: var(--radio-m); border: 1px solid var(--borde); isolation: isolate; }
.mapa-ayuda { flex: 1 1 200px; } /* con menos sitio salta de línea en vez de aplastarse */
.pin { border-radius: 50%; background: var(--lima); border: 4px solid #fff; box-shadow: 0 0 0 2px var(--lima); }
</style>
