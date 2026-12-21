<script setup lang="ts">
defineProps<{ claro?: boolean }>()
</script>
<template>
  <div class="row marca" :class="{ claro }">
    <svg class="logo" viewBox="0 0 32 32" aria-hidden="true">
      <rect width="32" height="32" rx="9" fill="currentColor" class="fondo" />
      <g fill="none" stroke="#fff" stroke-width="1.8" stroke-linecap="round">
        <rect x="6.5" y="8.5" width="19" height="15" rx="1.5" />
        <path d="M16 8.5v15M6.5 16h19" />
      </g>
      <circle cx="21.5" cy="12.2" r="2.3" class="bola" />
    </svg>
    <span class="nombre">Ligaria <b>Clubes</b></span>
  </div>
</template>
<style scoped>
.marca { gap: 10px; }
.logo { width: 34px; height: 34px; color: var(--lima); flex: none; }
.claro .logo { color: var(--tinta-2); }
.claro .fondo { stroke: rgba(255, 255, 255, .22); }
.bola { fill: var(--bola); }
.nombre { font-weight: 600; font-size: 16px; letter-spacing: -0.02em; }
.nombre b { font-weight: 800; }
.claro .nombre { color: #fff; }
</style>
