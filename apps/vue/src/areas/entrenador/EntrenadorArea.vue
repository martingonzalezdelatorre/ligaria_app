<script setup lang="ts">
import { ref } from 'vue'
import PillTabs from '@/components/PillTabs.vue'
import LigaTab from '@/components/liga/LigaTab.vue'
import CalendarioTab from '@/components/liga/CalendarioTab.vue'
import MisEquiposTab from './MisEquiposTab.vue'
import ProximaJornadaTab from './ProximaJornadaTab.vue'
import EntrenosTab from './EntrenosTab.vue'
import type { Area } from '@/stores/auth'
defineProps<{ area: Area }>()
const tab = ref('equipos')
const tabs = [{ id: 'equipos', titulo: 'Mis equipos' }, { id: 'jornada', titulo: 'Próxima jornada' }, { id: 'calendario', titulo: 'Calendario' }, { id: 'liga', titulo: 'Liga' }, { id: 'entrenos', titulo: 'Entrenos' }]
</script>
<template>
  <div class="col gap-l">
    <PillTabs v-model="tab" :tabs="tabs" />
    <MisEquiposTab v-if="tab === 'equipos'" />
    <ProximaJornadaTab v-else-if="tab === 'jornada'" />
    <CalendarioTab v-else-if="tab === 'calendario'" solo-entrenador />
    <LigaTab v-else-if="tab === 'liga'" solo-entrenador />
    <EntrenosTab v-else />
  </div>
</template>
