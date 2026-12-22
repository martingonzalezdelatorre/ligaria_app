<script setup lang="ts">
import { CheckCircle2, AlertCircle, Info } from 'lucide-vue-next'
import { useUi } from '@/stores/ui'
const ui = useUi()
</script>
<template>
  <div class="toasts" aria-live="polite">
    <div v-for="t in ui.toasts" :key="t.id" class="toast" :class="t.tipo">
      <CheckCircle2 v-if="t.tipo === 'ok'" :size="18" color="var(--menta)" />
      <AlertCircle v-else-if="t.tipo === 'error'" :size="18" color="var(--rojo)" />
      <Info v-else :size="18" />
      <span>{{ t.texto }}</span>
    </div>
  </div>
</template>
