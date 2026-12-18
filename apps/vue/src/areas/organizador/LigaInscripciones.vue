<script setup lang="ts">
import { computed, ref } from 'vue'
import { Check, X, Send, Undo2, Inbox } from 'lucide-vue-next'
import { ligas } from '@/api'
import type { Liga } from '@/api/types'
import { useAsync } from '@/composables/useAsync'
import { useAcciones } from '@/composables/useAcciones'
import AsyncBlock from '@/components/AsyncBlock.vue'
import EmptyState from '@/components/EmptyState.vue'
import AppModal from '@/components/AppModal.vue'

const props = defineProps<{ liga: Liga }>()
const emit = defineEmits<{ cambio: [] }>()
const { ejecutar, ocupado, ui } = useAcciones()
const externas = computed(() => props.liga.tipo === 'MUNICIPAL' || props.liga.tipo === 'ENTRE_ESCUELAS')
const datos = useAsync(async () => {
  const [ins, inv] = await Promise.all([ligas.inscripciones(props.liga.id), externas.value ? ligas.invitaciones(props.liga.id).catch(() => []) : Promise.resolve([])])
  return { ins, inv }
})
const color: Record<string, string> = { pendiente: 'naranja', aceptada: 'menta', rechazada: 'rojo', retirada: 'gris' }
async function resolver(id: string, aceptar: boolean) {
  await ejecutar(async () => { await ligas.resolverInscripcion(id, aceptar); ui.ok(aceptar ? 'Inscripción aceptada' : 'Inscripción rechazada'); await datos.recargar(); emit('cambio') })
}
const invitar = ref(false)
const escuelas = useAsync(() => ligas.escuelasInvitables(), { inmediato: false })
const elegida = ref('')
async function abrirInvitar() { invitar.value = true; elegida.value = ''; await escuelas.recargar() }
const libres = computed(() => (escuelas.data.value ?? []).filter((e) => !datos.data.value?.inv.some((i) => i.organizacionId === e.organizacionId)))
async function enviar() {
  if (!elegida.value) return
  await ejecutar(async () => { await ligas.invitarEscuela(props.liga.id, elegida.value); ui.ok('Invitación enviada'); invitar.value = false; await datos.recargar() })
}
async function retirar(id: string) { await ejecutar(async () => { await ligas.retirarInvitacion(props.liga.id, id); await datos.recargar() }) }
</script>
<template>
  <AsyncBlock :cargando="datos.cargando.value" :error="datos.error.value" :tiene="!!datos.data.value" @reintentar="datos.recargar">
    <div class="col gap-l">
      <section class="col"><h2>Solicitudes de equipos</h2>
        <EmptyState v-if="!datos.data.value?.ins.length" :texto="liga.estado === 'borrador' ? 'Publica la liga para recibir inscripciones' : 'Aún no hay solicitudes'"><template #icono><Inbox :size="40" /></template></EmptyState>
        <div v-else class="card flat list"><div v-for="i in datos.data.value.ins" :key="i.inscripcionId" class="list-item" style="flex-wrap: wrap">
          <div class="grow"><div class="strong">{{ i.equipo }}</div><div class="small muted">{{ i.escuela }}<template v-if="i.categoria"> · {{ i.categoria }}</template></div></div>
          <span class="chip" :class="color[i.estado]">{{ i.estado }}</span>
          <template v-if="i.estado === 'pendiente'"><button class="btn s" :disabled="ocupado" @click="resolver(i.inscripcionId, true)"><Check :size="15" /></button><button class="btn danger s" :disabled="ocupado" @click="resolver(i.inscripcionId, false)"><X :size="15" /></button></template>
        </div></div></section>
      <section v-if="externas" class="col"><div class="row"><h2 class="grow">Escuelas invitadas</h2><button class="btn outline s" @click="abrirInvitar"><Send :size="15" /> Invitar escuela</button></div>
        <p v-if="!datos.data.value?.inv.length" class="sub">No has invitado a ninguna escuela.</p>
        <div v-else class="card flat list"><div v-for="i in datos.data.value.inv" :key="i.organizacionId" class="list-item"><div class="grow"><div class="strong">{{ i.escuela }}</div><div class="small muted">{{ i.ciudad }}</div></div><span class="chip" :class="i.estado === 'aceptada' ? 'menta' : i.estado === 'rechazada' ? 'rojo' : 'naranja'">{{ i.estado }}</span><button v-if="i.estado === 'pendiente'" class="btn icon" title="Retirar invitación" @click="retirar(i.organizacionId)"><Undo2 :size="17" /></button></div></div></section>
    </div>
  </AsyncBlock>
  <AppModal v-if="invitar" titulo="Invitar escuela" @cerrar="invitar = false">
    <div class="field"><label>Escuela</label><select v-model="elegida" class="select"><option value="" disabled>Elige…</option><option v-for="e in libres" :key="e.organizacionId" :value="e.organizacionId">{{ e.nombre }}{{ e.ciudad ? ` · ${e.ciudad}` : '' }}</option></select></div>
    <template #pie><button class="btn ghost" @click="invitar = false">Cancelar</button><button class="btn" :disabled="!elegida || ocupado" @click="enviar">Invitar</button></template>
  </AppModal>
</template>
