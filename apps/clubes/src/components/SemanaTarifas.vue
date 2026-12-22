<script setup lang="ts">
import { computed } from 'vue'
import { useRouter } from 'vue-router'
import type { Deporte, Tarifa } from '../api'
import { aMin, deMin, letras, nombresDia } from '../lib/tarifas'

const props = defineProps<{ tarifas: Tarifa[]; filtro?: Deporte | null; px?: number; resaltar?: string }>()
const router = useRouter()

const PX = computed(() => props.px ?? 0.6)
const lista = computed(() => props.tarifas.filter((t) => aMin(t.desde) < aMin(t.hasta) && (!props.filtro || !t.deporte || t.deporte === props.filtro)))
const abre = computed(() => (lista.value.length ? Math.floor(Math.min(...lista.value.map((t) => aMin(t.desde))) / 60) * 60 : 540))
const cierra = computed(() => (lista.value.length ? Math.ceil(Math.max(...lista.value.map((t) => aMin(t.hasta))) / 60) * 60 : 1380))
const horas = computed(() => Array.from({ length: (cierra.value - abre.value) / 60 + 1 }, (_, i) => abre.value + i * 60))

// Cuando hay tarifas por deporte, cada deporte tiene su carril dentro del día; las de «todos» ocupan el día entero.
const carriles = computed<Deporte[]>(() => (['Pádel', 'Tenis', 'Pickleball'] as Deporte[]).filter((d) => lista.value.some((t) => t.deporte === d)))
function caja(t: Tarifa) {
  const n = carriles.value.length
  if (!t.deporte || n === 0) return { left: '3px', right: '3px' }
  const i = carriles.value.indexOf(t.deporte)
  return { left: `calc(${(i / n) * 100}% + 2px)`, right: `calc(${((n - 1 - i) / n) * 100}% + 2px)` }
}
const tono = (t: Tarifa) => (t.deporte === 'Tenis' ? 'arcilla' : t.deporte === 'Pickleball' ? 'laguna' : t.deporte === 'Pádel' ? 'pitch' : 'todos')
const precio = (t: Tarifa) => (t.disponible ? `${t.precioHora.toLocaleString('es-ES')} €` : 'Cerrado')
</script>
<template>
  <div class="sem" :style="{ '--alto': (cierra - abre) * PX + 'px' }">
    <div class="cab"><span /><b v-for="(l, d) in letras" :key="l" :title="nombresDia[d]">{{ nombresDia[d].slice(0, 3) }}</b></div>
    <div class="cuerpo">
      <div class="horas"><span v-for="h in horas" :key="h" class="num" :style="{ top: (h - abre) * PX + 'px' }">{{ deMin(h).slice(0, 2) }}</span></div>
      <div v-for="(l, d) in letras" :key="l" class="dia">
        <i v-for="h in horas" :key="h" class="linea" :style="{ top: (h - abre) * PX + 'px' }" />
        <template v-for="t in lista" :key="t.id">
          <button
            v-if="t.dias.includes(d + 1)" type="button" class="franja" :class="[tono(t), { actual: t.id === resaltar, cerrada: !t.disponible, carril: !!t.deporte && carriles.length > 1 }]"
            :style="{ top: (aMin(t.desde) - abre) * PX + 'px', height: (aMin(t.hasta) - aMin(t.desde)) * PX - 2 + 'px', ...caja(t) }"
            :title="`${t.nombre}${t.deporte ? ' · ' + t.deporte : ''} · ${t.desde}–${t.hasta} · ${precio(t)}`"
            :aria-label="`${nombresDia[d]}: ${t.nombre}, ${t.desde} a ${t.hasta}, ${precio(t)}`"
            @click="t.id !== resaltar && router.push(`/tarifas/${t.id}`)"
          ><b class="num">{{ precio(t) }}</b><small class="ellipsis">{{ t.nombre }}</small><small v-if="!(t.deporte && carriles.length > 1)" class="rango num">{{ t.desde }}–{{ t.hasta }}</small></button>
        </template>
      </div>
    </div>
    <p v-if="carriles.length" class="leyenda small muted">
      <span v-for="c in carriles" :key="c"><i :class="c === 'Tenis' ? 'arcilla' : c === 'Pickleball' ? 'laguna' : 'pitch'" />{{ c }}</span><span><i class="todos" />Todos</span>
    </p>
    <p v-if="!lista.length" class="small muted vacia-s">Sin tarifas para mostrar.</p>
  </div>
</template>
<style scoped>
.cab, .cuerpo { display: grid; grid-template-columns: 26px repeat(7, minmax(0, 1fr)); gap: 6px; }
.cab { padding-bottom: 8px; }
.cab b { text-align: center; font-size: 12.5px; font-weight: 650; color: var(--texto-2); }
.cuerpo { position: relative; }
.horas { position: relative; height: var(--alto); }
.horas span { position: absolute; transform: translateY(-50%); right: 4px; font-size: 11px; font-weight: 650; color: var(--texto-3); }
.dia { container-type: inline-size; position: relative; height: var(--alto); background: var(--superficie-2); border-radius: 8px; }
.linea { position: absolute; left: 0; right: 0; height: 1px; background: var(--borde); pointer-events: none; }
.franja { position: absolute; display: flex; flex-direction: column; align-items: flex-start; justify-content: flex-start; gap: 1px; overflow: hidden; padding: 6px 8px; border: 0; border-left: 3px solid var(--c); border-radius: 7px; text-align: left; line-height: 1.25; background: color-mix(in srgb, var(--c) 14%, #fff); color: color-mix(in srgb, var(--c) 72%, #000); transition: filter .12s, box-shadow .12s; }
.franja b { font-size: 14px; white-space: nowrap; }
.franja small { font-size: 11.5px; max-width: 100%; }
.franja .rango { white-space: nowrap; }
.franja:hover { box-shadow: 0 4px 12px rgba(15, 23, 42, .16); z-index: 2; }
@container (max-width: 110px) { .franja .rango { display: none; } }
/* Columna estrecha (móvil): solo el precio; el resto está en el título y en el lector de pantalla. */
@container (max-width: 76px) {
  .franja:not(.carril) { padding: 5px 0 5px 2px; }
  .franja:not(.carril) b { font-size: 11px; letter-spacing: -.03em; }
  .franja:not(.carril) small { display: none; }
}
.todos { --c: var(--lima); }
.pitch { --c: var(--padel); }
.arcilla { --c: var(--arcilla); }
.laguna { --c: var(--laguna); }
.franja.carril { border-left: 0; border-right: 3px solid var(--c); padding: 4px 0; align-items: center; justify-content: flex-start; writing-mode: vertical-rl; transform: rotate(180deg); flex-direction: row; gap: 6px; }
.franja.carril b { font-size: 11.5px; }
.franja.carril small { font-size: 10px; max-width: none; }
.franja.carril { z-index: 1; }
.franja.actual { background: var(--c); color: #fff; z-index: 3; cursor: default; }
.franja.cerrada { --c: var(--texto-3); background: repeating-linear-gradient(135deg, #d3d8e0 0 5px, #e4e8ee 5px 10px); color: var(--texto-3); }
.leyenda { display: flex; flex-wrap: wrap; gap: 4px 14px; margin-top: 12px; }
.leyenda i { display: inline-block; width: 11px; height: 11px; border-radius: 4px; margin-right: 6px; vertical-align: -1px; background: var(--c); }
@media (max-width: 600px) { .cab, .cuerpo { gap: 3px; } }
.vacia-s { margin-top: 10px; }
</style>
