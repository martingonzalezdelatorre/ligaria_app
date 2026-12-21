<script setup lang="ts">
import { computed, reactive, ref } from 'vue'
import { Building2, CreditCard, Plus, Trophy } from 'lucide-vue-next'
import { admin, ligas, suscripciones } from '@/api'
import type { PagoSuscripcion, SuscripcionAdmin } from '@/api/types'
import { ETQ_ESTADO_SUSC, ETQ_PLAN, fechaCorta, resumenSuscripcion } from '@/lib/suscripcion'
import { useAsync } from '@/composables/useAsync'
import { useAcciones } from '@/composables/useAcciones'
import { ETQ_ESTADO_LIGA, ETQ_TIPO_ORG, nombreDeporte } from '@/lib/dominio'
import PillTabs from '@/components/PillTabs.vue'
import AsyncBlock from '@/components/AsyncBlock.vue'
import AppModal from '@/components/AppModal.vue'
import EmptyState from '@/components/EmptyState.vue'
import type { Area } from '@/stores/auth'
defineProps<{ area: Area }>()
const { ejecutar, ocupado, ui } = useAcciones()
const tab = ref('orgs')
const orgs = useAsync(() => admin.organizaciones())
const lg = useAsync(() => ligas.mis())
// Plan y estado de cada organización; si no cargan, las tarjetas se ven igual, sin ellos.
const susc = useAsync(() => suscripciones.resumen().catch(() => undefined))
const porOrg = computed(() => new Map((susc.data.value?.organizaciones ?? []).map((s) => [s.organizacionId, s])))
const g = reactive({ abierto: false, org: null as SuscripcionAdmin | null, modo: 'pago' as 'pago' | 'plan', plan: 'MENSUAL', importe: '', meses: '', referencia: '', hasta: '', nota: '' })
const pagos = ref<PagoSuscripcion[] | null>(null)
const planes = computed(() => (g.modo === 'pago' ? ['MENSUAL', 'ANUAL', 'FUNDADOR'] : ['EXENTO', 'PRUEBA', 'MENSUAL', 'ANUAL', 'FUNDADOR']))
function abrirSusc(s: SuscripcionAdmin) {
  Object.assign(g, { abierto: true, org: s, modo: 'pago', plan: s.plan === 'PRUEBA' || s.plan === 'EXENTO' ? 'MENSUAL' : s.plan, importe: '', meses: '', referencia: '', hasta: '', nota: s.nota ?? '' })
  pagos.value = null
  suscripciones.pagos(s.organizacionId).then((l) => (pagos.value = l)).catch(() => (pagos.value = []))
}
function cambiarModo(m: 'pago' | 'plan') { g.modo = m; if (!planes.value.includes(g.plan)) g.plan = planes.value[0] }
async function guardarSusc() {
  const s = g.org
  if (!s) return
  await ejecutar(async () => {
    if (g.modo === 'pago') {
      const importe = g.importe.trim() === '' ? null : Number(g.importe.replace(',', '.'))
      const meses = g.meses.trim() === '' ? null : Number(g.meses)
      if ((importe !== null && Number.isNaN(importe)) || (meses !== null && !Number.isInteger(meses))) return ui.avisar('Importe o meses no válidos.', 'error')
      await suscripciones.registrarPago(s.organizacionId, { plan: g.plan, importe, referencia: g.referencia.trim() || null, meses })
      ui.ok('Pago registrado')
    } else {
      const fin = g.hasta ? new Date(g.hasta + 'T23:59:59').toISOString() : null
      await suscripciones.cambiar(s.organizacionId, { plan: g.plan, pruebaHasta: g.plan === 'PRUEBA' ? fin : null, suscripcionHasta: g.plan !== 'PRUEBA' && g.plan !== 'EXENTO' ? fin : null, nota: g.nota.trim() || null })
      ui.ok('Plan actualizado')
    }
    g.abierto = false
    await susc.recargar()
  })
}
const f = reactive({ abierto: false, nombre: '', tipo: 'ESCUELA', ciudad: '' })
async function crear() {
  if (!f.nombre.trim()) return ui.avisar('Indica el nombre.', 'error')
  await ejecutar(async () => { await admin.crearOrganizacion(f.nombre.trim(), f.tipo, f.ciudad.trim()); ui.ok('Organización creada'); f.abierto = false; f.nombre = ''; f.ciudad = ''; await Promise.all([orgs.recargar(), susc.recargar()]) })
}
</script>
<template>
  <div class="col gap-l">
    <PillTabs v-model="tab" :tabs="[{ id: 'orgs', titulo: 'Organizaciones' }, { id: 'ligas', titulo: 'Ligas' }]" />
    <template v-if="tab === 'orgs'">
      <div class="row"><h2 class="grow">Organizaciones</h2><button class="btn s" @click="f.abierto = true"><Plus :size="17" /> Nueva organización</button></div>
      <AsyncBlock :cargando="orgs.cargando.value" :error="orgs.error.value" :tiene="!!orgs.data.value" @reintentar="orgs.recargar">
        <EmptyState v-if="!orgs.data.value?.length" texto="Aún no hay organizaciones"><template #icono><Building2 :size="40" /></template></EmptyState>
        <div class="grid c2"><div v-for="o in orgs.data.value" :key="o.id" class="card col"><div class="row"><span class="avatar"><Building2 :size="19" /></span><div class="grow"><div class="strong" style="font-size: 17px">{{ o.nombre }}</div><div class="small muted">{{ o.ciudad || 'Sin ciudad' }}</div></div></div>
          <div class="row wrap"><span class="chip gris">{{ ETQ_TIPO_ORG[o.tipo] ?? o.tipo }}</span><span class="chip" :class="o.activa ? 'menta' : 'rojo'">{{ o.activa ? 'Activa' : 'Inactiva' }}</span><span class="chip gris">{{ o.administradores ?? 0 }} admin.</span></div>
          <div v-if="porOrg.get(o.id)" class="row wrap">
            <span class="chip" :class="porOrg.get(o.id)!.estado === 'CADUCADA' ? 'rojo' : 'menta'">{{ ETQ_ESTADO_SUSC[porOrg.get(o.id)!.estado] }}</span>
            <span class="small muted grow">{{ resumenSuscripcion(porOrg.get(o.id)!) }}</span>
            <button class="btn ghost s" @click="abrirSusc(porOrg.get(o.id)!)"><CreditCard :size="16" /> Suscripción</button>
          </div></div></div>
      </AsyncBlock>
    </template>
    <AsyncBlock v-else :cargando="lg.cargando.value" :error="lg.error.value" :tiene="!!lg.data.value" @reintentar="lg.recargar">
      <EmptyState v-if="!lg.data.value?.length" texto="No hay ligas"><template #icono><Trophy :size="40" /></template></EmptyState>
      <div v-else class="card flat list"><RouterLink v-for="l in lg.data.value" :key="l.id" :to="{ name: 'liga', params: { ligaId: l.id } }" class="list-item click" style="color: inherit; text-decoration: none"><span class="avatar"><Trophy :size="19" /></span><div class="grow"><div class="strong">{{ l.nombre }}</div><div class="small muted">{{ nombreDeporte(l.deporte) }}</div></div><span class="chip gris">{{ ETQ_ESTADO_LIGA[l.estado] ?? l.estado }}</span></RouterLink></div>
    </AsyncBlock>
  </div>
  <AppModal v-if="g.abierto && g.org" :titulo="'Suscripción · ' + g.org.nombre" @cerrar="g.abierto = false">
    <div class="small muted">{{ ETQ_PLAN[g.org.plan] }} · {{ ETQ_ESTADO_SUSC[g.org.estado] }} · {{ resumenSuscripcion(g.org) }}<template v-if="susc.data.value"> · Fundadores: {{ susc.data.value.fundadoresUsados }}/{{ susc.data.value.cupoFundador }}</template></div>
    <PillTabs :model-value="g.modo" :tabs="[{ id: 'pago', titulo: 'Registrar pago' }, { id: 'plan', titulo: 'Cambiar plan' }]" @update:model-value="cambiarModo($event as 'pago' | 'plan')" />
    <div class="field"><label>Plan</label><select v-model="g.plan" class="select"><option v-for="p in planes" :key="p" :value="p">{{ ETQ_PLAN[p] }}</option></select></div>
    <template v-if="g.modo === 'pago'">
      <div class="field"><label>Importe en € (vacío = tarifa)</label><input v-model="g.importe" class="input" inputmode="decimal" /></div>
      <div class="field"><label>Meses (vacío = 12 en anual, 1 en el resto)</label><input v-model="g.meses" class="input" inputmode="numeric" /></div>
      <div class="field"><label>Referencia (factura, transferencia…)</label><input v-model="g.referencia" class="input" maxlength="120" /></div>
    </template>
    <template v-else>
      <div v-if="g.plan !== 'EXENTO'" class="field"><label>{{ g.plan === 'PRUEBA' ? 'Prueba hasta (vacío = 30 días desde hoy)' : 'Pagado hasta' }}</label><input v-model="g.hasta" type="date" class="input" /></div>
      <div class="field"><label>Nota interna de facturación</label><input v-model="g.nota" class="input" maxlength="500" /></div>
    </template>
    <div class="strong">Pagos registrados</div>
    <div v-if="pagos === null" class="small muted">Cargando…</div>
    <div v-else-if="!pagos.length" class="small muted">Todavía no hay pagos.</div>
    <template v-else><div v-for="p in pagos.slice(0, 8)" :key="p.id" class="small">{{ fechaCorta(p.fecha) }} · {{ ETQ_PLAN[p.plan] ?? p.plan }} · {{ p.importe.toFixed(2) }} € · hasta {{ fechaCorta(p.periodoHasta) }}<template v-if="p.referencia"> · {{ p.referencia }}</template></div></template>
    <template #pie><button class="btn ghost" @click="g.abierto = false">Cancelar</button><button class="btn" :disabled="ocupado" @click="guardarSusc">{{ g.modo === 'pago' ? 'Registrar pago' : 'Guardar plan' }}</button></template>
  </AppModal>
  <AppModal v-if="f.abierto" titulo="Nueva organización" @cerrar="f.abierto = false">
    <div class="field"><label>Nombre</label><input v-model="f.nombre" class="input" autofocus /></div>
    <div class="field"><label>Tipo</label><select v-model="f.tipo" class="select"><option v-for="(n, k) in ETQ_TIPO_ORG" :key="k" :value="k">{{ n }}</option></select></div>
    <div class="field"><label>Ciudad</label><input v-model="f.ciudad" class="input" /></div>
    <template #pie><button class="btn ghost" @click="f.abierto = false">Cancelar</button><button class="btn" :disabled="ocupado" @click="crear">Crear</button></template>
  </AppModal>
</template>
