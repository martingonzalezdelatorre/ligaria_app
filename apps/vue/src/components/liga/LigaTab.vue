<script setup lang="ts">
import { computed, ref, watch } from 'vue'
import { Trophy } from 'lucide-vue-next'
import { familia, ligas } from '@/api'
import { useAsync } from '@/composables/useAsync'
import { nombreDeporte } from '@/lib/dominio'
import AsyncBlock from '../AsyncBlock.vue'
import EmptyState from '../EmptyState.vue'
import LigaVista from './LigaVista.vue'

const props = defineProps<{ soloEntrenador?: boolean }>()
const datos = useAsync(async () => {
  const [l, e, j] = await Promise.all([ligas.mis(), familia.misEquipos(), familia.misJugadoresEquipo().catch(() => [])])
  return { ligas: l, equipos: e.filter((x) => (x.rol === 'entrenador') === !!props.soloEntrenador), jugadores: j }
})
const seleccion = ref<string | null>(null)
const misLigas = computed(() => {
  const d = datos.data.value
  if (!d) return []
  const ids = new Set(d.equipos.map((e) => e.competicionId).filter(Boolean))
  return d.ligas.filter((l) => ids.has(l.id))
})
watch(misLigas, (l) => { if (!l.some((x) => x.id === seleccion.value)) seleccion.value = l[0]?.id ?? null }, { immediate: true })
const actual = computed(() => misLigas.value.find((l) => l.id === seleccion.value))
const equiposLiga = computed(() => (datos.data.value?.equipos ?? []).filter((e) => e.competicionId === seleccion.value))
const nombres = computed(() => {
  const f = datos.data.value?.jugadores ?? []
  if (new Set(f.map((x) => x.jugadorId)).size < 2) return {}
  const r: Record<string, string[]> = {}
  for (const x of f) (r[x.equipoId] ??= []).push(x.nombre)
  return r
})
</script>

<template>
  <AsyncBlock :cargando="datos.cargando.value" :error="datos.error.value" :tiene="!!datos.data.value" @reintentar="datos.recargar">
    <EmptyState v-if="!misLigas.length" texto="Aún no participas en ninguna liga" detalle="Cuando tu equipo se inscriba en una liga, aparecerá aquí.">
      <template #icono><Trophy :size="40" /></template>
    </EmptyState>
    <div v-else class="col gap-l">
      <div v-if="misLigas.length > 1" class="field" style="max-width: 420px">
        <label>Liga</label>
        <select v-model="seleccion" class="select"><option v-for="l in misLigas" :key="l.id" :value="l.id">{{ l.nombre }} · {{ nombreDeporte(l.deporte) }}</option></select>
      </div>
      <div v-else-if="actual" class="row"><h2>{{ actual.nombre }}</h2><span class="chip gris">{{ nombreDeporte(actual.deporte) }}</span></div>
      <LigaVista v-if="actual" :key="actual.id" :liga="actual" :equipos="equiposLiga" :nombres="nombres" />
    </div>
  </AsyncBlock>
</template>
