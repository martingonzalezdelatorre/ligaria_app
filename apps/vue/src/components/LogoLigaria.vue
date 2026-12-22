<script setup lang="ts">
import { Trophy } from 'lucide-vue-next'
withDefaults(defineProps<{ tam?: number }>(), { tam: 44 })
</script>
<template>
  <div :style="{ width: tam + 'px', height: tam + 'px', borderRadius: tam * 0.3 + 'px', background: 'var(--lima)', display: 'grid', placeItems: 'center', color: 'var(--sobre-lima)', flex: 'none' }">
    <Trophy :size="tam * 0.52" :stroke-width="2.4" />
  </div>
</template>
