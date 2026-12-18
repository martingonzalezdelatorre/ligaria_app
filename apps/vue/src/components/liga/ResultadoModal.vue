<script setup lang="ts">
import { computed, onMounted, reactive, ref } from 'vue'
import { encuentros, equipos, ligas } from '@/api'
import type { Encuentro, JugadorEquipo, Marcador, PartidoDetalle } from '@/api/types'
import { useAcciones } from '@/composables/useAcciones'
import { partidoDecidido, setValido } from '@/lib/dominio'
import AppModal from '../AppModal.vue'

const props = defineProps<{ encuentro: Encuentro; detalle: { partidos: PartidoDetalle[]; incomparecencia?: string | null } }>()
const emit = defineEmits<{ cerrar: []; guardado: [] }>()
const { ejecutar, ocupado, ui } = useAcciones()

interface Fila { orden: number; tipo: string; local: (string | null)[]; vis: (string | null)[]; sets: { l: number | null; v: number | null }[] }
const reglas = ref<Marcador | null>(null)
const plantLocal = ref<JugadorEquipo[]>([])
const plantVis = ref<JugadorEquipo[]>([])
const incomp = ref<string | null>(props.detalle.incomparecencia ?? null)
const setsMax = computed(() => reglas.value?.sets ?? 3)

const filas = reactive<Fila[]>(props.detalle.partidos.map((p) => {
  const n = p.tipo === 'dobles' ? 2 : 1
  const sel = (lado: string) => { const ids = p.jugadores.filter((j) => j.lado === lado).map((j) => j.jugadorId); return Array.from({ length: n }, (_, i) => ids[i] ?? null) }
  const sets = Array.from({ length: Math.max(setsMax.value, p.sets.length, 3) }, (_, i) => ({ l: p.sets[i]?.[0] ?? null, v: p.sets[i]?.[1] ?? null }))
  return { orden: p.orden, tipo: p.tipo, local: sel('local'), vis: sel('visitante'), sets }
}))

onMounted(async () => {
  const [ls, pl, pv] = await Promise.all([
    ligas.mis().catch(() => []),
    equipos.jugadores(props.encuentro.localEquipoId).catch(() => []),
    equipos.jugadores(props.encuentro.visitanteEquipoId).catch(() => []),
  ])
  const l = ls.find((x) => x.id === props.encuentro.competicionId)
  if (l?.juegosPorSet) reglas.value = { juegos: l.juegosPorSet, sets: l.setsPorPartido ?? 3, superTiebreak: !!l.superTiebreak }
  plantLocal.value = pl; plantVis.value = pv
  for (const f of filas) while (f.sets.length < (reglas.value?.sets ?? 3)) f.sets.push({ l: null, v: null })
})
const nom = (j: JugadorEquipo) => `${j.nombre} ${j.apellidos ?? ''}`.trim()

async function enviar() {
  let cuerpo: unknown
  if (incomp.value) cuerpo = { incomparecencia: incomp.value, partidos: [] }
  else {
    const partidos: unknown[] = []
    for (const f of filas) {
      const sets: number[][] = []
      for (const s of f.sets) {
        if (s.l == null && s.v == null) continue
        if (s.l == null || s.v == null || s.l < 0 || s.v < 0) return ui.avisar(`Completa los marcadores del partido ${f.orden}.`, 'error')
        if (s.l === s.v) return ui.avisar(`Un set no puede acabar en empate (partido ${f.orden}).`, 'error')
        sets.push([s.l, s.v])
      }
      if (!sets.length) continue
      const r = reglas.value
      if (r) {
        for (let k = 0; k < sets.length; k++) if (!setValido(r, sets[k][0], sets[k][1], k + 1)) return ui.avisar(`El set ${k + 1} del partido ${f.orden} no es un marcador posible.`, 'error')
        if (!partidoDecidido(r, sets)) return ui.avisar(`El partido ${f.orden} aún no tiene ganador.`, 'error')
      }
      const l = [...new Set(f.local.filter(Boolean))] as string[], v = [...new Set(f.vis.filter(Boolean))] as string[]
      if (plantLocal.value.length && l.length < f.local.length) return ui.avisar(`Elige los jugadores locales del partido ${f.orden}.`, 'error')
      partidos.push({ orden: f.orden, local: l, visitante: v, sets })
    }
    if (!partidos.length) return ui.avisar('Añade al menos un set con marcador.', 'error')
    cuerpo = { incomparecencia: null, partidos }
  }
  await ejecutar(async () => { await encuentros.resultado(props.encuentro.encuentroId, cuerpo); ui.ok('Resultado guardado'); emit('guardado'); emit('cerrar') })
}
</script>

<template>
  <AppModal :titulo="`${encuentro.local} – ${encuentro.visitante}`" ancho @cerrar="emit('cerrar')">
    <label class="check">
      <input type="checkbox" :checked="!!incomp" @change="incomp = ($event.target as HTMLInputElement).checked ? 'visitante' : null" />
      <span><span class="t">Incomparecencia</span><br /><span class="hint">Un equipo no se presentó.</span></span></label>
    <div v-if="incomp" class="field"><label>¿Quién no se presentó?</label>
      <div class="seg"><button :class="{ on: incomp === 'local' }" @click="incomp = 'local'">{{ encuentro.local }}</button><button :class="{ on: incomp === 'visitante' }" @click="incomp = 'visitante'">{{ encuentro.visitante }}</button></div></div>
    <template v-else>
      <div v-if="reglas" class="hint">Sets a {{ reglas.juegos }} juegos · al mejor de {{ reglas.sets }}<template v-if="reglas.superTiebreak"> · súper tie-break a 10</template></div>
      <div v-for="f in filas" :key="f.orden" class="card col">
        <div class="row"><strong class="grow">Partido {{ f.orden }}</strong><span class="chip gris">{{ f.tipo === 'dobles' ? 'Dobles' : 'Individual' }}</span></div>
        <div class="form-grid">
          <div class="col gap-s"><span class="label">{{ encuentro.local }}</span>
            <template v-if="plantLocal.length"><select v-for="(_, i) in f.local" :key="i" v-model="f.local[i]" class="select"><option :value="null" disabled>Jugador…</option><option v-for="j in plantLocal" :key="j.jugadorId" :value="j.jugadorId">{{ nom(j) }}</option></select></template>
            <span v-else class="hint">Sin plantilla visible</span></div>
          <div class="col gap-s"><span class="label">{{ encuentro.visitante }}</span>
            <template v-if="plantVis.length"><select v-for="(_, i) in f.vis" :key="i" v-model="f.vis[i]" class="select"><option :value="null" disabled>Jugador…</option><option v-for="j in plantVis" :key="j.jugadorId" :value="j.jugadorId">{{ nom(j) }}</option></select></template>
            <span v-else class="hint">Sin plantilla visible</span></div>
        </div>
        <div class="row wrap" style="gap: 8px"><span class="label" style="width: 56px">Sets</span>
          <div v-for="(s, i) in f.sets" :key="i" class="row" style="gap: 4px"><input v-model.number="s.l" class="input set-input" type="number" min="0" inputmode="numeric" /><span class="muted">–</span><input v-model.number="s.v" class="input set-input" type="number" min="0" inputmode="numeric" /></div>
        </div>
      </div>
    </template>
    <template #pie><button class="btn ghost" @click="emit('cerrar')">Cancelar</button><button class="btn" :disabled="ocupado" @click="enviar">Guardar resultado</button></template>
  </AppModal>
</template>
