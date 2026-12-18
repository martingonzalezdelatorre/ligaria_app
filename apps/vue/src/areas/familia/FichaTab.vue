<script setup lang="ts">
import { computed, reactive, ref } from 'vue'
import { BadgeCheck, Download, Pencil, Plus, Trash2, ShieldCheck, ShieldAlert } from 'lucide-vue-next'
import { cuenta, familia } from '@/api'
import type { Ficha } from '@/api/types'
import { useAsync } from '@/composables/useAsync'
import { useAcciones } from '@/composables/useAcciones'
import { useAuth } from '@/stores/auth'
import { aInputFecha, categoriaPorEdad, edadDeportiva, fmtFecha, PARENTESCOS } from '@/lib/dominio'
import AsyncBlock from '@/components/AsyncBlock.vue'
import AppModal from '@/components/AppModal.vue'
import EmptyState from '@/components/EmptyState.vue'

const auth = useAuth()
const { ejecutar, ocupado, ui } = useAcciones()
const datos = useAsync(async () => {
  const [fichas, cons] = await Promise.all([familia.misFichas(), cuenta.consentimientos().catch(() => [])])
  return { fichas, cons: new Map(cons.map((c) => [c.jugadorId, c])) }
})
const orgsTutor = computed(() => auth.pertenencias.filter((p) => p.rol === 'TUTOR' && p.organizacionId))
const manos: Record<string, string> = { DIESTRO: 'Diestro', ZURDO: 'Zurdo', AMBIDIESTRO: 'Ambidiestro' }

const form = reactive({ abierto: false, id: '' as string, org: '', nombre: '', apellidos: '', nacimiento: '', parentesco: PARENTESCOS[0] })
function nuevo() { Object.assign(form, { abierto: true, id: '', org: orgsTutor.value[0]?.organizacionId ?? '', nombre: '', apellidos: '', nacimiento: '', parentesco: PARENTESCOS[0] }) }
function editar(f: Ficha) { Object.assign(form, { abierto: true, id: f.jugadorId, nombre: f.nombre, apellidos: f.apellidos ?? '', nacimiento: aInputFecha(f.fechaNacimiento) }) }
async function guardar() {
  if (!form.nombre.trim() || !form.nacimiento) return ui.avisar('Indica el nombre y la fecha de nacimiento.', 'error')
  await ejecutar(async () => {
    if (form.id) await familia.editarHijo(form.id, form.nombre.trim(), form.apellidos.trim(), form.nacimiento)
    else await familia.anadirHijo(form.org, form.nombre.trim(), form.apellidos.trim(), form.nacimiento, form.parentesco)
    ui.ok(form.id ? 'Datos actualizados' : 'Hijo/a añadido/a'); form.abierto = false; await datos.recargar()
  })
}
async function borrar(f: Ficha) {
  if (!(await ui.confirmar(`¿Eliminar a ${f.nombre}?`, { texto: 'Se eliminarán su ficha y sus datos de la escuela.', peligro: true, etiqueta: 'Eliminar' }))) return
  await ejecutar(async () => { await familia.borrarHijo(f.jugadorId); ui.ok('Ficha eliminada'); await datos.recargar() })
}
async function consentimiento(f: Ficha, dar: boolean) {
  await ejecutar(async () => { dar ? await cuenta.darConsentimiento(f.jugadorId) : await cuenta.retirarConsentimiento(f.jugadorId); ui.ok(dar ? 'Consentimiento otorgado' : 'Consentimiento retirado'); await datos.recargar() })
}
async function exportar(f: Ficha) {
  await ejecutar(async () => {
    const d = await cuenta.exportar(f.relacion === 'tutor' ? f.jugadorId : undefined)
    const blob = new Blob([typeof d === 'string' ? d : JSON.stringify(d, null, 2)], { type: 'application/json' })
    const a = document.createElement('a'); a.href = URL.createObjectURL(blob); a.download = `datos-${f.nombre}.json`; a.click(); URL.revokeObjectURL(a.href)
  })
}
const iniciales = (f: Ficha) => (f.nombre[0] + (f.apellidos?.[0] ?? '')).toUpperCase()
</script>

<template>
  <AsyncBlock :cargando="datos.cargando.value" :error="datos.error.value" :tiene="!!datos.data.value" @reintentar="datos.recargar">
    <div class="col gap-l">
      <div class="row"><h2 class="grow">Mis fichas</h2><button v-if="orgsTutor.length" class="btn s" @click="nuevo"><Plus :size="17" /> Añadir hijo/a</button></div>
      <EmptyState v-if="!datos.data.value?.fichas.length" texto="No tienes fichas todavía" detalle="Tu escuela creará tu ficha o la de tus hijos al darte de alta."><template #icono><BadgeCheck :size="40" /></template></EmptyState>
      <div class="grid c2">
        <div v-for="f in datos.data.value?.fichas" :key="f.jugadorId" class="card col">
          <div class="row"><span class="avatar" style="width: 52px; height: 52px; font-size: 17px">{{ iniciales(f) }}</span>
            <div class="grow"><div class="strong" style="font-size: 18px">{{ f.nombre }} {{ f.apellidos }}</div><div class="small sub">{{ f.organizacion }}</div></div>
            <span class="chip" :class="f.relacion === 'tutor' ? 'menta' : ''">{{ f.relacion === 'tutor' ? 'Hijo/a' : 'Yo' }}</span>
          </div>
          <div class="form-grid small">
            <div><div class="muted">Nacimiento</div><div class="strong">{{ fmtFecha(f.fechaNacimiento) }}</div></div>
            <div v-if="f.fechaNacimiento"><div class="muted">Categoría</div><div class="strong">{{ categoriaPorEdad(f.fechaNacimiento) }} · {{ edadDeportiva(f.fechaNacimiento) }} años</div></div>
            <div><div class="muted">Mano</div><div class="strong">{{ manos[f.manoDominante ?? ''] ?? '—' }}</div></div>
            <div><div class="muted">Nivel</div><div class="strong">{{ f.nivel || '—' }}</div></div>
          </div>
          <div v-if="datos.data.value?.cons.get(f.jugadorId)?.requerido" class="info row wrap">
            <component :is="datos.data.value.cons.get(f.jugadorId)!.estado === 'otorgado' ? ShieldCheck : ShieldAlert" :size="20" />
            <div class="grow small"><strong>Consentimiento de tratamiento de datos (menor de 14)</strong><div class="sub">{{ datos.data.value.cons.get(f.jugadorId)!.estado === 'otorgado' ? 'Otorgado' : 'Pendiente' }}</div></div>
            <button v-if="f.relacion === 'tutor' && datos.data.value.cons.get(f.jugadorId)!.estado !== 'otorgado'" class="btn s" :disabled="ocupado" @click="consentimiento(f, true)">Otorgar</button>
            <button v-else-if="f.relacion === 'tutor'" class="btn ghost s" :disabled="ocupado" @click="consentimiento(f, false)">Retirar</button>
          </div>
          <div class="row wrap">
            <button class="btn ghost s" @click="exportar(f)"><Download :size="15" /> Descargar mis datos</button>
            <span class="spacer" />
            <template v-if="f.relacion === 'tutor'">
              <button class="btn icon" aria-label="Editar" @click="editar(f)"><Pencil :size="17" /></button>
              <button class="btn icon danger" aria-label="Eliminar" @click="borrar(f)"><Trash2 :size="17" /></button>
            </template>
          </div>
        </div>
      </div>
    </div>
  </AsyncBlock>

  <AppModal v-if="form.abierto" :titulo="form.id ? 'Editar hijo/a' : 'Añadir hijo/a'" @cerrar="form.abierto = false">
    <div v-if="!form.id && orgsTutor.length > 1" class="field"><label>Escuela</label><select v-model="form.org" class="select"><option v-for="o in orgsTutor" :key="o.organizacionId!" :value="o.organizacionId!">{{ o.organizacion }}</option></select></div>
    <div class="form-grid"><div class="field"><label>Nombre</label><input v-model="form.nombre" class="input" /></div><div class="field"><label>Apellidos</label><input v-model="form.apellidos" class="input" /></div></div>
    <div class="field"><label>Fecha de nacimiento</label><input v-model="form.nacimiento" class="input" type="date" /></div>
    <div v-if="!form.id" class="field"><label>Parentesco</label><select v-model="form.parentesco" class="select"><option v-for="p in PARENTESCOS" :key="p">{{ p }}</option></select></div>
    <template #pie><button class="btn ghost" @click="form.abierto = false">Cancelar</button><button class="btn" :disabled="ocupado" @click="guardar">Guardar</button></template>
  </AppModal>
</template>
