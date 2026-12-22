<script setup lang="ts">
import { computed, ref } from 'vue'
import { useAsync } from '@/composables/useAsync'
import { ligas } from '@/api'
import type { Liga, MiEquipo } from '@/api/types'
import { ETQ_ESTADO_LIGA, ETQ_SITUACION, situacionEliminatoria, siguienteEncuentro, fmtFecha } from '@/lib/dominio'
import AsyncBlock from '../AsyncBlock.vue'
import PillTabs from '../PillTabs.vue'
import EmptyState from '../EmptyState.vue'
import CalendarioLiga from './CalendarioLiga.vue'
import ClasificacionTable from './ClasificacionTable.vue'
import ResumenLiga from './ResumenLiga.vue'
import EncuentroItem from './EncuentroItem.vue'
import { Users, CalendarDays, ListChecks, BarChart3 } from 'lucide-vue-next'

const props = defineProps<{ liga: Liga; equipos: MiEquipo[]; nombres?: Record<string, string[]> }>()
const tab = ref<'equipo' | 'calendario' | 'resultados' | 'clasificacion'>('equipo')
const id = computed(() => props.liga.id)
const mios = computed(() => new Set(props.equipos.map((e) => e.equipoId)))
const esElim = computed(() => props.liga.formato === 'ELIMINATORIA')

const enc = useAsync(() => ligas.encuentros(id.value), { fuente: id })
const des = useAsync(() => ligas.descansos(id.value).catch(() => []), { fuente: id })
const pas = useAsync(() => ligas.pasanDirecto(id.value).catch(() => []), { fuente: id })
const cla = useAsync(() => ligas.clasificacion(id.value), { fuente: id })
const miosEnc = computed(() => (enc.data.value ?? []).filter((e) => mios.value.has(e.localEquipoId) || mios.value.has(e.visitanteEquipoId)))
const proximo = computed(() => siguienteEncuentro(miosEnc.value))
const tabs = computed(() => [
  { id: 'equipo' as const, titulo: 'Mi equipo' },
  { id: 'calendario' as const, titulo: esElim.value ? 'Cuadro' : 'Calendario' },
  { id: 'resultados' as const, titulo: 'Resultados' },
  { id: 'clasificacion' as const, titulo: 'Clasificación' },
])
const situacion = (equipoId: string) => situacionEliminatoria(enc.data.value ?? [], new Set([equipoId]), (pas.data.value ?? []).some((d) => d.equipoId === equipoId))
</script>

<template>
  <div class="col gap-l">
    <div class="row wrap">
      <PillTabs class="interna" v-model="tab" :tabs="tabs">
        <template #icono="{ tab: t }">
          <Users v-if="t.id === 'equipo'" :size="17" /><CalendarDays v-else-if="t.id === 'calendario'" :size="17" />
          <ListChecks v-else-if="t.id === 'resultados'" :size="17" /><BarChart3 v-else :size="17" />
        </template>
      </PillTabs>
      <span class="chip gris">{{ ETQ_ESTADO_LIGA[liga.estado] ?? liga.estado }}</span>
    </div>

    <!-- Mi equipo -->
    <template v-if="tab === 'equipo'">
      <EmptyState v-if="!equipos.length" texto="Aún no tienes equipo en esta liga">
        <template #icono><Users :size="40" /></template>
      </EmptyState>
      <template v-else>
        <div class="grid c2">
          <div v-for="e in equipos" :key="e.equipoId" class="card col">
            <div class="row"><span class="avatar">{{ e.equipo.slice(0, 2).toUpperCase() }}</span>
              <div class="grow"><div class="strong" style="font-size: 17px">{{ e.equipo }}</div><div class="small muted">{{ e.organizacion }}</div></div>
            </div>
            <div v-if="nombres?.[e.equipoId]?.length" class="small sub">Juega: {{ nombres[e.equipoId].join(', ') }}</div>
            <div v-if="esElim || liga.formato === 'MIXTO'" class="row wrap">
              <span class="chip menta">{{ situacion(e.equipoId).ronda }}</span>
              <span class="chip">{{ ETQ_SITUACION[situacion(e.equipoId).estado] ?? '—' }}</span>
            </div>
          </div>
        </div>
        <div class="card flat" v-if="proximo">
          <div class="row" style="padding: 14px 16px 0"><strong class="grow">Próximo partido</strong><span class="small muted">{{ fmtFecha(proximo.fecha ?? proximo.jornadaFecha, !!proximo.fecha) }}</span></div>
          <EncuentroItem :e="proximo" :mios="mios" sin-fecha />
        </div>
        <ResumenLiga v-if="enc.data.value && cla.data.value" :encuentros="enc.data.value" :clasificacion="cla.data.value" />
      </template>
    </template>

    <!-- Calendario -->
    <AsyncBlock v-else-if="tab === 'calendario'" :cargando="enc.cargando.value" :error="enc.error.value" :tiene="!!enc.data.value" @reintentar="enc.recargar">
      <EmptyState v-if="!enc.data.value?.length" texto="Aún no hay calendario" detalle="El organizador lo generará cuando se cierren las inscripciones."><template #icono><CalendarDays :size="40" /></template></EmptyState>
      <CalendarioLiga v-else :encuentros="enc.data.value" :descansos="des.data.value" :pasan-directo="pas.data.value" :mios="mios" />
    </AsyncBlock>

    <!-- Resultados -->
    <AsyncBlock v-else-if="tab === 'resultados'" :cargando="enc.cargando.value" :error="enc.error.value" :tiene="!!enc.data.value" @reintentar="enc.recargar">
      <EmptyState v-if="!enc.data.value?.some((e) => e.estado === 'finalizado' || e.estado === 'no_presentado')" texto="Todavía no hay resultados confirmados"><template #icono><ListChecks :size="40" /></template></EmptyState>
      <CalendarioLiga v-else :encuentros="enc.data.value!" :mios="mios" solo-resultados />
    </AsyncBlock>

    <!-- Clasificación -->
    <AsyncBlock v-else :cargando="cla.cargando.value" :error="cla.error.value" :tiene="!!cla.data.value" @reintentar="cla.recargar">
      <EmptyState v-if="!cla.data.value?.length" texto="La clasificación aparecerá cuando haya resultados"><template #icono><BarChart3 :size="40" /></template></EmptyState>
      <ClasificacionTable v-else :filas="cla.data.value" :mios="mios" />
    </AsyncBlock>
  </div>
</template>
