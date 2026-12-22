<script setup lang="ts">
import { AlertTriangle } from 'lucide-vue-next'
defineProps<{ cargando: boolean; error: string | null; tiene: boolean }>()
defineEmits<{ reintentar: [] }>()
</script>
<template>
  <div v-if="error && !tiene" class="estado">
    <div class="medallon" style="color: var(--rojo); background: rgba(217, 45, 45, .12); border-color: rgba(217, 45, 45, .3)"><AlertTriangle :size="36" /></div>
    <p>{{ error }}</p>
    <button class="btn outline" @click="$emit('reintentar')">Reintentar</button>
  </div>
  <div v-else-if="cargando && !tiene" class="col" style="padding: 8px 0">
    <div class="skeleton" style="height: 74px" /><div class="skeleton" style="height: 74px" /><div class="skeleton" style="height: 74px" />
  </div>
  <slot v-else />
</template>
