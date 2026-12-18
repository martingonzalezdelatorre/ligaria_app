<script setup lang="ts">
defineProps<{ texto: string; detalle?: string }>()
</script>
<template>
  <div class="estado">
    <div class="medallon"><slot name="icono" /></div>
    <div class="strong" style="font-size: 17px; color: #fff">{{ texto }}</div>
    <p v-if="detalle" class="sub" style="max-width: 420px">{{ detalle }}</p>
    <slot />
  </div>
</template>
