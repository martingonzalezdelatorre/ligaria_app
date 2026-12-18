<script setup lang="ts">
import { computed, reactive, ref } from 'vue'
import { Plus, Pencil, Trash2, UserPlus, X, Users } from 'lucide-vue-next'
import { equipos as api, org } from '@/api'
import type { EquipoLite, UsuarioOrg } from '@/api/types'
import { useAsync } from '@/composables/useAsync'
import { useAcciones } from '@/composables/useAcciones'
import { CATEGORIAS_EQUIPO, DEPORTES, categoriaAdmiteJugador, nombreCategoriaEquipo, nombreDeporte, rotuloAnios } from '@/lib/dominio'
import AsyncBlock from '@/components/AsyncBlock.vue'
import AppModal from '@/components/AppModal.vue'
import EmptyState from '@/components/EmptyState.vue'

const props = defineProps<{ orgId: string }>()
const emit = defineEmits<{ cambio: [] }>()
const { ejecutar, ocupado, ui } = useAcciones()
const datos = useAsync(() => org.equipos(props.orgId))

const f = reactive({ abierto: false, id: '', nombre: '', deporte: 'TENIS', categoria: '' })
function nuevo() { Object.assign(f, { abierto: true, id: '', nombre: '', deporte: 'TENIS', categoria: '' }) }
function editar(e: EquipoLite) { Object.assign(f, { abierto: true, id: e.id, nombre: e.nombre, deporte: e.deporte, categoria: e.categoria ?? '' }) }
async function guardar() {
  if (!f.nombre.trim()) return ui.avisar('Indica el nombre del equipo.', 'error')
  await ejecutar(async () => { f.id ? await api.actualizar(f.id, f.nombre.trim(), f.categoria || null) : await org.crearEquipo(props.orgId, f.nombre.trim(), f.deporte, f.categoria || null); ui.ok('Equipo guardado'); f.abierto = false; await datos.recargar(); emit('cambio') })
}
async function borrar(e: EquipoLite) {
  if (!(await ui.confirmar(`¿Eliminar ${e.nombre}?`, { texto: 'Se quitará también de las ligas en las que esté inscrito.', peligro: true, etiqueta: 'Eliminar' }))) return
  await ejecutar(async () => { await api.eliminar(e.id); ui.ok('Equipo eliminado'); await datos.recargar() })
}

// ── Plantilla ──
const det = reactive({ equipo: null as EquipoLite | null, jugadores: [] as { jugadorId: string; nombre: string; apellidos?: string | null }[], entrenadores: [] as UsuarioOrg[], todos: [] as { id: string; nombre: string; apellidos?: string | null; fechaNacimiento?: string | null }[], usuarios: [] as UsuarioOrg[], jug: '', ent: '' })
async function abrir(e: EquipoLite) {
  det.equipo = e
  await recargarDet()
}
async function recargarDet() {
  const e = det.equipo!
  const [j, en, t, u] = await Promise.all([api.jugadores(e.id), api.entrenadores(e.id).catch(() => []), org.jugadores(props.orgId), org.usuarios(props.orgId).catch(() => [])])
  det.jugadores = j; det.entrenadores = en; det.todos = t; det.usuarios = u.filter((x) => x.rol === 'ENTRENADOR'); det.jug = ''; det.ent = ''
}
const disponibles = computed(() => det.todos.filter((j) => !det.jugadores.some((x) => x.jugadorId === j.id)))
const entrenadoresLibres = computed(() => det.usuarios.filter((u) => !det.entrenadores.some((x) => x.usuarioId === u.usuarioId)))
async function add() {
  const j = det.todos.find((x) => x.id === det.jug); if (!j) return
  if (!categoriaAdmiteJugador(det.equipo!.categoria, j.fechaNacimiento)) return ui.avisar(`${j.nombre} no cumple la edad de la categoría ${nombreCategoriaEquipo(det.equipo!.categoria)}.`, 'error')
  await ejecutar(async () => { await api.anadirJugador(det.equipo!.id, j.id); await recargarDet() })
}
async function quitar(id: string) { await ejecutar(async () => { await api.quitarJugador(det.equipo!.id, id); await recargarDet() }) }
async function addEnt() { if (det.ent) await ejecutar(async () => { await api.asignarEntrenador(det.equipo!.id, det.ent); await recargarDet() }) }
async function quitarEnt(id: string) { await ejecutar(async () => { await api.quitarEntrenador(det.equipo!.id, id); await recargarDet() }) }
const sel = ref(0); void sel
</script>

<template>
  <div class="col">
    <div class="row"><h2 class="grow">Equipos</h2><button class="btn s" @click="nuevo"><Plus :size="17" /> Nuevo equipo</button></div>
    <AsyncBlock :cargando="datos.cargando.value" :error="datos.error.value" :tiene="!!datos.data.value" @reintentar="datos.recargar">
      <EmptyState v-if="!datos.data.value?.length" texto="Aún no hay equipos" detalle="Crea un equipo, añade jugadores y asígnale un entrenador."><template #icono><Users :size="40" /></template></EmptyState>
      <div class="grid c2">
        <div v-for="e in datos.data.value" :key="e.id" class="card hover col" @click="abrir(e)">
          <div class="row"><span class="avatar">{{ e.nombre.slice(0, 2).toUpperCase() }}</span>
            <div class="grow"><div class="strong" style="font-size: 17px">{{ e.nombre }}</div><div class="row wrap" style="gap: 6px; margin-top: 4px"><span class="chip gris">{{ nombreDeporte(e.deporte) }}</span><span v-if="e.categoria" class="chip">{{ nombreCategoriaEquipo(e.categoria) }}</span></div></div>
            <button class="btn icon" @click.stop="editar(e)"><Pencil :size="17" /></button><button class="btn icon danger" @click.stop="borrar(e)"><Trash2 :size="17" /></button></div>
        </div>
      </div>
    </AsyncBlock>
  </div>

  <AppModal v-if="f.abierto" :titulo="f.id ? 'Editar equipo' : 'Nuevo equipo'" @cerrar="f.abierto = false">
    <div class="field"><label>Nombre</label><input v-model="f.nombre" class="input" autofocus /></div>
    <div v-if="!f.id" class="field"><label>Deporte</label><div class="seg"><button v-for="d in DEPORTES" :key="d.id" :class="{ on: f.deporte === d.id }" @click="f.deporte = d.id">{{ d.nombre }}</button></div></div>
    <div class="field"><label>Categoría de edad</label>
      <select v-model="f.categoria" class="select"><option value="">Sin categoría (cualquier edad)</option><option v-for="c in CATEGORIAS_EQUIPO" :key="c.codigo" :value="c.codigo">{{ c.nombre }} · {{ rotuloAnios(c.codigo) }}</option></select></div>
    <template #pie><button class="btn ghost" @click="f.abierto = false">Cancelar</button><button class="btn" :disabled="ocupado" @click="guardar">Guardar</button></template>
  </AppModal>

  <AppModal v-if="det.equipo" :titulo="det.equipo.nombre" ancho @cerrar="det.equipo = null">
    <section class="col"><h3>Jugadores ({{ det.jugadores.length }})</h3>
      <div class="row"><select v-model="det.jug" class="select grow"><option value="">Añadir jugador…</option><option v-for="j in disponibles" :key="j.id" :value="j.id">{{ j.nombre }} {{ j.apellidos }}</option></select><button class="btn" :disabled="!det.jug || ocupado" @click="add"><UserPlus :size="17" /></button></div>
      <div class="row wrap" style="gap: 8px"><span v-for="j in det.jugadores" :key="j.jugadorId" class="chip gris" style="font-size: 13px; padding: 6px 8px 6px 12px">{{ j.nombre }} {{ j.apellidos }}<button class="btn icon" style="width: 22px; min-height: 22px" @click="quitar(j.jugadorId)"><X :size="14" /></button></span><span v-if="!det.jugadores.length" class="muted small">Sin jugadores.</span></div></section>
    <section class="col"><h3>Entrenadores</h3>
      <div class="row"><select v-model="det.ent" class="select grow"><option value="">Asignar entrenador…</option><option v-for="u in entrenadoresLibres" :key="u.usuarioId" :value="u.usuarioId">{{ u.nombre || u.email }}</option></select><button class="btn" :disabled="!det.ent || ocupado" @click="addEnt"><UserPlus :size="17" /></button></div>
      <div class="row wrap" style="gap: 8px"><span v-for="u in det.entrenadores" :key="u.usuarioId" class="chip menta" style="font-size: 13px; padding: 6px 8px 6px 12px">{{ u.nombre || u.email }}<button class="btn icon" style="width: 22px; min-height: 22px" @click="quitarEnt(u.usuarioId)"><X :size="14" /></button></span><span v-if="!det.entrenadores.length" class="muted small">Sin entrenador asignado. Invita antes a un entrenador desde «Usuarios».</span></div></section>
    <template #pie><button class="btn ghost" @click="det.equipo = null">Cerrar</button></template>
  </AppModal>
</template>
