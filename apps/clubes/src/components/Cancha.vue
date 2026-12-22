<script setup lang="ts">
import type { Deporte } from '../api'
import { tonoDeporte } from '../tipos'

/** Pista vista desde arriba con sus medidas reales: 1 unidad = 1 metro, así una de tenis sale más grande que una de pádel. */
withDefaults(defineProps<{ deporte: Deporte; cubierta?: boolean; /** Pintada = publicada; si no, solo a línea. */ pintada?: boolean }>(), { cubierta: false, pintada: true })
</script>
<template>
  <svg class="cancha" :class="[tonoDeporte(deporte), { pintada }]" viewBox="-15 -8 30 16" fill="none" aria-hidden="true">
    <g v-if="deporte === 'Pádel'">
      <rect class="suelo" x="-10" y="-5" width="20" height="10" />
      <path class="linea" d="M-6.95-5V5M6.95-5V5M-6.95 0H6.95" />
      <path class="red" d="M0-5V5" />
      <rect class="malla" x="-10" y="-5" width="20" height="10" />
      <!-- Cristales del fondo y sus vueltas -->
      <path class="muro" d="M-6-5H-10V5H-6M6-5H10V5H6" />
    </g>
    <g v-else-if="deporte === 'Tenis'">
      <rect class="suelo" x="-11.885" y="-5.485" width="23.77" height="10.97" />
      <rect class="linea" x="-11.885" y="-5.485" width="23.77" height="10.97" />
      <path class="linea" d="M-11.885-4.115H11.885M-11.885 4.115H11.885M-6.4-4.115V4.115M6.4-4.115V4.115M-6.4 0H6.4" />
      <path class="red" d="M0-6.4V6.4" />
    </g>
    <g v-else>
      <rect class="suelo" x="-6.705" y="-3.05" width="13.41" height="6.1" />
      <rect class="linea" x="-6.705" y="-3.05" width="13.41" height="6.1" />
      <path class="linea" d="M-2.13-3.05V3.05M2.13-3.05V3.05M-6.705 0H-2.13M2.13 0H6.705" />
      <path class="red" d="M0-3.35V3.35" />
    </g>
    <!-- Cubierta: la nave que la rodea, con sus cerchas -->
    <g v-if="cubierta" class="nave">
      <path class="cercha" d="M-7-7.2V7.2M0-7.2V7.2M7-7.2V7.2" />
      <rect x="-14" y="-7.2" width="28" height="14.4" rx=".4" />
    </g>
  </svg>
</template>
<style scoped>
.cancha { --suelo: var(--padel); display: block; width: 100%; height: auto; }
.arcilla { --suelo: var(--arcilla); }
.laguna { --suelo: var(--laguna); }
.suelo { fill: var(--suelo); fill-opacity: 0; transition: fill-opacity .25s; }
.linea, .red, .muro { stroke: var(--suelo); stroke-width: .14; transition: stroke .25s; }
.malla { stroke: var(--suelo); stroke-width: .14; }
.red { stroke-width: .22; }
.muro { stroke-width: .34; }
.pintada .suelo { fill-opacity: 1; }
.pintada .linea, .pintada .red { stroke: #fff; }
.pintada .muro, .pintada .malla { stroke: var(--tinta); }
.nave rect { stroke: var(--texto-3); stroke-width: .26; }
.cercha { stroke: var(--texto-3); stroke-width: .12; opacity: .55; }
</style>
