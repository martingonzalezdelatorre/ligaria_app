<script setup lang="ts">
import Shell from './components/Shell.vue'
</script>
<template>
  <Shell v-if="$route.meta.privada"><RouterView /></Shell>
  <RouterView v-else />
</template>
