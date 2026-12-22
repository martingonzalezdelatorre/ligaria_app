<script setup lang="ts">
import { computed } from 'vue'
import { Clock, Lock } from 'lucide-vue-next'
import { suscripciones } from '@/api'
import { useAsync } from '@/composables/useAsync'
import { elegirAviso } from '@/lib/suscripcion'

// Si la consulta falla no se avisa de nada: este aviso nunca debe estorbar.
const { data } = useAsync(() => suscripciones.mias().catch(() => []))
const aviso = computed(() => elegirAviso(data.value ?? []))
</script>
<template>
  <div v-if="aviso" class="aviso" :class="{ urgente: aviso.urgente }" role="status" data-test="aviso-suscripcion">
    <component :is="aviso.caducada ? Lock : Clock" :size="18" />
    <span>{{ aviso.texto }}</span>
  </div>
</template>
<style scoped>
.aviso { display: flex; align-items: center; gap: 10px; padding: 10px 16px; font-weight: 600; font-size: 14px; background: rgba(37, 99, 235, .12); color: var(--lima); border-bottom: 1px solid var(--borde); }
.aviso.urgente { background: rgba(217, 45, 45, .16); color: var(--rojo); }
</style>
