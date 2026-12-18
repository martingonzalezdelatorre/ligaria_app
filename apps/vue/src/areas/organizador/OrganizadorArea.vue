<script setup lang="ts">
import { computed, ref } from 'vue'
import PillTabs from '@/components/PillTabs.vue'
import LigasTab from './LigasTab.vue'
import EquipoTab from './EquipoTab.vue'
import type { Area } from '@/stores/auth'
const props = defineProps<{ area: Area }>()
const tab = ref('ligas')
const orgId = computed(() => props.area.orgId!)
const coorg = computed(() => props.area.tipo === 'coorg')
const tabs = [{ id: 'ligas', titulo: 'Ligas' }, { id: 'equipo', titulo: 'Equipo' }]
</script>
<template>
  <div class="col gap-l">
    <LigasTab v-if="coorg" :org-id="orgId" :org-tipo="area.orgTipo" coorganizador />
    <template v-else>
      <PillTabs v-model="tab" :tabs="tabs" />
      <LigasTab v-if="tab === 'ligas'" :org-id="orgId" :org-tipo="area.orgTipo" />
      <EquipoTab v-else :org-id="orgId" />
    </template>
  </div>
</template>
