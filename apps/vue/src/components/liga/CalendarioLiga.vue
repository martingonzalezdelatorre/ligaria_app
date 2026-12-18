<script setup lang="ts">
import { computed } from 'vue'
import type { Descanso, Encuentro } from '@/api/types'
import { agruparEncuentros, compararPorFecha } from '@/lib/dominio'
import EncuentroItem from './EncuentroItem.vue'

const props = defineProps<{ encuentros: Encuentro[]; descansos?: Descanso[]; pasanDirecto?: Descanso[]; mios?: Set<string>; soloResultados?: boolean }>()
const grupos = computed(() => {
  const lista = props.soloResultados ? props.encuentros.filter((e) => e.estado === 'finalizado' || e.estado === 'no_presentado') : props.encuentros
  const g = agruparEncuentros(lista)
  return props.soloResultados ? g.reverse() : g
})
function descansan(g: { fase: string; jornada: number; categoria: string }) {
  if (props.soloResultados) return []
  return (g.fase === 'eliminatoria' ? (props.pasanDirecto ?? []) : (props.descansos ?? [])).filter((d) => d.jornada === g.jornada && (d.categoria ?? '') === g.categoria)
}
</script>

<template>
  <div class="col gap-l">
    <section v-for="g in grupos" :key="g.clave">
      <h3 class="row" style="margin: 0 4px 10px"><span class="grow">{{ g.titulo }}</span></h3>
      <div class="card flat list">
        <EncuentroItem v-for="e in [...g.encuentros].sort(compararPorFecha)" :key="e.encuentroId" :e="e" :mios="mios" />
        <div v-for="d in descansan(g)" :key="d.equipoId" class="list-item muted small">
          {{ d.equipo }} · {{ g.fase === 'eliminatoria' ? 'pasa directo a la siguiente ronda' : 'descansa esta jornada' }}
        </div>
      </div>
    </section>
  </div>
</template>
