<script setup lang="ts">
import { computed, ref } from 'vue'
import { FileSignature } from 'lucide-vue-next'
import { textos } from '@/api'
import type { TextoPendiente } from '@/api/types'
import { useAsync } from '@/composables/useAsync'
import { useAcciones } from '@/composables/useAcciones'
import { ETQ_PROCESO } from '@/lib/dominio'
import AppModal from '@/components/AppModal.vue'

const { ejecutar, ocupado, ui } = useAcciones()
const pend = useAsync(() => textos.pendientes().catch(() => [] as TextoPendiente[]))
const abierto = ref(false)
const lista = computed(() => pend.data.value ?? [])
const aceptado = ref<Set<string>>(new Set())
const clave = (t: TextoPendiente) => `${t.jugadorId}|${t.textoLegalId}`
const porJugador = computed(() => {
  const m = new Map<string, TextoPendiente[]>()
  for (const t of lista.value) m.set(t.jugadorNombre, [...(m.get(t.jugadorNombre) ?? []), t])
  return [...m.entries()]
})
async function firmar(t: TextoPendiente) {
  await ejecutar(async () => { await textos.aceptar(t.jugadorId, t.textoLegalId, t.version); ui.ok('Documento firmado'); await pend.recargar() })
}
void aceptado
</script>

<template>
  <div v-if="lista.length" class="avisos row wrap aparece">
    <span class="avatar" style="color: var(--naranja); background: rgba(217, 88, 43, .14); border-color: rgba(217, 88, 43, .4)"><FileSignature :size="20" /></span>
    <div class="grow"><div class="strong">Tienes {{ lista.length }} documento{{ lista.length > 1 ? 's' : '' }} pendiente{{ lista.length > 1 ? 's' : '' }} de firma</div><div class="small sub">Tu escuela necesita tu aceptación para continuar.</div></div>
    <button class="btn s" @click="abierto = true">Revisar y firmar</button>
  </div>
  <AppModal v-if="abierto" titulo="Documentos pendientes" ancho @cerrar="abierto = false">
    <p v-if="!lista.length" class="sub">No quedan documentos por firmar. ¡Gracias!</p>
    <section v-for="[nombre, ts] in porJugador" :key="nombre" class="col">
      <h3>{{ nombre }}</h3>
      <div v-for="t in ts" :key="clave(t)" class="card col">
        <div class="row wrap"><strong class="grow">{{ t.titulo }}</strong><span class="chip gris">{{ ETQ_PROCESO[t.proceso] ?? t.proceso }}</span><span v-if="t.esNuevaVersion" class="chip naranja">Nueva versión</span><span v-if="t.obligatorio" class="chip rojo">Obligatorio</span></div>
        <div class="sub" style="white-space: pre-wrap; max-height: 220px; overflow: auto">{{ t.contenido }}</div>
        <div class="row" style="justify-content: flex-end"><button class="btn s" :disabled="ocupado" @click="firmar(t)">Acepto y firmo</button></div>
      </div>
    </section>
    <template #pie><button class="btn ghost" @click="abierto = false">Cerrar</button></template>
  </AppModal>
</template>
