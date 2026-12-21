<script setup lang="ts">
import type { Deporte } from '../api'

defineProps<{ deporte: Deporte }>()
</script>
<template>
  <!-- Pista vista desde arriba; trazo blanco translúcido sobre el fondo de la tarjeta. -->
  <svg class="cancha" viewBox="0 0 200 110" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" aria-hidden="true">
    <template v-if="deporte === 'Pádel'">
      <rect x="30" y="10" width="140" height="90" rx="4" />
      <path d="M100 10v90" stroke-width="2.4" />
      <path d="M62 10v90M138 10v90M62 55h76" />
      <path d="M30 10h140" stroke-width="3" opacity=".55" />
      <path d="M30 100h140" stroke-width="3" opacity=".55" />
    </template>
    <template v-else-if="deporte === 'Tenis'">
      <rect x="20" y="8" width="160" height="94" rx="3" />
      <path d="M20 22h160M20 88h160" />
      <path d="M100 8v94" stroke-width="2.4" />
      <path d="M60 22v66M140 22v66M60 55h80" />
    </template>
    <template v-else>
      <rect x="35" y="12" width="130" height="86" rx="3" />
      <path d="M100 12v86" stroke-width="2.4" />
      <path d="M72 12v86M128 12v86" />
      <path d="M35 55h37M128 55h37" />
    </template>
    <circle v-if="deporte !== 'Pickleball'" cx="148" cy="38" r="4.5" fill="currentColor" stroke="none" opacity=".9" />
    <circle v-else cx="148" cy="38" r="4.5" stroke-width="1.6" />
  </svg>
</template>
<style scoped>
.cancha { width: 100%; height: 100%; }
</style>
