<script setup lang="ts" generic="K extends string | number">
defineProps<{ tabs: { id: K; titulo: string; badge?: number | null }[]; modelValue: K }>()
defineEmits<{ 'update:modelValue': [K] }>()
</script>
<template>
  <div class="pildoras" role="tablist">
    <button v-for="t in tabs" :key="t.id" role="tab" :class="{ on: t.id === modelValue }" :aria-selected="t.id === modelValue" @click="$emit('update:modelValue', t.id)">
      <slot name="icono" :tab="t" />
      {{ t.titulo }}
      <span v-if="t.badge" class="chip" style="padding: 0 7px; font-size: 11px">{{ t.badge }}</span>
    </button>
  </div>
</template>
