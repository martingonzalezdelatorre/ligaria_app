<script setup lang="ts">
import { computed, reactive } from 'vue'
import { Trophy, Lock, Check, X } from 'lucide-vue-next'
import { ligas, org } from '@/api'
import type { LigaAbierta, Inscripcion } from '@/api/types'
import { useAsync } from '@/composables/useAsync'
import { useAcciones } from '@/composables/useAcciones'
import { nombreCategoriaEquipo, nombreDeporte } from '@/lib/dominio'
import AsyncBlock from '@/components/AsyncBlock.vue'
import AppModal from '@/components/AppModal.vue'
import EmptyState from '@/components/EmptyState.vue'

const props = defineProps<{ orgId: string }>()
const emit = defineEmits<{ cambio: [] }>()
const { ejecutar, ocupado, ui } = useAcciones()
const datos = useAsync(async () => {
  const [abiertas, ins, inv, eq] = await Promise.all([ligas.abiertas(), ligas.inscripcionesEscuela(props.orgId), ligas.misInvitaciones().catch(() => []), org.equipos(props.orgId)])
  return { abiertas, ins, inv, eq }
})
const estadoChip: Record<string, string> = { pendiente: 'naranja', aceptada: 'menta', rechazada: 'rojo', retirada: 'gris' }
const f = reactive({ liga: null as LigaAbierta | null, equipoId: '', categoriaId: '', categorias: [] as { categoriaId: string; nombre: string }[] })
async function abrir(l: LigaAbierta) {
  f.liga = l; f.equipoId = ''; f.categoriaId = ''
  f.categorias = await ligas.categorias(l.competicionId).catch(() => [])
}
const equiposValidos = computed(() => (datos.data.value?.eq ?? []).filter((e) => e.deporte === f.liga?.deporteId && (!f.liga.categoriaEquipo || e.categoria === f.liga.categoriaEquipo) && !datos.data.value!.ins.some((i) => i.competicionId === f.liga!.competicionId && i.equipoId === e.id && i.estado !== 'retirada' && i.estado !== 'rechazada')))
async function inscribir() {
  if (!f.equipoId) return ui.avisar('Elige un equipo.', 'error')
  if (f.categorias.length && !f.categoriaId) return ui.avisar('Elige la categoría de la liga.', 'error')
  await ejecutar(async () => { await ligas.inscribir(f.liga!.competicionId, f.equipoId, f.categoriaId || null); ui.ok('Solicitud enviada al organizador'); f.liga = null; await datos.recargar(); emit('cambio') })
}
async function responder(i: { competicionId: string; organizacionId: string }, aceptar: boolean) {
  await ejecutar(async () => { await ligas.responderInvitacion(i.competicionId, i.organizacionId, aceptar); ui.ok(aceptar ? 'Invitación aceptada' : 'Invitación rechazada'); await datos.recargar() })
}
const nombreLiga = (i: Inscripcion, l?: LigaAbierta[]) => l?.find((x) => x.competicionId === i.competicionId)?.nombre ?? 'Liga'
</script>
<template>
  <AsyncBlock :cargando="datos.cargando.value" :error="datos.error.value" :tiene="!!datos.data.value" @reintentar="datos.recargar">
    <div class="col gap-l">
      <section v-if="datos.data.value?.inv.length" class="avisos col"><strong>Invitaciones a ligas</strong>
        <div v-for="i in datos.data.value.inv" :key="i.competicionId" class="row wrap"><div class="grow"><div class="strong">{{ i.nombre }}</div><div class="small sub">{{ nombreDeporte(i.deporte) }} · organiza {{ i.organizadora }}</div></div>
          <button class="btn s" :disabled="ocupado" @click="responder(i, true)"><Check :size="15" /> Aceptar</button><button class="btn danger s" :disabled="ocupado" @click="responder(i, false)"><X :size="15" /> Rechazar</button></div></section>

      <section class="col"><h2>Ligas con inscripción abierta</h2>
        <EmptyState v-if="!datos.data.value?.abiertas.length" texto="No hay ligas abiertas ahora mismo"><template #icono><Trophy :size="40" /></template></EmptyState>
        <div class="grid c2"><div v-for="l in datos.data.value?.abiertas" :key="l.competicionId" class="card col">
          <div class="row"><span class="avatar"><Trophy :size="19" /></span><div class="grow"><div class="strong" style="font-size: 17px">{{ l.nombre }}</div><div class="small muted">Organiza {{ l.organizadora }}</div></div></div>
          <div class="row wrap"><span class="chip gris">{{ nombreDeporte(l.deporte) }}</span><span v-if="l.categoriaEquipo" class="chip">{{ nombreCategoriaEquipo(l.categoriaEquipo) }}</span><span v-if="l.visibilidad === 'PRIVADA'" class="chip naranja"><Lock :size="12" /> Por invitación</span></div>
          <button class="btn outline s" style="align-self: flex-start" @click="abrir(l)">Inscribir un equipo</button></div></div>
      </section>

      <section v-if="datos.data.value?.ins.length" class="col"><h2>Mis inscripciones</h2>
        <div class="card flat list"><div v-for="i in datos.data.value.ins" :key="i.inscripcionId" class="list-item"><div class="grow"><div class="strong">{{ i.equipo }}</div><div class="small muted">{{ nombreLiga(i, datos.data.value.abiertas) }}<template v-if="i.categoria"> · {{ i.categoria }}</template></div></div><span class="chip" :class="estadoChip[i.estado]">{{ i.estado }}</span></div></div></section>
    </div>
  </AsyncBlock>
  <AppModal v-if="f.liga" :titulo="`Inscribirse en ${f.liga.nombre}`" @cerrar="f.liga = null">
    <div class="field"><label>Equipo</label><select v-model="f.equipoId" class="select"><option value="" disabled>Elige un equipo…</option><option v-for="e in equiposValidos" :key="e.id" :value="e.id">{{ e.nombre }}</option></select>
      <span v-if="!equiposValidos.length" class="hint">No tienes equipos de {{ nombreDeporte(f.liga.deporteId) }}<template v-if="f.liga.categoriaEquipo"> de categoría {{ nombreCategoriaEquipo(f.liga.categoriaEquipo) }}</template> disponibles.</span></div>
    <div v-if="f.categorias.length" class="field"><label>Categoría de la liga</label><select v-model="f.categoriaId" class="select"><option value="" disabled>Elige…</option><option v-for="c in f.categorias" :key="c.categoriaId" :value="c.categoriaId">{{ c.nombre }}</option></select></div>
    <template #pie><button class="btn ghost" @click="f.liga = null">Cancelar</button><button class="btn" :disabled="ocupado" @click="inscribir">Enviar solicitud</button></template>
  </AppModal>
</template>
