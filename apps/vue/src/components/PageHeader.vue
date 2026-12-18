<script setup lang="ts">
defineProps<{ titulo: string; sub?: string }>()
</script>
<template>
  <div class="cabecera-pagina">
    <div class="grow">
      <h1>{{ titulo }}</h1>
      <p v-if="sub" class="sub mt-s">{{ sub }}</p>
    </div>
    <slot />
  </div>
</template>
