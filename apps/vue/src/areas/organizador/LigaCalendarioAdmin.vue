<script setup lang="ts">
import { computed, reactive } from 'vue'
import { CalendarPlus, Swords } from 'lucide-vue-next'
import { ligas } from '@/api'
import type { Encuentro, Liga } from '@/api/types'
import { useAsync } from '@/composables/useAsync'
import { useAcciones } from '@/composables/useAcciones'
import { aInputFecha, confirmado, esEliminatoria } from '@/lib/dominio'
import CalendarioLiga from '@/components/liga/CalendarioLiga.vue'
import AsyncBlock from '@/components/AsyncBlock.vue'

const props = defineProps<{ liga: Liga; encuentros: Encuentro[] }>()
const emit = defineEmits<{ cambio: [] }>()
const { ejecutar, ocupado, ui } = useAcciones()
const f = reactive({ inicio: aInputFecha(props.liga.fechaInicio ?? new Date()), dias: 7, vueltas: 1, grupos: '' as string | number, individuales: 2, dobles: 1, clasifican: 2 })
const des = useAsync(() => ligas.descansos(props.liga.id).catch(() => []))
const pas = useAsync(() => ligas.pasanDirecto(props.liga.id).catch(() => []))
const hay = computed(() => props.encuentros.length > 0)
const elim = computed(() => props.liga.formato === 'ELIMINATORIA')
const mixto = computed(() => props.liga.formato === 'MIXTO')
const fasesLigaTerminada = computed(() => { const l = props.encuentros.filter((e) => !esEliminatoria(e)); return l.length > 0 && l.every(confirmado) })
const hayElim = computed(() => props.encuentros.some(esEliminatoria))
const puedeGenerar = computed(() => props.liga.estado === 'publicada' || (props.liga.estado === 'en_curso' && !hay.value))

async function generar() {
  await ejecutar(async () => {
    const n = elim.value
      ? await ligas.generarEliminatoria(props.liga.id, { inicio: f.inicio, individuales: f.individuales, dobles: f.dobles })
      : await ligas.generarCalendario(props.liga.id, { inicio: f.inicio, diasEntreJornadas: f.dias, vueltas: f.vueltas, grupos: mixto.value && f.grupos !== '' ? Number(f.grupos) : null, individuales: f.individuales, dobles: f.dobles })
    ui.ok(`Calendario generado (${n} encuentros)`); emit('cambio'); await Promise.all([des.recargar(), pas.recargar()])
  })
}
async function playoff() {
  await ejecutar(async () => { const n = await ligas.generarPlayoff(props.liga.id, { clasifican: f.clasifican, inicio: f.inicio, individuales: f.individuales, dobles: f.dobles }); ui.ok(`Fase final generada (${n} encuentros)`); emit('cambio') })
}
</script>
<template>
  <div class="col gap-l">
    <div v-if="!hay" class="card col">
      <div class="row"><span class="avatar"><CalendarPlus :size="19" /></span><div class="grow"><h3>Generar calendario</h3><p class="sub small">Se crearán los emparejamientos con los equipos aceptados. Tras generarlo, la liga pasará a «en curso».</p></div></div>
      <p v-if="liga.estado === 'borrador'" class="avisos small">Publica la liga y acepta las inscripciones antes de generar el calendario.</p>
      <div class="form-grid">
        <div class="field"><label>Fecha de inicio</label><input v-model="f.inicio" class="input" type="date" /></div>
        <div v-if="!elim" class="field"><label>Días entre jornadas</label><input v-model.number="f.dias" class="input" type="number" min="1" /></div>
        <div v-if="!elim" class="field"><label>Vueltas</label><select v-model.number="f.vueltas" class="select"><option :value="1">Solo ida</option><option :value="2">Ida y vuelta</option></select></div>
        <div v-if="mixto" class="field"><label>Nº de grupos</label><input v-model="f.grupos" class="input" type="number" min="1" placeholder="Automático" /></div>
        <div class="field"><label>Partidos individuales</label><input v-model.number="f.individuales" class="input" type="number" min="0" /></div>
        <div class="field"><label>Partidos de dobles</label><input v-model.number="f.dobles" class="input" type="number" min="0" /></div>
      </div>
      <button class="btn" style="align-self: flex-start" :disabled="ocupado || !puedeGenerar" @click="generar"><CalendarPlus :size="17" /> Generar calendario</button>
    </div>

    <div v-if="mixto && hay && !hayElim && fasesLigaTerminada" class="card col" style="border-color: rgba(37, 99, 235, .4)">
      <div class="row"><span class="avatar"><Swords :size="19" /></span><div class="grow"><h3>Fase final</h3><p class="sub small">La fase de liga ha terminado. Genera el cuadro eliminatorio con los mejores de cada grupo.</p></div></div>
      <div class="form-grid"><div class="field"><label>Clasifican por grupo</label><input v-model.number="f.clasifican" class="input" type="number" min="1" /></div></div>
      <button class="btn" style="align-self: flex-start" :disabled="ocupado" @click="playoff">Generar fase final</button>
    </div>

    <AsyncBlock :cargando="false" :error="null" :tiene="true">
      <CalendarioLiga v-if="hay" :encuentros="encuentros" :descansos="des.data.value" :pasan-directo="pas.data.value" />
    </AsyncBlock>
  </div>
</template>
