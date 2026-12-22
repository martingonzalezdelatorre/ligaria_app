<script setup lang="ts">
import { computed } from 'vue'
import { useRouter } from 'vue-router'
import { MapPin, ChevronRight } from 'lucide-vue-next'
import type { Encuentro } from '@/api/types'
import { ETQ_ESTADO_ENCUENTRO, confirmado, fechaEncuentro, fmtFecha, tieneMarcador } from '@/lib/dominio'

const props = defineProps<{ e: Encuentro; mios?: Set<string>; sinFecha?: boolean }>()
const router = useRouter()
const f = computed(() => fechaEncuentro(props.e))
const miLocal = computed(() => props.mios?.has(props.e.localEquipoId))
const miVis = computed(() => props.mios?.has(props.e.visitanteEquipoId))
const ganaLocal = computed(() => tieneMarcador(props.e) && props.e.partidosLocal! > props.e.partidosVisitante!)
const ganaVis = computed(() => tieneMarcador(props.e) && props.e.partidosVisitante! > props.e.partidosLocal!)
const color = computed(() => (confirmado(props.e) ? 'menta' : props.e.estado === 'aplazado' || props.e.estado === 'suspendido' ? 'naranja' : 'gris'))
function abrir() { router.push({ name: 'partido', params: { encuentroId: props.e.encuentroId }, query: { liga: props.e.competicionId } }) }
</script>

<template>
  <div class="list-item click" @click="abrir" style="flex-wrap: wrap">
    <div class="grow col gap-s" style="min-width: 220px">
      <div class="row" style="gap: 10px">
        <span class="grow ellipsis" :class="{ strong: ganaLocal || miLocal }" :style="{ color: miLocal ? 'var(--lima)' : ganaLocal ? 'var(--texto)' : 'var(--texto-2)' }">{{ e.local }}</span>
        <span class="marcador" :style="{ color: ganaLocal ? 'var(--lima)' : 'var(--texto)' }">{{ tieneMarcador(e) ? e.partidosLocal : '' }}</span>
      </div>
      <div class="row" style="gap: 10px">
        <span class="grow ellipsis" :class="{ strong: ganaVis || miVis }" :style="{ color: miVis ? 'var(--lima)' : ganaVis ? 'var(--texto)' : 'var(--texto-2)' }">{{ e.visitante }}</span>
        <span class="marcador" :style="{ color: ganaVis ? 'var(--lima)' : 'var(--texto)' }">{{ tieneMarcador(e) ? e.partidosVisitante : '' }}</span>
      </div>
    </div>
    <div class="col gap-s" style="align-items: flex-end; min-width: 120px">
      <span class="chip" :class="color">{{ e.incomparecencia ? 'No presentado' : ETQ_ESTADO_ENCUENTRO[e.estado] ?? e.estado }}</span>
      <span v-if="!sinFecha" class="small muted">{{ f ? fmtFecha(f, !!e.fecha) : 'Sin fecha' }}</span>
      <span v-if="e.sede || e.pista" class="small muted row" style="gap: 4px"><MapPin :size="13" />{{ [e.sede, e.pista].filter(Boolean).join(' · ') }}</span>
    </div>
    <ChevronRight :size="18" class="muted" />
  </div>
</template>
