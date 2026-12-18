<script setup lang="ts">
import { reactive } from 'vue'
import { ligas } from '@/api'
import { useAcciones } from '@/composables/useAcciones'
import { CATEGORIAS_EQUIPO, DEPORTES, ETQ_FORMATO, OPCIONES_JUEGOS, OPCIONES_SETS, rotuloAnios, tiposCompeticionDe } from '@/lib/dominio'
import AppModal from '@/components/AppModal.vue'

const props = defineProps<{ orgId: string; orgTipo?: string | null }>()
const emit = defineEmits<{ cerrar: []; creada: [] }>()
const { ejecutar, ocupado, ui } = useAcciones()
const tipos = tiposCompeticionDe(props.orgTipo)
const f = reactive({
  nombre: '', deporte: 'TENIS', tipo: tipos[0].codigo, formato: 'LIGA', inicio: '', fin: '', visibilidad: 'PUBLICA', categoria: '',
  victoria: 3, empate: 1, derrota: 0, juegos: 6, sets: 3, superTiebreak: false,
})
async function crear() {
  if (!f.nombre.trim()) return ui.avisar('Indica el nombre de la liga.', 'error')
  if (f.inicio && f.fin && f.fin < f.inicio) return ui.avisar('La fecha de fin no puede ser anterior a la de inicio.', 'error')
  await ejecutar(async () => {
    await ligas.crear(props.orgId, {
      nombre: f.nombre.trim(), deporte: f.deporte, tipo: f.tipo, fechaInicio: f.inicio || null, fechaFin: f.fin || null, visibilidad: f.visibilidad,
      puntosVictoria: f.victoria, puntosEmpate: f.empate, puntosDerrota: f.derrota, formato: f.formato,
      juegosPorSet: f.juegos, setsPorPartido: f.sets, superTiebreak: f.superTiebreak, categoriaEquipo: f.categoria || null,
    })
    ui.ok('Liga creada'); emit('creada'); emit('cerrar')
  })
}
</script>
<template>
  <AppModal titulo="Nueva liga" ancho @cerrar="emit('cerrar')">
    <div class="field"><label>Nombre de la liga</label><input v-model="f.nombre" class="input" placeholder="Liga de otoño 2026" autofocus /></div>
    <div class="form-grid">
      <div class="field"><label>Deporte</label><div class="seg"><button v-for="d in DEPORTES" :key="d.id" :class="{ on: f.deporte === d.id }" @click="f.deporte = d.id">{{ d.nombre }}</button></div></div>
      <div v-if="tipos.length > 1" class="field"><label>Tipo de competición</label><select v-model="f.tipo" class="select"><option v-for="t in tipos" :key="t.codigo" :value="t.codigo">{{ t.etiqueta }}</option></select></div>
    </div>
    <div class="field"><label>Formato</label><select v-model="f.formato" class="select"><option v-for="(n, k) in ETQ_FORMATO" :key="k" :value="k">{{ n }}</option></select></div>
    <div class="form-grid"><div class="field"><label>Inicio</label><input v-model="f.inicio" class="input" type="date" /></div><div class="field"><label>Fin</label><input v-model="f.fin" class="input" type="date" /></div></div>
    <div class="field"><label>Visibilidad</label><div class="seg"><button :class="{ on: f.visibilidad === 'PUBLICA' }" @click="f.visibilidad = 'PUBLICA'">Pública</button><button :class="{ on: f.visibilidad === 'PRIVADA' }" @click="f.visibilidad = 'PRIVADA'">Solo por invitación</button></div></div>
    <div class="field"><label>Categoría de edad de los equipos</label><select v-model="f.categoria" class="select"><option value="">Sin restricción</option><option v-for="c in CATEGORIAS_EQUIPO" :key="c.codigo" :value="c.codigo">{{ c.nombre }} · {{ rotuloAnios(c.codigo) }}</option></select></div>
    <div class="card col"><strong>Reglas del marcador</strong>
      <div class="form-grid"><div class="field"><label>Juegos por set</label><div class="seg"><button v-for="n in OPCIONES_JUEGOS" :key="n" :class="{ on: f.juegos === n }" @click="f.juegos = n">{{ n }}</button></div></div>
        <div class="field"><label>Al mejor de (sets)</label><div class="seg"><button v-for="n in OPCIONES_SETS" :key="n" :class="{ on: f.sets === n }" @click="f.sets = n">{{ n }}</button></div></div></div>
      <label v-if="f.sets > 1" class="check"><input v-model="f.superTiebreak" type="checkbox" /><span><span class="t">Súper tie-break en el set decisivo</span><br /><span class="hint">El último set se juega a 10 puntos.</span></span></label></div>
    <div class="card col"><strong>Puntuación</strong>
      <div class="form-grid"><div class="field"><label>Victoria</label><input v-model.number="f.victoria" class="input" type="number" min="0" /></div><div class="field"><label>Empate</label><input v-model.number="f.empate" class="input" type="number" min="0" /></div><div class="field"><label>Derrota</label><input v-model.number="f.derrota" class="input" type="number" min="0" /></div></div></div>
    <template #pie><button class="btn ghost" @click="emit('cerrar')">Cancelar</button><button class="btn" :disabled="ocupado" @click="crear">Crear liga</button></template>
  </AppModal>
</template>
