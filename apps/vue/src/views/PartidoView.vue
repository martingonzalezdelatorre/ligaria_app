<script setup lang="ts">
import { computed, ref } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { ArrowLeft, CalendarClock, ClipboardEdit, MapPin, Check, Users } from 'lucide-vue-next'
import { encuentros, ligas } from '@/api'
import { useAsync } from '@/composables/useAsync'
import { useAcciones } from '@/composables/useAcciones'
import { useAuth } from '@/stores/auth'
import { ETQ_ESTADO_ENCUENTRO, aInputFechaHora, confirmado, etiquetaJornada, fechaEncuentro, fmtFecha, tieneMarcador } from '@/lib/dominio'
import AsyncBlock from '@/components/AsyncBlock.vue'
import AppModal from '@/components/AppModal.vue'
import ResultadoModal from '@/components/liga/ResultadoModal.vue'
import ConvocatoriaPanel from '@/components/liga/ConvocatoriaPanel.vue'

const props = defineProps<{ encuentroId: string }>()
const route = useRoute(), router = useRouter(), auth = useAuth()
const { ejecutar, ocupado, ui } = useAcciones()
const ligaId = computed(() => route.query.liga as string)

const datos = useAsync(async () => {
  const [encs, detalle] = await Promise.all([ligas.encuentros(ligaId.value), encuentros.detalle(props.encuentroId)])
  const e = encs.find((x) => x.encuentroId === props.encuentroId)
  if (!e) throw new Error('No se encontró el partido.')
  return { e, detalle }
})
const e = computed(() => datos.data.value?.e)
const puedeGestionar = computed(() => auth.pertenencias.some((p) => p.rol === 'ENTRENADOR' || p.rol === 'ORGANIZADOR_LIGAS' || p.rol === 'ADMINISTRADOR' || p.rol === 'ADMIN_ESCUELAS'))
const resultado = ref(false)
const prog = ref(false)
const form = ref({ fecha: '', sede: '', pista: '' })
function abrirProg() { form.value = { fecha: e.value?.fecha ? aInputFechaHora(e.value.fecha) : '', sede: e.value?.sede ?? '', pista: e.value?.pista ?? '' }; prog.value = true }
async function guardarProg() {
  await ejecutar(async () => { await encuentros.programar(props.encuentroId, form.value.fecha ? new Date(form.value.fecha) : null, form.value.sede.trim() || null, form.value.pista.trim() || null); ui.ok('Programación guardada'); prog.value = false; await datos.recargar() })
}
async function cambiarEstado(estado: string) {
  await ejecutar(async () => { await encuentros.estado(props.encuentroId, estado); ui.ok('Estado actualizado'); await datos.recargar() })
}
const ganaLocal = computed(() => !!e.value && tieneMarcador(e.value) && e.value.partidosLocal! > e.value.partidosVisitante!)
const ganaVis = computed(() => !!e.value && tieneMarcador(e.value) && e.value.partidosVisitante! > e.value.partidosLocal!)
</script>

<template>
  <div class="pagina" style="padding-top: 22px">
    <button class="volver" @click="router.back()"><ArrowLeft :size="18" /> Volver</button>
    <AsyncBlock :cargando="datos.cargando.value" :error="datos.error.value" :tiene="!!datos.data.value" @reintentar="datos.recargar">
      <div v-if="e" class="col gap-l">
        <div class="card" style="padding: 28px">
          <div class="row wrap" style="margin-bottom: 18px"><span class="chip">{{ etiquetaJornada(e) }}</span><span v-if="e.categoria" class="chip gris">{{ e.categoria }}</span>
            <span class="chip" :class="confirmado(e) ? 'menta' : 'gris'">{{ e.incomparecencia ? 'No presentado' : ETQ_ESTADO_ENCUENTRO[e.estado] ?? e.estado }}</span></div>
          <div class="marcador-grande">
            <div class="eq" :class="{ gana: ganaLocal }">{{ e.local }}</div>
            <div class="res"><template v-if="tieneMarcador(e)">{{ e.partidosLocal }} <span class="muted">–</span> {{ e.partidosVisitante }}</template><span v-else class="vs">VS</span></div>
            <div class="eq" :class="{ gana: ganaVis }" style="text-align: right">{{ e.visitante }}</div>
          </div>
          <div class="row wrap sub" style="justify-content: center; margin-top: 18px; gap: 20px">
            <span class="row gap-s"><CalendarClock :size="17" />{{ fechaEncuentro(e) ? fmtFecha(fechaEncuentro(e), !!e.fecha) : 'Sin fecha' }}</span>
            <span v-if="e.sede || e.pista" class="row gap-s"><MapPin :size="17" />{{ [e.sede, e.pista].filter(Boolean).join(' · ') }}</span>
          </div>
          <div v-if="puedeGestionar" class="row wrap" style="justify-content: center; margin-top: 22px">
            <button class="btn s" @click="resultado = true"><ClipboardEdit :size="16" /> {{ confirmado(e) ? 'Corregir resultado' : 'Registrar resultado' }}</button>
            <button class="btn ghost s" @click="abrirProg"><CalendarClock :size="16" /> Programar</button>
            <button v-if="e.estado !== 'aplazado' && !confirmado(e)" class="btn ghost s" @click="cambiarEstado('aplazado')">Aplazar</button>
            <button v-if="e.estado !== 'suspendido' && !confirmado(e)" class="btn ghost s" @click="cambiarEstado('suspendido')">Suspender</button>
            <button v-if="e.estado === 'aplazado' || e.estado === 'suspendido'" class="btn ghost s" :disabled="ocupado" @click="cambiarEstado('programado')">Reprogramar</button>
          </div>
        </div>

        <section v-if="datos.data.value!.detalle.partidos.length">
          <h2 style="margin-bottom: 12px">Partidos</h2>
          <div class="card flat list">
            <div v-for="p in datos.data.value!.detalle.partidos" :key="p.orden" class="list-item" style="flex-wrap: wrap">
              <span class="avatar">{{ p.orden }}</span>
              <div class="grow" style="min-width: 220px">
                <div class="small muted">{{ p.tipo === 'dobles' ? 'Dobles' : 'Individual' }}</div>
                <div class="strong">{{ p.jugadores.filter((j) => j.lado === 'local').map((j) => j.nombreMostrado).join(' / ') || '—' }}</div>
                <div class="sub">{{ p.jugadores.filter((j) => j.lado === 'visitante').map((j) => j.nombreMostrado).join(' / ') || '—' }}</div>
              </div>
              <div class="row" style="gap: 8px"><span v-for="(s, i) in p.sets" :key="i" class="chip" :class="s[0] > s[1] ? '' : 'gris'" style="font-size: 14px">{{ s[0] }}–{{ s[1] }}</span></div>
            </div>
          </div>
        </section>

        <section>
          <h2 class="row" style="margin-bottom: 12px"><Users :size="22" /> Convocatoria</h2>
          <ConvocatoriaPanel :encuentro="e" />
        </section>
      </div>
    </AsyncBlock>

    <ResultadoModal v-if="resultado && e" :encuentro="e" :detalle="datos.data.value!.detalle" @cerrar="resultado = false" @guardado="datos.recargar" />
    <AppModal v-if="prog" titulo="Programar partido" @cerrar="prog = false">
      <div class="field"><label>Fecha y hora</label><input v-model="form.fecha" class="input" type="datetime-local" /></div>
      <div class="form-grid"><div class="field"><label>Sede</label><input v-model="form.sede" class="input" /></div><div class="field"><label>Pista</label><input v-model="form.pista" class="input" /></div></div>
      <template #pie><button class="btn ghost" @click="prog = false">Cancelar</button><button class="btn" :disabled="ocupado" @click="guardarProg"><Check :size="16" /> Guardar</button></template>
    </AppModal>
  </div>
</template>

<style scoped>
.marcador-grande { display: grid; grid-template-columns: 1fr auto 1fr; align-items: center; gap: 18px; }
.eq { font-size: clamp(17px, 2.6vw, 26px); font-weight: 800; color: var(--texto-2); letter-spacing: -.03em; }
.eq.gana { color: var(--texto); }
.res { font-size: clamp(36px, 6vw, 62px); font-weight: 900; letter-spacing: -.05em; color: var(--lima); font-variant-numeric: tabular-nums; }
.vs { color: var(--texto-3); font-size: 22px; }
</style>
