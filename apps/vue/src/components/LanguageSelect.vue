<script setup lang="ts">
import { Globe } from 'lucide-vue-next'
import { IDIOMAS, cambiarIdioma, idioma, type Idioma } from '@/i18n'
withDefaults(defineProps<{ compacto?: boolean }>(), { compacto: false })
</script>
<template>
  <label class="row gap-s" style="position: relative">
    <Globe :size="17" class="muted" style="position: absolute; left: 12px; pointer-events: none" />
    <select class="select" :value="idioma" aria-label="Idioma" :style="{ minHeight: compacto ? '38px' : '44px', padding: compacto ? '6px 36px 6px 36px' : '8px 40px 8px 38px', fontSize: '13.5px', fontWeight: 700 }" @change="cambiarIdioma(($event.target as HTMLSelectElement).value as Idioma)">
      <option v-for="i in IDIOMAS" :key="i.id" :value="i.id">{{ i.nombre }}</option>
    </select>
  </label>
</template>
