<script setup lang="ts">
import { CircleAlert, CircleCheck } from 'lucide-vue-next'
import { avisos } from '../lib/estado'
</script>
<template>
  <div class="avisos-pila" role="status" aria-live="polite">
    <TransitionGroup name="aviso">
      <div v-for="a in avisos" :key="a.id" class="aviso" :class="a.tipo">
        <component :is="a.tipo === 'ok' ? CircleCheck : CircleAlert" :size="18" />
        <span>{{ a.texto }}</span>
      </div>
    </TransitionGroup>
  </div>
</template>
<style scoped>
.avisos-pila { position: fixed; z-index: 300; right: 20px; bottom: 20px; display: flex; flex-direction: column; gap: 8px; align-items: flex-end; pointer-events: none; }
.aviso { pointer-events: auto; display: flex; align-items: center; gap: 10px; max-width: min(420px, calc(100vw - 32px)); padding: 11px 16px; border-radius: 12px; background: var(--tinta); color: #fff; font-weight: 600; font-size: 14px; box-shadow: var(--sombra); }
.aviso svg { flex: none; color: var(--bola); }
.aviso.error svg { color: #ff8e7a; }
.aviso-enter-active, .aviso-leave-active { transition: all .25s cubic-bezier(.2, .8, .2, 1); }
.aviso-enter-from, .aviso-leave-to { opacity: 0; transform: translateY(10px); }
@media (max-width: 860px) { .avisos-pila { right: 12px; left: 12px; bottom: 84px; align-items: stretch; } }
</style>
