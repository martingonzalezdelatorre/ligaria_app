<script setup lang="ts">
import { X } from 'lucide-vue-next'
import { onMounted, onUnmounted } from 'vue'
const props = defineProps<{ titulo: string; ancho?: boolean }>()
const emit = defineEmits<{ cerrar: [] }>()
const tecla = (e: KeyboardEvent) => e.key === 'Escape' && emit('cerrar')
onMounted(() => { window.addEventListener('keydown', tecla); document.body.style.overflow = 'hidden' })
onUnmounted(() => { window.removeEventListener('keydown', tecla); document.body.style.overflow = '' })
void props
</script>
<template>
  <Teleport to="body">
    <div class="modal-fondo" @mousedown.self="emit('cerrar')">
      <div class="modal" :class="{ ancho }" role="dialog" aria-modal="true">
        <div class="modal-cab">
          <h3>{{ titulo }}</h3>
          <button class="btn icon" aria-label="Cerrar" @click="emit('cerrar')"><X :size="20" /></button>
        </div>
        <div class="modal-cuerpo"><slot /></div>
        <div v-if="$slots.pie" class="modal-pie"><slot name="pie" /></div>
        <div v-else style="height: 14px" />
      </div>
    </div>
  </Teleport>
</template>
