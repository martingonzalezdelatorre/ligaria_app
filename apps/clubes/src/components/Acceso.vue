<script setup lang="ts">
import Marca from './Marca.vue'
defineProps<{ titulo: string; subtitulo: string }>()
</script>
<template>
  <main class="acceso">
    <Marca />
    <div class="card col">
      <div>
        <h1>{{ titulo }}</h1>
        <p class="sub mt-s">{{ subtitulo }}</p>
      </div>
      <slot />
    </div>
  </main>
</template>
<style scoped>
.acceso { min-height: 100%; display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 20px; padding: 24px; }
.card { width: min(100%, 420px); gap: 16px; }
</style>
