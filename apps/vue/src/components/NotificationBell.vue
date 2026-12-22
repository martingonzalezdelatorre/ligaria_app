<script setup lang="ts">
import { intlLocale } from '@/i18n'
import { Bell, CheckCheck } from 'lucide-vue-next'
import { computed, onMounted, onUnmounted, ref } from 'vue'
import { notificaciones } from '@/api'
import type { Notificacion } from '@/api/types'
import { fmtFecha } from '@/lib/dominio'
import { useUi } from '@/stores/ui'

const ui = useUi()
const lista = ref<Notificacion[]>([])
const abierto = ref(false)
const conocidas = new Set<string>()
let primera = true
let timer: number | undefined
const sinLeer = computed(() => lista.value.filter((n) => !n.leidaAt).length)

async function sondear() {
  try {
    const l = await notificaciones.listar()
    for (const n of [...l].reverse()) if (!conocidas.has(n.id)) { conocidas.add(n.id); if (!primera && !n.leidaAt) ui.avisar(n.titulo, 'info') }
    primera = false
    lista.value = l
  } catch { /* se reintenta en el siguiente ciclo */ }
}
async function leer(n: Notificacion) {
  if (n.leidaAt) return
  n.leidaAt = new Date().toISOString()
  try { await notificaciones.leida(n.id) } catch { /* ignorar */ }
}
async function todas() {
  try { await notificaciones.todasLeidas(); await sondear() } catch (e) { ui.error(e) }
}
onMounted(() => { sondear(); timer = window.setInterval(sondear, 30000) })
onUnmounted(() => clearInterval(timer))
</script>

<template>
  <div style="position: relative">
    <button class="btn icon" aria-label="Notificaciones" @click="abierto = !abierto" style="position: relative">
      <Bell :size="21" />
      <span v-if="sinLeer" style="position: absolute; top: 4px; right: 3px; min-width: 18px; height: 18px; padding: 0 5px; border-radius: 9px; background: var(--lima); color: var(--sobre-lima); font-size: 11px; font-weight: 900; display: grid; place-items: center">{{ sinLeer > 9 ? '9+' : sinLeer }}</span>
    </button>
    <template v-if="abierto">
      <div style="position: fixed; inset: 0; z-index: 60" @click="abierto = false" />
      <div class="card flat aparece" style="position: absolute; z-index: 61; top: 48px; left: 0; width: min(360px, 88vw); max-height: 70vh; overflow: auto; background: var(--superficie); box-shadow: var(--sombra)">
        <div class="row" style="padding: 14px 16px; border-bottom: 1px solid var(--borde)">
          <strong class="grow">Notificaciones</strong>
          <button v-if="sinLeer" class="btn text s" @click="todas"><CheckCheck :size="16" /> Marcar leídas</button>
        </div>
        <div v-if="!lista.length" class="estado" style="padding: 36px 16px"><span class="muted">No tienes notificaciones</span></div>
        <div v-else class="list">
          <div v-for="n in lista" :key="n.id" class="list-item click" :style="{ opacity: n.leidaAt ? 0.6 : 1, alignItems: 'flex-start' }" @click="leer(n)">
            <span v-if="!n.leidaAt" style="width: 8px; height: 8px; border-radius: 50%; background: var(--lima); margin-top: 7px; flex: none" />
            <div class="grow">
              <div class="strong" style="font-size: 14px">{{ n.titulo }}</div>
              <div v-if="n.cuerpo" class="sub small">{{ n.cuerpo }}</div>
              <div class="muted small">{{ fmtFecha(n.createdAt, true) }}</div>
            </div>
          </div>
        </div>
      </div>
    </template>
  </div>
</template>
