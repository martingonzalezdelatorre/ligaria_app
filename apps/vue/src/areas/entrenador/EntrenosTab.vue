<script setup lang="ts">
import { computed, reactive } from 'vue'
import { Dumbbell, Pencil, Plus, Trash2, MapPin, Clock } from 'lucide-vue-next'
import { entrenos, familia } from '@/api'
import type { Entreno } from '@/api/types'
import { useAsync } from '@/composables/useAsync'
import { useAcciones } from '@/composables/useAcciones'
import { aInputFechaHora, fmtDia } from '@/lib/dominio'
import AsyncBlock from '@/components/AsyncBlock.vue'
import AppModal from '@/components/AppModal.vue'
import EmptyState from '@/components/EmptyState.vue'

const { ejecutar, ocupado, ui } = useAcciones()
const datos = useAsync(async () => {
  const eq = (await familia.misEquipos()).filter((e) => e.rol === 'entrenador')
  const unicos = [...new Map(eq.map((e) => [e.equipoId, e.equipo])).entries()].map(([id, nombre]) => ({ id, nombre }))
  return { equipos: unicos, lista: (await entrenos.mis()).filter((e) => unicos.some((u) => u.id === e.equipoId)).sort((a, b) => +new Date(a.fecha) - +new Date(b.fecha)) }
})
const ahora = Date.now() - 3600_000
const futuros = computed(() => (datos.data.value?.lista ?? []).filter((e) => +new Date(e.fecha) >= ahora))
const pasados = computed(() => (datos.data.value?.lista ?? []).filter((e) => +new Date(e.fecha) < ahora).reverse())
const f = reactive({ abierto: false, id: '', equipoId: '', fecha: '', duracion: '' as string | number, lugar: '', notas: '' })
function nuevo() { Object.assign(f, { abierto: true, id: '', equipoId: datos.data.value?.equipos[0]?.id ?? '', fecha: aInputFechaHora(new Date(Date.now() + 86400_000)), duracion: 60, lugar: '', notas: '' }) }
function editar(e: Entreno) { Object.assign(f, { abierto: true, id: e.entrenoId, equipoId: e.equipoId, fecha: aInputFechaHora(e.fecha), duracion: e.duracionMin ?? '', lugar: e.lugar ?? '', notas: e.notas ?? '' }) }
async function guardar() {
  if (!f.equipoId || !f.fecha) return ui.avisar('Elige el equipo y la fecha.', 'error')
  const b = { equipoId: f.equipoId, fechaHora: new Date(f.fecha), duracionMin: f.duracion === '' ? null : Number(f.duracion), lugar: f.lugar.trim() || null, notas: f.notas.trim() || null }
  await ejecutar(async () => { f.id ? await entrenos.editar(f.id, b) : await entrenos.crear(b); ui.ok('Entreno guardado'); f.abierto = false; await datos.recargar() })
}
async function borrar(e: Entreno) {
  if (!(await ui.confirmar('¿Eliminar este entreno?', { peligro: true, etiqueta: 'Eliminar' }))) return
  await ejecutar(async () => { await entrenos.eliminar(e.entrenoId); ui.ok('Entreno eliminado'); await datos.recargar() })
}
const hora = (d: string) => new Date(d).toLocaleTimeString('es-ES', { hour: '2-digit', minute: '2-digit' })
</script>
<template>
  <AsyncBlock :cargando="datos.cargando.value" :error="datos.error.value" :tiene="!!datos.data.value" @reintentar="datos.recargar">
    <div class="col gap-l">
      <div class="row"><h2 class="grow">Entrenos</h2><button class="btn s" :disabled="!datos.data.value?.equipos.length" @click="nuevo"><Plus :size="17" /> Nuevo entreno</button></div>
      <EmptyState v-if="!datos.data.value?.lista.length" texto="No hay entrenos programados"><template #icono><Dumbbell :size="40" /></template></EmptyState>
      <template v-for="(grupo, titulo) in { Próximos: futuros, Anteriores: pasados }" :key="titulo">
        <section v-if="grupo.length"><h3 style="margin-bottom: 10px" class="muted">{{ titulo }}</h3>
          <div class="card flat list">
            <div v-for="e in grupo" :key="e.entrenoId" class="list-item">
              <span class="avatar menta"><Dumbbell :size="19" /></span>
              <div class="grow"><div class="strong">{{ e.equipo }}</div>
                <div class="small sub" style="text-transform: capitalize">{{ fmtDia(e.fecha) }}</div>
                <div class="small muted row wrap" style="gap: 12px"><span class="row gap-s"><Clock :size="13" />{{ hora(e.fecha) }}<template v-if="e.duracionMin"> · {{ e.duracionMin }} min</template></span><span v-if="e.lugar" class="row gap-s"><MapPin :size="13" />{{ e.lugar }}</span></div>
                <div v-if="e.notas" class="small sub">{{ e.notas }}</div></div>
              <button class="btn icon" @click="editar(e)"><Pencil :size="17" /></button><button class="btn icon danger" @click="borrar(e)"><Trash2 :size="17" /></button>
            </div>
          </div></section>
      </template>
    </div>
  </AsyncBlock>
  <AppModal v-if="f.abierto" :titulo="f.id ? 'Editar entreno' : 'Nuevo entreno'" @cerrar="f.abierto = false">
    <div class="field"><label>Equipo</label><select v-model="f.equipoId" class="select"><option v-for="e in datos.data.value?.equipos" :key="e.id" :value="e.id">{{ e.nombre }}</option></select></div>
    <div class="form-grid"><div class="field"><label>Fecha y hora</label><input v-model="f.fecha" class="input" type="datetime-local" /></div><div class="field"><label>Duración (min)</label><input v-model="f.duracion" class="input" type="number" min="5" /></div></div>
    <div class="field"><label>Lugar</label><input v-model="f.lugar" class="input" /></div>
    <div class="field"><label>Notas</label><textarea v-model="f.notas" class="textarea" style="min-height: 80px" /></div>
    <template #pie><button class="btn ghost" @click="f.abierto = false">Cancelar</button><button class="btn" :disabled="ocupado" @click="guardar">Guardar</button></template>
  </AppModal>
</template>
