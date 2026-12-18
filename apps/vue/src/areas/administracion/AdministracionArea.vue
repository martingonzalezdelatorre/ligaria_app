<script setup lang="ts">
import { ref } from 'vue'
import { Gavel, ChevronRight, ArrowLeft } from 'lucide-vue-next'
import TextosLegales from './TextosLegales.vue'
import type { Area } from '@/stores/auth'
defineProps<{ area: Area }>()
const vista = ref<'menu' | 'textos'>('menu')
</script>
<template>
  <div v-if="vista === 'menu'" class="grid c2">
    <div class="card hover row" @click="vista = 'textos'"><span class="avatar"><Gavel :size="20" /></span>
      <div class="grow"><div class="strong" style="font-size: 17px">Textos legales</div><div class="small sub">Consentimientos, políticas y autorizaciones que firman familias y jugadores.</div></div><ChevronRight :size="18" class="muted" /></div>
  </div>
  <div v-else><button class="volver" @click="vista = 'menu'"><ArrowLeft :size="18" /> Administración</button><TextosLegales :org-id="area.orgId!" /></div>
</template>
