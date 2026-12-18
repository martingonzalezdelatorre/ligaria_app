<script setup lang="ts">
import { computed, ref } from 'vue'
import { useRouter } from 'vue-router'
import { ArrowLeft, Megaphone, Flag, RotateCcw } from 'lucide-vue-next'
import { ligas } from '@/api'
import { useAsync } from '@/composables/useAsync'
import { useAcciones } from '@/composables/useAcciones'
import { ETQ_ESTADO_LIGA, ETQ_FORMATO, ETQ_TIPO_COMPETICION, fmtFecha, nombreDeporte } from '@/lib/dominio'
import AsyncBlock from '@/components/AsyncBlock.vue'
import PillTabs from '@/components/PillTabs.vue'
import ClasificacionTable from '@/components/liga/ClasificacionTable.vue'
import ResumenLiga from '@/components/liga/ResumenLiga.vue'
import EmptyState from '@/components/EmptyState.vue'
import LigaInscripciones from './LigaInscripciones.vue'
import LigaCalendarioAdmin from './LigaCalendarioAdmin.vue'
import LigaAjustes from './LigaAjustes.vue'

const props = defineProps<{ ligaId: string }>()
const router = useRouter()
const { ejecutar, ocupado, ui } = useAcciones()
const datos = useAsync(async () => {
  const l = (await ligas.mis()).find((x) => x.id === props.ligaId)
  if (!l) throw new Error('No se encontró la liga o no tienes acceso a ella.')
  const [enc, cla] = await Promise.all([ligas.encuentros(props.ligaId).catch(() => []), ligas.clasificacion(props.ligaId).catch(() => [])])
  return { l, enc, cla }
})
const l = computed(() => datos.data.value?.l)
const tab = ref('resumen')
const tabs = computed(() => [
  { id: 'resumen', titulo: 'Resumen' }, { id: 'inscripciones', titulo: 'Inscripciones' }, { id: 'calendario', titulo: 'Calendario' },
  { id: 'clasificacion', titulo: 'Clasificación' }, { id: 'ajustes', titulo: 'Ajustes' },
])
async function accion(fn: () => Promise<unknown>, msg: string) { await ejecutar(async () => { await fn(); ui.ok(msg); await datos.recargar() }) }
async function publicar() { if (await ui.confirmar('¿Abrir la inscripción?', { texto: 'La liga será visible para las escuelas que puedan inscribirse.', etiqueta: 'Publicar' })) await accion(() => ligas.publicar(props.ligaId), 'Liga publicada') }
async function finalizar() { if (await ui.confirmar('¿Finalizar la liga?', { texto: 'Se cerrará la competición. Podrás reabrirla si hace falta.', etiqueta: 'Finalizar' })) await accion(() => ligas.finalizar(props.ligaId), 'Liga finalizada') }
</script>

<template>
  <div class="pagina" style="padding-top: 22px">
    <button class="volver" @click="router.back()"><ArrowLeft :size="18" /> Volver</button>
    <AsyncBlock :cargando="datos.cargando.value" :error="datos.error.value" :tiene="!!datos.data.value" @reintentar="datos.recargar">
      <div v-if="l" class="col gap-l">
        <div class="row wrap">
          <div class="grow"><h1>{{ l.nombre }}</h1>
            <div class="row wrap mt-s" style="gap: 8px"><span class="chip">{{ ETQ_ESTADO_LIGA[l.estado] ?? l.estado }}</span><span class="chip gris">{{ nombreDeporte(l.deporte) }}</span><span class="chip gris">{{ ETQ_FORMATO[l.formato ?? 'LIGA']?.split(' (')[0] }}</span><span class="chip gris">{{ ETQ_TIPO_COMPETICION[l.tipo ?? ''] ?? l.tipo }}</span>
              <span v-if="l.fechaInicio" class="small muted">{{ fmtFecha(l.fechaInicio) }} → {{ fmtFecha(l.fechaFin) }}</span></div></div>
          <button v-if="l.estado === 'borrador'" class="btn" :disabled="ocupado" @click="publicar"><Megaphone :size="17" /> Abrir inscripción</button>
          <button v-if="l.estado === 'en_curso'" class="btn outline" :disabled="ocupado" @click="finalizar"><Flag :size="17" /> Finalizar liga</button>
          <button v-if="l.estado === 'finalizada'" class="btn outline" :disabled="ocupado" @click="accion(() => ligas.reabrir(ligaId), 'Liga reabierta')"><RotateCcw :size="17" /> Reabrir</button>
        </div>
        <PillTabs v-model="tab" :tabs="tabs" />
        <template v-if="tab === 'resumen'">
          <ResumenLiga :encuentros="datos.data.value!.enc" :clasificacion="datos.data.value!.cla" />
          <div class="grid c3">
            <div class="card"><div class="muted small">Puntuación</div><div class="strong" style="font-size: 20px">{{ l.puntosVictoria ?? 3 }} / {{ l.puntosEmpate ?? 1 }} / {{ l.puntosDerrota ?? 0 }}</div><div class="small muted">victoria / empate / derrota</div></div>
            <div class="card"><div class="muted small">Marcador</div><div class="strong" style="font-size: 20px">{{ l.juegosPorSet ? `Sets a ${l.juegosPorSet}` : 'Libre' }}</div><div class="small muted">{{ l.setsPorPartido ? `al mejor de ${l.setsPorPartido}` : '' }}{{ l.superTiebreak ? ' · súper tie-break' : '' }}</div></div>
            <div class="card"><div class="muted small">Encuentros</div><div class="strong" style="font-size: 20px">{{ datos.data.value!.enc.length }}</div><div class="small muted">{{ datos.data.value!.cla.length }} equipos clasificados</div></div>
          </div>
        </template>
        <LigaInscripciones v-else-if="tab === 'inscripciones'" :liga="l" @cambio="datos.recargar" />
        <LigaCalendarioAdmin v-else-if="tab === 'calendario'" :liga="l" :encuentros="datos.data.value!.enc" @cambio="datos.recargar" />
        <template v-else-if="tab === 'clasificacion'">
          <EmptyState v-if="!datos.data.value!.cla.length" texto="La clasificación aparecerá cuando haya resultados" />
          <ClasificacionTable v-else :filas="datos.data.value!.cla" />
        </template>
        <LigaAjustes v-else :liga="l" @cambio="datos.recargar" />
      </div>
    </AsyncBlock>
  </div>
</template>
