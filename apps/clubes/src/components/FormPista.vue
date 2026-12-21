<script setup lang="ts">
import { computed, ref } from 'vue'
import { deportes, type DatosPista } from '../api'
import MapaUbicacion, { type Punto } from './MapaUbicacion.vue'

const pista = defineModel<DatosPista>({ required: true })
const aparte = ref(pista.value.latitud != null)

const punto = computed<Punto | null>({
  get: () => (pista.value.latitud != null && pista.value.longitud != null ? { lat: pista.value.latitud, lng: pista.value.longitud } : null),
  set: (p) => Object.assign(pista.value, { latitud: p?.lat ?? null, longitud: p?.lng ?? null }),
})
function cambiarAparte() {
  if (!aparte.value) punto.value = null
}
</script>
<template>
  <div class="col">
    <div class="form-grid">
      <div class="field">
        <label for="p-nombre">Nombre</label>
        <input id="p-nombre" v-model="pista.nombre" class="input" maxlength="120" placeholder="Pista 1" required />
      </div>
      <div class="field">
        <label for="p-deporte">Deporte</label>
        <select id="p-deporte" v-model="pista.deporte" class="select">
          <option v-for="d in deportes" :key="d" :value="d">{{ d }}</option>
        </select>
      </div>
      <div class="field">
        <label for="p-duracion">Duración de cada reserva</label>
        <select id="p-duracion" v-model.number="pista.duracionMin" class="select">
          <option :value="60">60 minutos</option>
          <option :value="90">90 minutos</option>
        </select>
      </div>
      <div class="field">
        <label for="p-precio">Precio base por hora (€)</label>
        <input id="p-precio" v-model.number="pista.precioHora" class="input" type="number" min="0" max="99999" step="0.5" required />
      </div>
    </div>
    <label class="check"><input v-model="pista.cubierta" type="checkbox" /> Pista cubierta</label>
    <label class="check"><input v-model="aparte" type="checkbox" @change="cambiarAparte" /> Está en un sitio distinto al club</label>
    <MapaUbicacion v-if="aparte" v-model="punto" titulo="Ubicación de la pista" ayuda="Pulsa en el mapa para marcar la pista." />
  </div>
</template>
