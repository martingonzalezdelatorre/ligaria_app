<script setup lang="ts">
import { computed } from 'vue'
import { CalendarClock } from 'lucide-vue-next'
import { familia, ligas } from '@/api'
import type { Encuentro } from '@/api/types'
import { useAsync } from '@/composables/useAsync'
import { compararPorFecha, confirmado, siguienteEncuentro } from '@/lib/dominio'
import AsyncBlock from '@/components/AsyncBlock.vue'
import EmptyState from '@/components/EmptyState.vue'
import EncuentroItem from '@/components/liga/EncuentroItem.vue'

const datos = useAsync(async () => {
  const eq = (await familia.misEquipos()).filter((e) => e.rol === 'entrenador')
  const mios = new Set(eq.map((e) => e.equipoId))
  const ids = [...new Set(eq.map((e) => e.competicionId).filter(Boolean) as string[])]
  const encs = (await Promise.all(ids.map((id) => ligas.encuentros(id).catch(() => [] as Encuentro[])))).flat()
    .filter((e) => mios.has(e.localEquipoId) || mios.has(e.visitanteEquipoId)).sort(compararPorFecha)
  return { mios, encs }
})
const proximo = computed(() => siguienteEncuentro(datos.data.value?.encs ?? []))
const pendientes = computed(() => (datos.data.value?.encs ?? []).filter((e) => !confirmado(e) && e.encuentroId !== proximo.value?.encuentroId))
const jugados = computed(() => (datos.data.value?.encs ?? []).filter(confirmado).reverse().slice(0, 5))
</script>
<template>
  <AsyncBlock :cargando="datos.cargando.value" :error="datos.error.value" :tiene="!!datos.data.value" @reintentar="datos.recargar">
    <EmptyState v-if="!datos.data.value?.encs.length" texto="No hay partidos programados para tus equipos"><template #icono><CalendarClock :size="40" /></template></EmptyState>
    <div v-else class="col gap-l">
      <section v-if="proximo"><h2 style="margin-bottom: 10px">Próximo partido</h2><div class="card flat" style="border-color: rgba(37, 99, 235, .4)"><EncuentroItem :e="proximo" :mios="datos.data.value!.mios" /></div></section>
      <section v-if="pendientes.length"><h2 style="margin-bottom: 10px">Pendientes</h2><div class="card flat list"><EncuentroItem v-for="e in pendientes" :key="e.encuentroId" :e="e" :mios="datos.data.value!.mios" /></div></section>
      <section v-if="jugados.length"><h2 style="margin-bottom: 10px">Últimos resultados</h2><div class="card flat list"><EncuentroItem v-for="e in jugados" :key="e.encuentroId" :e="e" :mios="datos.data.value!.mios" /></div></section>
    </div>
  </AsyncBlock>
</template>
