<script setup lang="ts">
import { ref } from 'vue'
import PillTabs from '@/components/PillTabs.vue'
import LigaTab from '@/components/liga/LigaTab.vue'
import CalendarioTab from '@/components/liga/CalendarioTab.vue'
import FichaTab from './FichaTab.vue'
import AvisoFirmas from './AvisoFirmas.vue'
import type { Area } from '@/stores/auth'
defineProps<{ area: Area }>()
const tab = ref('liga')
const tabs = [{ id: 'liga', titulo: 'Liga' }, { id: 'calendario', titulo: 'Calendario' }, { id: 'ficha', titulo: 'Mi ficha' }]
</script>
<template>
  <div class="col gap-l">
    <AvisoFirmas />
    <PillTabs v-model="tab" :tabs="tabs" />
    <LigaTab v-if="tab === 'liga'" />
    <CalendarioTab v-else-if="tab === 'calendario'" />
    <FichaTab v-else />
  </div>
</template>
