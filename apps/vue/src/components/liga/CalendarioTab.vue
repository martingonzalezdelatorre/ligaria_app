<script setup lang="ts">
import { intlLocale } from '@/i18n'
import { computed, ref } from 'vue'
import { ChevronLeft, ChevronRight, Dumbbell, Swords, CalendarDays, Check, X, Download } from 'lucide-vue-next'
import { encuentros as apiEnc, entrenos as apiEntr, familia, ligas } from '@/api'
import type { Convocatoria, Encuentro, Entreno } from '@/api/types'
import { useAsync } from '@/composables/useAsync'
import { useAcciones } from '@/composables/useAcciones'
import { fechaEncuentro, fmtDia } from '@/lib/dominio'
import { descargarIcs, type EventoIcs } from '@/lib/exportar'
import AsyncBlock from '../AsyncBlock.vue'
import EmptyState from '../EmptyState.vue'
import EncuentroItem from './EncuentroItem.vue'

const props = defineProps<{ soloEntrenador?: boolean }>()
const { ejecutar, ui } = useAcciones()

const datos = useAsync(async () => {
  const [eq, ls] = await Promise.all([familia.misEquipos(), ligas.mis()])
  const mios = eq.filter((e) => (e.rol === 'entrenador') === !!props.soloEntrenador)
  const equipoIds = new Set(mios.map((e) => e.equipoId))
  const ligaIds = [...new Set(mios.map((e) => e.competicionId).filter(Boolean) as string[])].filter((id) => ls.some((l) => l.id === id))
  const encs = (await Promise.all(ligaIds.map((id) => ligas.encuentros(id).catch(() => [] as Encuentro[]))))
    .flat().filter((e) => equipoIds.has(e.localEquipoId) || equipoIds.has(e.visitanteEquipoId))
  const entr: Entreno[] = (await apiEntr.mis().catch(() => [])).filter((e) => equipoIds.has(e.equipoId))
  const conv: Convocatoria[] = await apiEnc.convocatorias().catch(() => [])
  return { equipoIds, encs, entr, conv }
})

const hoy = new Date()
const mes = ref(new Date(hoy.getFullYear(), hoy.getMonth(), 1))
const dia = ref<string>(clave(hoy))
function clave(d: Date) { return `${d.getFullYear()}-${d.getMonth() + 1}-${d.getDate()}` }

interface Ev { tipo: 'partido' | 'entreno'; fecha: Date; enc?: Encuentro; ent?: Entreno }
const eventos = computed<Ev[]>(() => {
  const d = datos.data.value
  if (!d) return []
  const l: Ev[] = []
  for (const e of d.encs) { const f = fechaEncuentro(e); if (f) l.push({ tipo: 'partido', fecha: f, enc: e }) }
  for (const e of d.entr) l.push({ tipo: 'entreno', fecha: new Date(e.fecha), ent: e })
  return l.sort((a, b) => a.fecha.getTime() - b.fecha.getTime())
})
const porDia = computed(() => { const m = new Map<string, Ev[]>(); for (const e of eventos.value) m.set(clave(e.fecha), [...(m.get(clave(e.fecha)) ?? []), e]); return m })
const celdas = computed(() => {
  const y = mes.value.getFullYear(), m = mes.value.getMonth()
  const primero = (new Date(y, m, 1).getDay() + 6) % 7
  const dias = new Date(y, m + 1, 0).getDate()
  return Array.from({ length: Math.ceil((primero + dias) / 7) * 7 }, (_, i) => { const n = i - primero + 1; return n < 1 || n > dias ? null : new Date(y, m, n) })
})
const titulo = computed(() => mes.value.toLocaleDateString(intlLocale(), { month: 'long', year: 'numeric' }))
const delDia = computed(() => porDia.value.get(dia.value) ?? [])
const proximos = computed(() => eventos.value.filter((e) => e.fecha >= new Date(hoy.getFullYear(), hoy.getMonth(), hoy.getDate())).slice(0, 6))
const mover = (n: number) => (mes.value = new Date(mes.value.getFullYear(), mes.value.getMonth() + n, 1))
const pendientes = computed(() => (datos.data.value?.conv ?? []).filter((c) => c.convocado && c.asiste == null && c.puedeResponder))
const dia2 = (e: Date) => e.toLocaleTimeString(intlLocale(), { hour: '2-digit', minute: '2-digit' })

async function responder(c: Convocatoria, asiste: boolean) {
  await ejecutar(async () => { await apiEnc.responderConvocatoria(c.encuentroId, c.jugadorId, asiste); ui.ok(asiste ? 'Asistencia confirmada' : 'Has indicado que no asistes'); await datos.recargar() })
}
function exportarIcs() {
  const l: EventoIcs[] = eventos.value.map((e) => e.tipo === 'partido'
    ? { uid: `partido-${e.enc!.encuentroId}`, inicio: e.fecha, duracionMin: 120, titulo: `${e.enc!.local} – ${e.enc!.visitante}`, lugar: [e.enc!.sede, e.enc!.pista].filter(Boolean).join(' · ') || null, descripcion: [e.enc!.categoria, `Jornada ${e.enc!.jornada}`].filter(Boolean).join(' · ') }
    : { uid: `entreno-${e.ent!.entrenoId}`, inicio: e.fecha, duracionMin: e.ent!.duracionMin ?? 60, titulo: `Entreno · ${e.ent!.equipo}`, lugar: e.ent!.lugar, descripcion: e.ent!.notas })
  if (!l.length) { ui.error('No hay eventos que exportar'); return }
  descargarIcs('ligaria-calendario', l)
  ui.ok('Calendario exportado: ábrelo para añadirlo a Google, Apple u Outlook')
}
void props
</script>

<template>
  <AsyncBlock :cargando="datos.cargando.value" :error="datos.error.value" :tiene="!!datos.data.value" @reintentar="datos.recargar">
    <div class="col gap-l">
      <div v-if="pendientes.length" class="avisos col">
        <strong>Convocatorias por responder</strong>
        <div v-for="c in pendientes" :key="c.encuentroId + c.jugadorId" class="row wrap">
          <div class="grow"><div class="strong">{{ c.nombreMostrado }}</div><div class="small sub">{{ c.equipo }}</div></div>
          <button class="btn s" @click="responder(c, true)"><Check :size="16" /> Asisto</button>
          <button class="btn danger s" @click="responder(c, false)"><X :size="16" /> No asisto</button>
        </div>
      </div>

      <div class="cal-layout">
        <div class="card">
          <div class="row" style="margin-bottom: 12px">
            <button class="btn icon" @click="mover(-1)"><ChevronLeft :size="20" /></button>
            <strong class="grow center" style="text-transform: capitalize; font-size: 17px">{{ titulo }}</strong>
            <button class="btn icon" @click="mover(1)"><ChevronRight :size="20" /></button>
            <button class="btn outline s" title="Descargar .ics para tu calendario" style="margin-left: 8px" @click="exportarIcs"><Download :size="16" /> .ics</button>
          </div>
          <div class="cal-grid small muted center" style="margin-bottom: 6px"><span v-for="d in ['L','M','X','J','V','S','D']" :key="d">{{ d }}</span></div>
          <div class="cal-grid">
            <template v-for="(c, i) in celdas" :key="i">
              <span v-if="!c" />
              <button v-else class="cal-dia" :class="{ hoy: clave(c) === clave(hoy), sel: clave(c) === dia }" @click="dia = clave(c)">
                {{ c.getDate() }}
                <span class="puntos"><i v-for="(e, k) in (porDia.get(clave(c)) ?? []).slice(0, 3)" :key="k" :class="e.tipo" /></span>
              </button>
            </template>
          </div>
          <div class="row small sub" style="margin-top: 12px; gap: 16px"><span class="row gap-s"><i class="leyenda partido" /> Partido</span><span class="row gap-s"><i class="leyenda entreno" /> Entreno</span></div>
        </div>

        <div class="col">
          <h3 style="text-transform: capitalize">{{ delDia.length ? fmtDia(delDia[0].fecha) : 'Sin eventos este día' }}</h3>
          <div v-if="delDia.length" class="card flat list">
            <template v-for="(e, i) in delDia" :key="i">
              <EncuentroItem v-if="e.tipo === 'partido'" :e="e.enc!" :mios="datos.data.value!.equipoIds" />
              <div v-else class="list-item"><span class="avatar menta"><Dumbbell :size="19" /></span>
                <div class="grow"><div class="strong">Entreno · {{ e.ent!.equipo }}</div><div class="small sub">{{ dia2(e.fecha) }}<template v-if="e.ent!.duracionMin"> · {{ e.ent!.duracionMin }} min</template><template v-if="e.ent!.lugar"> · {{ e.ent!.lugar }}</template></div><div v-if="e.ent!.notas" class="small muted">{{ e.ent!.notas }}</div></div>
              </div>
            </template>
          </div>
          <template v-if="!delDia.length"><div class="sub">Pulsa otro día del calendario para ver sus partidos y entrenos.</div></template>

          <h3 class="mt">Próximos eventos</h3>
          <EmptyState v-if="!proximos.length" texto="No hay eventos próximos"><template #icono><CalendarDays :size="40" /></template></EmptyState>
          <div v-else class="card flat list">
            <div v-for="(e, i) in proximos" :key="i" class="list-item click" @click="dia = clave(e.fecha); mes = new Date(e.fecha.getFullYear(), e.fecha.getMonth(), 1)">
              <span class="avatar" :class="{ menta: e.tipo === 'entreno' }"><Swords v-if="e.tipo === 'partido'" :size="19" /><Dumbbell v-else :size="19" /></span>
              <div class="grow"><div class="strong ellipsis">{{ e.tipo === 'partido' ? `${e.enc!.local} – ${e.enc!.visitante}` : `Entreno · ${e.ent!.equipo}` }}</div>
                <div class="small sub" style="text-transform: capitalize">{{ fmtDia(e.fecha) }}<template v-if="e.tipo === 'entreno' || e.enc!.fecha"> · {{ dia2(e.fecha) }}</template></div></div>
            </div>
          </div>
        </div>
      </div>
    </div>
  </AsyncBlock>
</template>

<style scoped>
.cal-layout { display: grid; grid-template-columns: minmax(300px, 380px) 1fr; gap: 20px; align-items: start; }
@media (max-width: 860px) { .cal-layout { grid-template-columns: 1fr; } }
.cal-grid { display: grid; grid-template-columns: repeat(7, 1fr); gap: 4px; }
.cal-dia { aspect-ratio: 1; border-radius: 12px; border: 1px solid transparent; background: transparent; color: var(--texto-2); font-weight: 700; display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 3px; transition: .15s; }
.cal-dia:hover { background: var(--cristal-2); }
.cal-dia.hoy { border-color: rgba(37, 99, 235, .5); color: var(--texto); }
.cal-dia.sel { background: var(--lima); color: var(--sobre-lima); }
.puntos { display: flex; gap: 3px; height: 6px; }
.puntos i, .leyenda { width: 6px; height: 6px; border-radius: 50%; display: inline-block; background: var(--lima); }
.puntos i.entreno, .leyenda.entreno { background: var(--menta); }
.cal-dia.sel .puntos i { background: var(--sobre-lima); }
</style>
