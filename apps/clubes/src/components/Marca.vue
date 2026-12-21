<script setup lang="ts">
import { Trophy } from 'lucide-vue-next'
</script>
<template>
  <div class="row">
    <span class="logo"><Trophy :size="22" :stroke-width="2.4" /></span>
    <span class="strong">Ligaria Clubes</span>
  </div>
</template>
<style scoped>
.logo { width: 42px; height: 42px; border-radius: 13px; display: grid; place-items: center; color: var(--sobre-primario); background: var(--lima); }
</style>
