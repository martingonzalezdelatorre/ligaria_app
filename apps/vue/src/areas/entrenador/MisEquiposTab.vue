<script setup lang="ts">
import { computed } from 'vue'
import { Users } from 'lucide-vue-next'
import { equipos, familia } from '@/api'
import { useAsync } from '@/composables/useAsync'
import AsyncBlock from '@/components/AsyncBlock.vue'
import EmptyState from '@/components/EmptyState.vue'

const datos = useAsync(async () => {
  const filas = (await familia.misEquipos()).filter((f) => f.rol === 'entrenador')
  const mapa = new Map<string, { id: string; equipo: string; escuela: string; ligas: { id: string; nombre: string }[] }>()
  for (const f of filas) {
    const p = mapa.get(f.equipoId) ?? { id: f.equipoId, equipo: f.equipo, escuela: f.organizacion, ligas: [] }
    if (f.competicionId && !p.ligas.some((l) => l.id === f.competicionId)) p.ligas.push({ id: f.competicionId, nombre: f.competicion ?? '' })
    mapa.set(f.equipoId, p)
  }
  const lista = [...mapa.values()]
  const jug = await Promise.all(lista.map((e) => equipos.jugadores(e.id).catch(() => [])))
  return lista.map((e, i) => ({ ...e, jugadores: jug[i] }))
})
const lista = computed(() => datos.data.value ?? [])
</script>
<template>
  <AsyncBlock :cargando="datos.cargando.value" :error="datos.error.value" :tiene="!!datos.data.value" @reintentar="datos.recargar">
    <EmptyState v-if="!lista.length" texto="Todavía no entrenas ningún equipo"><template #icono><Users :size="40" /></template></EmptyState>
    <div class="grid c2">
      <div v-for="e in lista" :key="e.id" class="card col">
        <div class="row"><span class="avatar">{{ e.equipo.slice(0, 2).toUpperCase() }}</span><div class="grow"><div class="strong" style="font-size: 18px">{{ e.equipo }}</div><div class="small muted">{{ e.escuela }}</div></div><span class="chip gris">{{ e.jugadores.length }} jugadores</span></div>
        <div v-if="e.ligas.length" class="row wrap"><span v-for="l in e.ligas" :key="l.id" class="chip menta">{{ l.nombre }}</span></div>
        <div class="row wrap" style="gap: 6px"><span v-for="j in e.jugadores" :key="j.jugadorId" class="chip gris" style="font-weight: 600">{{ j.nombre }} {{ j.apellidos }}</span>
          <span v-if="!e.jugadores.length" class="muted small">Sin jugadores en la plantilla</span></div>
      </div>
    </div>
  </AsyncBlock>
</template>
