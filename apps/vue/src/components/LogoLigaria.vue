<script setup lang="ts">
import { Trophy } from 'lucide-vue-next'
withDefaults(defineProps<{ tam?: number }>(), { tam: 44 })
</script>
<template>
  <div :style="{ width: tam + 'px', height: tam + 'px', borderRadius: tam * 0.3 + 'px', background: 'linear-gradient(135deg,#c6ff3d,#7be36b)', boxShadow: `0 0 ${tam * 0.6}px rgba(198,255,61,.45)`, display: 'grid', placeItems: 'center', color: '#06110e', flex: 'none' }">
    <Trophy :size="tam * 0.52" :stroke-width="2.4" />
  </div>
</template>
