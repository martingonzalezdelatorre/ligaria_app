<script setup lang="ts">
import { computed, reactive, ref } from 'vue'
import { Plus, Trash2, UserPlus, ArrowUp, ArrowDown } from 'lucide-vue-next'
import { ligas } from '@/api'
import type { Liga } from '@/api/types'
import { useAsync } from '@/composables/useAsync'
import { useAcciones } from '@/composables/useAcciones'
import { CATEGORIAS_EQUIPO, CRITERIOS_DESEMPATE, OPCIONES_JUEGOS, OPCIONES_SETS, aInputFecha, rotuloAnios } from '@/lib/dominio'

const props = defineProps<{ liga: Liga }>()
const emit = defineEmits<{ cambio: [] }>()
const { ejecutar, ocupado, ui } = useAcciones()
const l = props.liga
const g = reactive({ nombre: l.nombre, inicio: aInputFecha(l.fechaInicio), fin: aInputFecha(l.fechaFin) })
const m = reactive({ juegos: l.juegosPorSet ?? 6, sets: l.setsPorPartido ?? 3, superTiebreak: !!l.superTiebreak })
const p = reactive({ victoria: l.puntosVictoria ?? 3, empate: l.puntosEmpate ?? 1, derrota: l.puntosDerrota ?? 0 })
const orden = ref<string[]>(l.desempate ? l.desempate.split(',') : ['DIF_PARTIDOS', 'DIF_SETS', 'DIF_JUEGOS'])
const catEquipo = ref(l.categoriaEquipo ?? '')
const bloqueada = computed(() => l.estado === 'en_curso' || l.estado === 'finalizada')

async function guardar(fn: () => Promise<unknown>, msg = 'Cambios guardados') { await ejecutar(async () => { await fn(); ui.ok(msg); emit('cambio') }) }
const usados = computed(() => CRITERIOS_DESEMPATE.filter((c) => orden.value.includes(c.id)))
const libres = computed(() => CRITERIOS_DESEMPATE.filter((c) => !orden.value.includes(c.id)))
function mover(i: number, d: number) { const j = i + d; if (j < 0 || j >= orden.value.length) return; const a = [...orden.value];[a[i], a[j]] = [a[j], a[i]]; orden.value = a }

const cats = useAsync(() => ligas.categorias(l.id))
const nc = reactive({ nombre: '', genero: '', min: '' as string | number, max: '' as string | number, nivel: '' })
async function crearCat() {
  if (!nc.nombre.trim()) return
  await ejecutar(async () => { await ligas.crearCategoria(l.id, { nombre: nc.nombre.trim(), genero: nc.genero || null, edadMin: nc.min === '' ? null : Number(nc.min), edadMax: nc.max === '' ? null : Number(nc.max), nivel: nc.nivel.trim() || null }); Object.assign(nc, { nombre: '', genero: '', min: '', max: '', nivel: '' }); await cats.recargar() })
}
async function borrarCat(id: string) { if (await ui.confirmar('¿Eliminar la categoría?', { peligro: true, etiqueta: 'Eliminar' })) await ejecutar(async () => { await ligas.eliminarCategoria(id); await cats.recargar() }) }

const orgs = useAsync(() => ligas.organizadores(l.id).catch(() => []))
const email = ref('')
async function asignar() {
  if (!email.value.includes('@')) return
  await ejecutar(async () => { const r = await ligas.asignarOrganizador(l.id, email.value); ui.ok(r === 'pendiente' ? 'Invitación enviada' : 'Co-organizador añadido'); email.value = ''; await orgs.recargar() })
}
</script>
<template>
  <div class="col gap-l">
    <p v-if="bloqueada" class="avisos small">La liga está {{ l.estado === 'en_curso' ? 'en curso' : 'finalizada' }}: algunas reglas ya no se pueden cambiar.</p>

    <section class="card col"><h3>General</h3>
      <div class="field"><label>Nombre</label><input v-model="g.nombre" class="input" /></div>
      <div class="form-grid"><div class="field"><label>Inicio</label><input v-model="g.inicio" class="input" type="date" /></div><div class="field"><label>Fin</label><input v-model="g.fin" class="input" type="date" /></div></div>
      <button class="btn" style="align-self: flex-start" :disabled="ocupado" @click="guardar(() => ligas.editar(l.id, g.nombre.trim(), g.inicio || null, g.fin || null))">Guardar</button></section>

    <section class="card col"><h3>Categoría de edad de los equipos</h3>
      <select v-model="catEquipo" class="select" style="max-width: 420px"><option v-for="c in CATEGORIAS_EQUIPO" :key="c.codigo" :value="c.codigo">{{ c.nombre }} · {{ rotuloAnios(c.codigo) }}</option></select>
      <button class="btn" style="align-self: flex-start" :disabled="ocupado || !catEquipo || bloqueada" @click="guardar(() => ligas.categoriaEquipo(l.id, catEquipo))">Guardar categoría</button></section>

    <section class="card col"><h3>Marcador</h3>
      <div class="form-grid"><div class="field"><label>Juegos por set</label><div class="seg"><button v-for="n in OPCIONES_JUEGOS" :key="n" :class="{ on: m.juegos === n }" @click="m.juegos = n">{{ n }}</button></div></div>
        <div class="field"><label>Al mejor de</label><div class="seg"><button v-for="n in OPCIONES_SETS" :key="n" :class="{ on: m.sets === n }" @click="m.sets = n">{{ n }}</button></div></div></div>
      <label v-if="m.sets > 1" class="check"><input v-model="m.superTiebreak" type="checkbox" /><span class="t">Súper tie-break en el set decisivo</span></label>
      <button class="btn" style="align-self: flex-start" :disabled="ocupado || bloqueada" @click="guardar(() => ligas.marcador(l.id, { ...m }))">Guardar marcador</button></section>

    <section class="card col"><h3>Puntuación</h3>
      <div class="form-grid"><div class="field"><label>Victoria</label><input v-model.number="p.victoria" class="input" type="number" min="0" /></div><div class="field"><label>Empate</label><input v-model.number="p.empate" class="input" type="number" min="0" /></div><div class="field"><label>Derrota</label><input v-model.number="p.derrota" class="input" type="number" min="0" /></div></div>
      <button class="btn" style="align-self: flex-start" :disabled="ocupado || bloqueada" @click="guardar(() => ligas.puntuacion(l.id, { ...p }))">Guardar puntuación</button></section>

    <section class="card col"><h3>Criterios de desempate</h3><p class="sub small">Se aplican por orden cuando dos equipos empatan a puntos.</p>
      <div class="card flat list"><div v-for="(id, i) in orden" :key="id" class="list-item"><span class="avatar round" style="width: 30px; height: 30px">{{ i + 1 }}</span><span class="grow">{{ usados.find((c) => c.id === id)?.nombre }}</span>
        <button class="btn icon" :disabled="i === 0" @click="mover(i, -1)"><ArrowUp :size="16" /></button><button class="btn icon" :disabled="i === orden.length - 1" @click="mover(i, 1)"><ArrowDown :size="16" /></button><button class="btn icon danger" :disabled="orden.length <= 1" @click="orden = orden.filter((x) => x !== id)"><Trash2 :size="16" /></button></div></div>
      <div class="row wrap"><button v-for="c in libres" :key="c.id" class="btn outline s" @click="orden = [...orden, c.id]"><Plus :size="14" /> {{ c.nombre }}</button></div>
      <button class="btn" style="align-self: flex-start" :disabled="ocupado || bloqueada" @click="guardar(() => ligas.desempate(l.id, orden))">Guardar desempate</button></section>

    <section class="card col"><h3>Categorías de la liga</h3><p class="sub small">Opcional: divide la liga en categorías (género, edad, nivel). Cada equipo elegirá una al inscribirse.</p>
      <div v-if="cats.data.value?.length" class="card flat list"><div v-for="c in cats.data.value" :key="c.categoriaId" class="list-item"><div class="grow"><div class="strong">{{ c.nombre }}</div><div class="small muted">{{ [c.genero, c.edadMin != null || c.edadMax != null ? `${c.edadMin ?? ''}–${c.edadMax ?? ''} años` : null, c.nivel].filter(Boolean).join(' · ') }}</div></div><button class="btn icon danger" @click="borrarCat(c.categoriaId)"><Trash2 :size="16" /></button></div></div>
      <div class="form-grid"><div class="field"><label>Nombre</label><input v-model="nc.nombre" class="input" placeholder="Sub-12 masculino" /></div>
        <div class="field"><label>Género</label><select v-model="nc.genero" class="select"><option value="">—</option><option value="MASCULINO">Masculino</option><option value="FEMENINO">Femenino</option><option value="MIXTO">Mixto</option></select></div>
        <div class="field"><label>Edad mín.</label><input v-model="nc.min" class="input" type="number" min="0" /></div><div class="field"><label>Edad máx.</label><input v-model="nc.max" class="input" type="number" min="0" /></div>
        <div class="field"><label>Nivel</label><input v-model="nc.nivel" class="input" placeholder="Iniciación" /></div></div>
      <button class="btn outline" style="align-self: flex-start" :disabled="ocupado || !nc.nombre.trim()" @click="crearCat"><Plus :size="16" /> Añadir categoría</button></section>

    <section class="card col"><h3>Co-organizadores</h3><p class="sub small">Personas que gestionan solo esta liga (no crean ligas ni invitan a otros).</p>
      <div v-if="orgs.data.value?.length" class="card flat list"><div v-for="o in orgs.data.value" :key="o.email" class="list-item"><div class="grow"><div class="strong">{{ o.nombre || o.email }}</div><div v-if="o.nombre" class="small muted">{{ o.email }}</div></div><span v-if="o.pendiente" class="chip naranja">Pendiente</span>
        <button class="btn icon danger" @click="ejecutar(async () => { o.pendiente || !o.usuarioId ? await ligas.quitarInvitacionOrganizador(l.id, o.email) : await ligas.quitarOrganizador(l.id, o.usuarioId); await orgs.recargar() })"><Trash2 :size="16" /></button></div></div>
      <div class="row"><input v-model="email" class="input grow" type="email" placeholder="correo@ejemplo.com" /><button class="btn" :disabled="ocupado" @click="asignar"><UserPlus :size="17" /> Añadir</button></div></section>
  </div>
</template>
