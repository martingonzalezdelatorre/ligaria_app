<script setup lang="ts">
import { computed } from 'vue'
import type { FilaClasificacion } from '@/api/types'
import { Download } from 'lucide-vue-next'
import { nombreGrupo } from '@/lib/dominio'
import { descargarCsv } from '@/lib/exportar'

const props = defineProps<{ filas: FilaClasificacion[]; mios?: Set<string> }>()
const bloques = computed(() => {
  const m = new Map<string, FilaClasificacion[]>()
  for (const f of props.filas) {
    const k = `${f.categoria ?? ''}|${f.grupo ?? 0}`
    m.set(k, [...(m.get(k) ?? []), f])
  }
  return [...m.entries()]
    .map(([k, filas]) => ({ k, cat: filas[0].categoria, grupo: filas[0].grupo, filas: filas.sort((a, b) => a.posicion - b.posicion) }))
    .sort((a, b) => (a.cat ?? '').localeCompare(b.cat ?? '') || (a.grupo ?? 0) - (b.grupo ?? 0))
})
function exportar() {
  descargarCsv('clasificacion', ['Categoría', 'Grupo', 'Posición', 'Equipo', 'Escuela', 'PJ', 'G', 'E', 'P', 'Sets F', 'Sets C', 'Juegos F', 'Juegos C', 'Puntos'],
    bloques.value.flatMap((b) => b.filas.map((f) => [b.cat, b.grupo ? nombreGrupo(b.grupo) : '', f.posicion, f.equipo, f.escuela, f.pj, f.pg, f.pe, f.pp, f.setsF, f.setsC, f.juegosF, f.juegosC, f.puntos])))
}
const titulo = (b: { cat?: string | null; grupo?: number | null }) => [b.cat, b.grupo ? nombreGrupo(b.grupo) : null].filter(Boolean).join(' · ')
</script>

<template>
  <div class="col">
    <div v-if="bloques.length" class="row"><span class="grow" /><button class="btn outline s" @click="exportar"><Download :size="16" /> Exportar CSV</button></div>
    <div v-for="b in bloques" :key="b.k" class="card flat">
      <div v-if="titulo(b)" class="strong" style="padding: 14px 16px 0">{{ titulo(b) }}</div>
      <div class="tabla-wrap">
        <table class="tabla">
          <thead>
            <tr><th>#</th><th>Equipo</th><th class="num">PJ</th><th class="num">G</th><th class="num">E</th><th class="num">P</th><th class="num">Sets</th><th class="num">Juegos</th><th class="num">Pts</th></tr>
          </thead>
          <tbody>
            <tr v-for="f in b.filas" :key="f.equipoId" :class="{ mio: mios?.has(f.equipoId) }">
              <td class="pos">{{ f.posicion }}</td>
              <td><div class="strong">{{ f.equipo }}</div><div class="small muted">{{ f.escuela }}</div></td>
              <td class="num">{{ f.pj }}</td><td class="num">{{ f.pg }}</td><td class="num">{{ f.pe }}</td><td class="num">{{ f.pp }}</td>
              <td class="num">{{ f.setsF }}–{{ f.setsC }}</td><td class="num">{{ f.juegosF }}–{{ f.juegosC }}</td>
              <td class="num pts">{{ f.puntos }}</td>
            </tr>
          </tbody>
        </table>
      </div>
    </div>
  </div>
</template>
