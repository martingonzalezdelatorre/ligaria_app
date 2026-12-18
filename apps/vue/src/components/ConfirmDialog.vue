<script setup lang="ts">
import AppModal from './AppModal.vue'
import { useUi } from '@/stores/ui'
const ui = useUi()
</script>
<template>
  <AppModal v-if="ui.confirmacion" :titulo="ui.confirmacion.titulo" @cerrar="ui.responder(false)">
    <p v-if="ui.confirmacion.texto" class="sub">{{ ui.confirmacion.texto }}</p>
    <template #pie>
      <button class="btn ghost" @click="ui.responder(false)">Cancelar</button>
      <button class="btn" :class="{ danger: ui.confirmacion.peligro }" @click="ui.responder(true)">
        {{ ui.confirmacion.etiqueta ?? 'Aceptar' }}
      </button>
    </template>
  </AppModal>
</template>
