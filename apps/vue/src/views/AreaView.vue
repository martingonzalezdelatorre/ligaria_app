<script setup lang="ts">
import { computed, defineAsyncComponent } from 'vue'
import { useAuth } from '@/stores/auth'
import PageHeader from '@/components/PageHeader.vue'
import EmptyState from '@/components/EmptyState.vue'

const props = defineProps<{ areaId: string }>()
const auth = useAuth()
const area = computed(() => auth.areas.find((a) => a.id === props.areaId))
const mapa = {
  familia: defineAsyncComponent(() => import('@/areas/familia/FamiliaArea.vue')),
  entrenador: defineAsyncComponent(() => import('@/areas/entrenador/EntrenadorArea.vue')),
  escuela: defineAsyncComponent(() => import('@/areas/escuela/EscuelaArea.vue')),
  organizador: defineAsyncComponent(() => import('@/areas/organizador/OrganizadorArea.vue')),
  coorg: defineAsyncComponent(() => import('@/areas/organizador/OrganizadorArea.vue')),
  admin: defineAsyncComponent(() => import('@/areas/administracion/AdministracionArea.vue')),
  plataforma: defineAsyncComponent(() => import('@/areas/plataforma/PlataformaArea.vue')),
}
</script>

<template>
  <div class="pagina">
    <template v-if="area">
      <PageHeader :titulo="area.subtitulo ? `${area.titulo} · ${area.subtitulo}` : area.titulo" style="margin-top: 26px" />
      <component :is="mapa[area.tipo]" :key="area.id" :area="area" />
    </template>
    <EmptyState v-else texto="Esta área no existe" style="margin-top: 40px" />
  </div>
</template>
