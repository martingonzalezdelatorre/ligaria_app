<script setup lang="ts">
defineProps<{ label: string; hint?: string; error?: string | null }>()
</script>
<template>
  <div class="field">
    <label>{{ label }}</label>
    <slot />
    <span v-if="error" class="error-text">{{ error }}</span>
    <span v-else-if="hint" class="hint">{{ hint }}</span>
  </div>
</template>
