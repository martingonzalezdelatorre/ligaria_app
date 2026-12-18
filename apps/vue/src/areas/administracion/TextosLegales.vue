<script setup lang="ts">
import { reactive, ref } from 'vue'
import { Plus, Pencil, Trash2, History, Gavel } from 'lucide-vue-next'
import { textos } from '@/api'
import type { TextoLegal, TextoLegalVersion } from '@/api/types'
import { useAsync } from '@/composables/useAsync'
import { useAcciones } from '@/composables/useAcciones'
import { ETQ_PROCESO, fmtFecha } from '@/lib/dominio'
import AsyncBlock from '@/components/AsyncBlock.vue'
import AppModal from '@/components/AppModal.vue'
import EmptyState from '@/components/EmptyState.vue'

const props = defineProps<{ orgId: string }>()
const { ejecutar, ocupado, ui } = useAcciones()
const datos = useAsync(() => textos.listar(props.orgId))
const f = reactive({ abierto: false, id: '' as string, titulo: '', contenido: '', proceso: 'ALTA_JUGADOR', activo: true, obligatorio: true })
function nuevo() { Object.assign(f, { abierto: true, id: '', titulo: '', contenido: '', proceso: 'ALTA_JUGADOR', activo: true, obligatorio: true }) }
function editar(t: TextoLegal) { Object.assign(f, { abierto: true, id: t.id, titulo: t.titulo, contenido: t.contenido, proceso: t.proceso, activo: t.activo, obligatorio: t.obligatorio }) }
async function guardar() {
  if (!f.titulo.trim() || !f.contenido.trim()) return ui.avisar('Escribe el título y el contenido.', 'error')
  await ejecutar(async () => { await textos.guardar(props.orgId, f.id || null, { titulo: f.titulo.trim(), contenido: f.contenido, proceso: f.proceso, activo: f.activo, obligatorio: f.obligatorio }); ui.ok('Texto guardado'); f.abierto = false; await datos.recargar() })
}
async function alternar(t: TextoLegal) { await ejecutar(async () => { await textos.activo(t.id, !t.activo); await datos.recargar() }) }
async function borrar(t: TextoLegal) {
  if (!(await ui.confirmar(`¿Eliminar «${t.titulo}»?`, { peligro: true, etiqueta: 'Eliminar' }))) return
  await ejecutar(async () => { await textos.eliminar(t.id); await datos.recargar() })
}
const hist = ref<{ t: TextoLegal; v: TextoLegalVersion[] } | null>(null)
async function versiones(t: TextoLegal) { await ejecutar(async () => { hist.value = { t, v: await textos.versiones(t.id) } }) }
</script>
<template>
  <div class="col">
    <div class="row"><div class="grow"><h2>Textos legales</h2><p class="sub">Cada vez que modificas un texto se crea una versión nueva y las familias deberán volver a firmarlo.</p></div><button class="btn s" @click="nuevo"><Plus :size="17" /> Nuevo texto</button></div>
    <AsyncBlock :cargando="datos.cargando.value" :error="datos.error.value" :tiene="!!datos.data.value" @reintentar="datos.recargar">
      <EmptyState v-if="!datos.data.value?.length" texto="Aún no hay textos legales"><template #icono><Gavel :size="40" /></template></EmptyState>
      <div class="col"><div v-for="t in datos.data.value" :key="t.id" class="card col">
        <div class="row wrap"><strong class="grow" style="font-size: 17px">{{ t.titulo }}</strong><span class="chip gris">{{ ETQ_PROCESO[t.proceso] ?? t.proceso }}</span><span class="chip gris">v{{ t.version }}</span><span v-if="t.obligatorio" class="chip naranja">Obligatorio</span></div>
        <p class="sub" style="display: -webkit-box; -webkit-line-clamp: 2; -webkit-box-orient: vertical; overflow: hidden; white-space: pre-wrap">{{ t.contenido }}</p>
        <div class="row wrap"><label class="row"><span class="switch"><input type="checkbox" :checked="t.activo" @change="alternar(t)" /></span><span class="small">{{ t.activo ? 'Activo' : 'Inactivo' }}</span></label><span class="small muted">{{ t.aceptaciones ?? 0 }} aceptaciones</span><span class="spacer" />
          <button class="btn icon" title="Historial" @click="versiones(t)"><History :size="17" /></button><button class="btn icon" @click="editar(t)"><Pencil :size="17" /></button><button class="btn icon danger" @click="borrar(t)"><Trash2 :size="17" /></button></div>
      </div></div>
    </AsyncBlock>
  </div>
  <AppModal v-if="f.abierto" :titulo="f.id ? 'Editar texto legal' : 'Nuevo texto legal'" ancho @cerrar="f.abierto = false">
    <div class="field"><label>Título</label><input v-model="f.titulo" class="input" autofocus /></div>
    <div class="field"><label>¿Cuándo se firma?</label><select v-model="f.proceso" class="select"><option v-for="(n, k) in ETQ_PROCESO" :key="k" :value="k">{{ n }}</option></select></div>
    <div class="field"><label>Contenido</label><textarea v-model="f.contenido" class="textarea" style="min-height: 220px" /></div>
    <label class="check"><input v-model="f.obligatorio" type="checkbox" /><span><span class="t">Obligatorio</span><br /><span class="hint">Sin firmarlo no se puede completar el proceso.</span></span></label>
    <label class="check"><input v-model="f.activo" type="checkbox" /><span class="t">Activo</span></label>
    <template #pie><button class="btn ghost" @click="f.abierto = false">Cancelar</button><button class="btn" :disabled="ocupado" @click="guardar">Guardar</button></template>
  </AppModal>
  <AppModal v-if="hist" :titulo="`Historial · ${hist.t.titulo}`" ancho @cerrar="hist = null">
    <div v-for="v in hist.v" :key="v.version" class="card col"><div class="row"><strong class="grow">Versión {{ v.version }}</strong><span class="small muted">{{ fmtFecha(v.creadoEn, true) }}</span></div><div class="sub" style="white-space: pre-wrap; max-height: 200px; overflow: auto">{{ v.contenido }}</div></div>
    <template #pie><button class="btn ghost" @click="hist = null">Cerrar</button></template>
  </AppModal>
</template>
