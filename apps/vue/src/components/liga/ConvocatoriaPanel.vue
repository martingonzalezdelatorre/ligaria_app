<script setup lang="ts">
import { computed, reactive, ref, watch } from 'vue'
import { Check, X, Clock } from 'lucide-vue-next'
import { encuentros, equipos } from '@/api'
import type { Convocatoria, Encuentro, JugadorEquipo } from '@/api/types'
import { useAsync } from '@/composables/useAsync'
import { useAcciones } from '@/composables/useAcciones'
import AsyncBlock from '../AsyncBlock.vue'

const props = defineProps<{ encuentro: Encuentro }>()
const { ejecutar, ocupado, ui } = useAcciones()
const datos = useAsync(() => encuentros.convocatorias(props.encuentro.encuentroId).catch(() => [] as Convocatoria[]))
const porEquipo = computed(() => {
  const m = new Map<string, Convocatoria[]>()
  for (const c of datos.data.value ?? []) m.set(c.equipoId, [...(m.get(c.equipoId) ?? []), c])
  return [...m.entries()]
})
const editando = reactive<{ equipoId: string | null; plantilla: JugadorEquipo[]; sel: Set<string> }>({ equipoId: null, plantilla: [], sel: new Set() })
async function editar(equipoId: string, filas: Convocatoria[]) {
  editando.equipoId = equipoId
  editando.plantilla = await equipos.jugadores(equipoId).catch(() => filas.map((f) => ({ jugadorId: f.jugadorId, nombre: f.nombreMostrado })))
  editando.sel = new Set(filas.filter((f) => f.convocado).map((f) => f.jugadorId))
}
function alternar(id: string) { editando.sel.has(id) ? editando.sel.delete(id) : editando.sel.add(id); editando.sel = new Set(editando.sel) }
async function convocar() {
  await ejecutar(async () => { await encuentros.convocar(props.encuentro.encuentroId, editando.equipoId!, [...editando.sel]); ui.ok('Convocatoria guardada'); editando.equipoId = null; await datos.recargar() })
}
async function responder(c: Convocatoria, asiste: boolean) {
  await ejecutar(async () => { await encuentros.responderConvocatoria(c.encuentroId, c.jugadorId, asiste); await datos.recargar() })
}
const estado = (c: Convocatoria) => (c.asiste === true ? 'asiste' : c.asiste === false ? 'no' : 'pendiente')
watch(() => props.encuentro.encuentroId, datos.recargar)
void ref
</script>

<template>
  <AsyncBlock :cargando="datos.cargando.value" :error="datos.error.value" :tiene="!!datos.data.value" @reintentar="datos.recargar">
    <p v-if="!porEquipo.length" class="sub">No hay convocatoria disponible para este partido.</p>
    <div class="grid c2">
      <div v-for="[eqId, filas] in porEquipo" :key="eqId" class="card flat">
        <div class="row" style="padding: 14px 16px"><strong class="grow">{{ filas[0].equipo }}</strong>
          <button v-if="filas.some((f) => f.gestiona) && editando.equipoId !== eqId" class="btn outline s" @click="editar(eqId, filas)">Editar convocatoria</button></div>
        <template v-if="editando.equipoId === eqId">
          <div class="list">
            <label v-for="j in editando.plantilla" :key="j.jugadorId" class="check list-item" style="padding: 10px 16px">
              <input type="checkbox" :checked="editando.sel.has(j.jugadorId)" @change="alternar(j.jugadorId)" /><span class="t">{{ j.nombre }} {{ j.apellidos }}</span></label>
          </div>
          <div class="row" style="padding: 12px 16px; justify-content: flex-end"><button class="btn ghost s" @click="editando.equipoId = null">Cancelar</button><button class="btn s" :disabled="ocupado" @click="convocar">Guardar</button></div>
        </template>
        <div v-else class="list">
          <div v-for="c in filas.filter((f) => f.convocado)" :key="c.jugadorId" class="list-item">
            <div class="grow"><div class="strong">{{ c.nombreMostrado }}</div></div>
            <template v-if="c.puedeResponder && c.asiste == null"><button class="btn s" @click="responder(c, true)"><Check :size="15" /></button><button class="btn danger s" @click="responder(c, false)"><X :size="15" /></button></template>
            <span v-else class="chip" :class="estado(c) === 'asiste' ? 'menta' : estado(c) === 'no' ? 'rojo' : 'gris'"><Clock v-if="estado(c) === 'pendiente'" :size="13" />{{ estado(c) === 'asiste' ? 'Asiste' : estado(c) === 'no' ? 'No asiste' : 'Pendiente' }}</span>
          </div>
          <div v-if="!filas.some((f) => f.convocado)" class="list-item muted">Sin jugadores convocados todavía</div>
        </div>
      </div>
    </div>
  </AsyncBlock>
</template>
