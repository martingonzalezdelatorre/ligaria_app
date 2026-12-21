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
.logo { width: 42px; height: 42px; border-radius: 13px; display: grid; place-items: center; color: var(--tinta); background: linear-gradient(135deg, #c6ff3d, #7be36b); }
</style>
