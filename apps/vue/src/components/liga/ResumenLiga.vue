<script setup lang="ts">
import { computed } from 'vue'
import { Crown, Medal } from 'lucide-vue-next'
import type { Encuentro, FilaClasificacion } from '@/api/types'
import { resumenLiga } from '@/lib/dominio'

const props = defineProps<{ encuentros: Encuentro[]; clasificacion: FilaClasificacion[] }>()
const r = computed(() => resumenLiga(props.encuentros, props.clasificacion))
const pct = computed(() => (r.value.total ? Math.round((r.value.jugados / r.value.total) * 100) : 0))
</script>
<template>
  <div class="card col">
    <div class="row between"><strong>Progreso de la liga</strong><span class="chip">{{ pct }}%</span></div>
    <div style="height: 10px; border-radius: 6px; background: var(--superficie-3); overflow: hidden">
      <div :style="{ width: pct + '%', height: '100%', background: 'linear-gradient(90deg,#c6ff3d,#14c79a)', transition: 'width .5s' }" />
    </div>
    <div class="row sub"><span>{{ r.jugados }} jugados</span><span>·</span><span>{{ r.pendientes }} pendientes</span></div>
    <template v-for="c in r.categorias" :key="c.categoria">
      <div v-if="c.campeon" class="row" style="padding-top: 6px">
        <span class="avatar"><Crown :size="20" /></span>
        <div class="grow"><div class="small muted">{{ c.categoria || 'Campeón' }}</div><div class="strong">{{ c.campeon }}</div></div>
        <span v-if="c.subcampeon" class="sub row" style="gap: 6px"><Medal :size="16" /> {{ c.subcampeon }}</span>
      </div>
    </template>
  </div>
</template>
