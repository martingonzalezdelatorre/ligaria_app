<script setup lang="ts">
import { computed, reactive, ref } from 'vue'
import { Plus, Search, UserPlus, Mail, Trash2, ShieldCheck, ShieldAlert, Users, FileUp, Download } from 'lucide-vue-next'
import { cuenta, org } from '@/api'
import type { JugadorLite, TutorJugador } from '@/api/types'
import { useAsync } from '@/composables/useAsync'
import { useAcciones } from '@/composables/useAcciones'
import { descargarCsv } from '@/lib/exportar'
import { categoriaPorEdad, edadDeportiva, fmtFecha, iniciales, PARENTESCOS } from '@/lib/dominio'
import AsyncBlock from '@/components/AsyncBlock.vue'
import AppModal from '@/components/AppModal.vue'
import ImportarJugadoresModal from './ImportarJugadoresModal.vue'
import EmptyState from '@/components/EmptyState.vue'

const props = defineProps<{ orgId: string }>()
const emit = defineEmits<{ cambio: [] }>()
const { ejecutar, ocupado, ui } = useAcciones()
const datos = useAsync(async () => {
  const jugadores = await org.jugadores(props.orgId)
  const [tut, cons] = await Promise.all([org.tutoresDe(jugadores.map((j) => j.id)).catch(() => []), cuenta.consentimientos(props.orgId).catch(() => [])])
  const tutores = new Map<string, TutorJugador[]>()
  for (const t of tut) tutores.set(t.jugadorId, [...(tutores.get(t.jugadorId) ?? []), t])
  return { jugadores, tutores, cons: new Map(cons.map((c) => [c.jugadorId, c])) }
})
const filtro = ref('')
const lista = computed(() => (datos.data.value?.jugadores ?? []).filter((j) => `${j.nombre} ${j.apellidos}`.toLowerCase().includes(filtro.value.toLowerCase())).sort((a, b) => a.nombre.localeCompare(b.nombre)))
const abierto = ref<string | null>(null)

const nuevo = reactive({ abierto: false, nombre: '', apellidos: '', nacimiento: '', tutores: [] as { nombre: string; parentesco: string; email: string; telefono: string }[] })
const esMenor = computed(() => !!nuevo.nacimiento && edadDeportiva(nuevo.nacimiento) < 18)
function abrirNuevo() { Object.assign(nuevo, { abierto: true, nombre: '', apellidos: '', nacimiento: '', tutores: [] }) }
function addTutor() { if (nuevo.tutores.length < 2) nuevo.tutores.push({ nombre: '', parentesco: PARENTESCOS[0], email: '', telefono: '' }) }
async function crear() {
  if (!nuevo.nombre.trim() || !nuevo.nacimiento) return ui.avisar('Indica nombre y fecha de nacimiento.', 'error')
  const tutores = nuevo.tutores.filter((t) => t.email.trim())
  if (tutores.some((t) => !t.nombre.trim() || !/^\S+@\S+\.\S+$/.test(t.email))) return ui.avisar('Revisa los datos de los tutores.', 'error')
  await ejecutar(async () => {
    tutores.length ? await org.crearJugadorConTutores(props.orgId, nuevo.nombre.trim(), nuevo.apellidos.trim(), nuevo.nacimiento, tutores) : await org.crearJugador(props.orgId, nuevo.nombre.trim(), nuevo.apellidos.trim(), nuevo.nacimiento)
    ui.ok('Jugador creado'); nuevo.abierto = false; await datos.recargar(); emit('cambio')
  })
}

const tut = reactive({ abierto: false, jugador: null as JugadorLite | null, nombre: '', parentesco: PARENTESCOS[0], email: '', telefono: '' })
function abrirTutor(j: JugadorLite) { Object.assign(tut, { abierto: true, jugador: j, nombre: '', parentesco: PARENTESCOS[0], email: '', telefono: '' }) }
async function guardarTutor() {
  if (!tut.nombre.trim() || !/^\S+@\S+\.\S+$/.test(tut.email)) return ui.avisar('Indica nombre y un correo válido.', 'error')
  await ejecutar(async () => { await org.anadirTutor(tut.jugador!.id, { nombre: tut.nombre.trim(), parentesco: tut.parentesco, email: tut.email.trim(), telefono: tut.telefono.trim() }); ui.ok('Invitación enviada al tutor'); tut.abierto = false; await datos.recargar() })
}
const importar = ref(false)
function exportar() {
  descargarCsv('jugadores', ['Nombre', 'Apellidos', 'Fecha de nacimiento', 'Categoría'],
    lista.value.map((j) => [j.nombre, j.apellidos, j.fechaNacimiento ?? '', j.fechaNacimiento ? categoriaPorEdad(j.fechaNacimiento) : '']))
}
const fam = reactive({ abierto: false, emails: '' })
async function invitarFamilias() {
  const emails = [...new Set(fam.emails.split(/[\s,;]+/).filter(Boolean))]
  if (!emails.length) return
  await ejecutar(async () => { await org.invitacionesFamilia(props.orgId, emails); ui.ok(`${emails.length} invitación(es) enviada(s)`); fam.abierto = false; fam.emails = '' })
}
void Trash2
</script>

<template>
  <div class="col">
    <div class="row wrap">
      <h2 class="grow">Jugadores y tutores</h2>
      <button class="btn outline s" @click="importar = true"><FileUp :size="16" /> Importar</button>
      <button class="btn outline s" :disabled="!lista.length" @click="exportar"><Download :size="16" /> Exportar</button>
      <button class="btn outline s" @click="fam.abierto = true"><Mail :size="16" /> Invitar familias</button>
      <button class="btn s" @click="abrirNuevo"><Plus :size="17" /> Nuevo jugador</button>
    </div>
    <div style="position: relative"><Search :size="18" class="muted" style="position: absolute; left: 16px; top: 15px" /><input v-model="filtro" class="input" placeholder="Buscar jugador…" style="padding-left: 44px" /></div>
    <AsyncBlock :cargando="datos.cargando.value" :error="datos.error.value" :tiene="!!datos.data.value" @reintentar="datos.recargar">
      <EmptyState v-if="!lista.length" :texto="filtro ? 'Sin resultados' : 'Aún no hay jugadores'" detalle="Da de alta a tus jugadores y vincula a sus tutores para que sigan sus ligas."><template #icono><Users :size="40" /></template></EmptyState>
      <div v-else class="card flat list">
        <div v-for="j in lista" :key="j.id">
          <div class="list-item click" @click="abierto = abierto === j.id ? null : j.id">
            <span class="avatar">{{ iniciales(`${j.nombre} ${j.apellidos}`) }}</span>
            <div class="grow"><div class="strong">{{ j.nombre }} {{ j.apellidos }}</div><div class="small muted">{{ j.fechaNacimiento ? `${categoriaPorEdad(j.fechaNacimiento)} · ${edadDeportiva(j.fechaNacimiento)} años` : 'Sin fecha de nacimiento' }}</div></div>
            <span v-if="datos.data.value!.cons.get(j.id)?.requerido" class="chip" :class="datos.data.value!.cons.get(j.id)!.estado === 'otorgado' ? 'menta' : 'naranja'">
              <component :is="datos.data.value!.cons.get(j.id)!.estado === 'otorgado' ? ShieldCheck : ShieldAlert" :size="13" />{{ datos.data.value!.cons.get(j.id)!.estado === 'otorgado' ? 'Consentimiento' : 'Falta consentimiento' }}</span>
            <span class="chip gris">{{ datos.data.value!.tutores.get(j.id)?.length ?? 0 }} tutor(es)</span>
          </div>
          <div v-if="abierto === j.id" class="col aparece" style="padding: 4px 16px 16px 70px">
            <div v-for="t in datos.data.value!.tutores.get(j.id) ?? []" :key="t.email" class="row small"><span class="strong">{{ t.nombre || t.email }}</span><span class="muted">{{ t.parentesco }} · {{ t.email }}</span><span v-if="t.estado === 'pendiente'" class="chip naranja">Invitación pendiente</span></div>
            <div v-if="!(datos.data.value!.tutores.get(j.id)?.length)" class="small muted">Sin tutores vinculados.</div>
            <div><button class="btn outline s" :disabled="(datos.data.value!.tutores.get(j.id)?.length ?? 0) >= 2" @click="abrirTutor(j)"><UserPlus :size="15" /> Añadir tutor</button> <span v-if="(datos.data.value!.tutores.get(j.id)?.length ?? 0) >= 2" class="hint">Máximo dos tutores.</span></div>
          </div>
        </div>
      </div>
    </AsyncBlock>
  </div>

  <ImportarJugadoresModal v-if="importar" :org-id="orgId" :existentes="datos.data.value?.jugadores ?? []" @cerrar="importar = false" @hecho="datos.recargar(); emit('cambio')" />
  <AppModal v-if="nuevo.abierto" titulo="Nuevo jugador" @cerrar="nuevo.abierto = false">
    <div class="form-grid"><div class="field"><label>Nombre</label><input v-model="nuevo.nombre" class="input" autofocus /></div><div class="field"><label>Apellidos</label><input v-model="nuevo.apellidos" class="input" /></div></div>
    <div class="field"><label>Fecha de nacimiento</label><input v-model="nuevo.nacimiento" class="input" type="date" /></div>
    <div v-if="esMenor" class="info small">Es menor de edad: añade a su madre, padre o tutor para que pueda seguir sus ligas (máx. 2).</div>
    <div v-for="(t, i) in nuevo.tutores" :key="i" class="card col" style="padding: 14px">
      <div class="row"><strong class="grow">Tutor {{ i + 1 }}</strong><button class="btn text s" @click="nuevo.tutores.splice(i, 1)">Quitar</button></div>
      <div class="form-grid"><div class="field"><label>Nombre</label><input v-model="t.nombre" class="input" /></div><div class="field"><label>Parentesco</label><select v-model="t.parentesco" class="select"><option v-for="p in PARENTESCOS" :key="p">{{ p }}</option></select></div></div>
      <div class="form-grid"><div class="field"><label>Correo</label><input v-model="t.email" class="input" type="email" /></div><div class="field"><label>Teléfono</label><input v-model="t.telefono" class="input" /></div></div>
    </div>
    <button v-if="nuevo.tutores.length < 2" class="btn outline s" style="align-self: flex-start" @click="addTutor"><UserPlus :size="15" /> Añadir tutor</button>
    <template #pie><button class="btn ghost" @click="nuevo.abierto = false">Cancelar</button><button class="btn" :disabled="ocupado" @click="crear">Crear jugador</button></template>
  </AppModal>
  <AppModal v-if="tut.abierto" :titulo="`Añadir tutor de ${tut.jugador?.nombre}`" @cerrar="tut.abierto = false">
    <div class="form-grid"><div class="field"><label>Nombre</label><input v-model="tut.nombre" class="input" /></div><div class="field"><label>Parentesco</label><select v-model="tut.parentesco" class="select"><option v-for="p in PARENTESCOS" :key="p">{{ p }}</option></select></div></div>
    <div class="form-grid"><div class="field"><label>Correo</label><input v-model="tut.email" class="input" type="email" /></div><div class="field"><label>Teléfono</label><input v-model="tut.telefono" class="input" /></div></div>
    <template #pie><button class="btn ghost" @click="tut.abierto = false">Cancelar</button><button class="btn" :disabled="ocupado" @click="guardarTutor">Enviar invitación</button></template>
  </AppModal>
  <AppModal v-if="fam.abierto" titulo="Invitar familias" @cerrar="fam.abierto = false">
    <div class="field"><label>Correos de madres, padres y tutores</label><textarea v-model="fam.emails" class="textarea" placeholder="uno@correo.com, otro@correo.com" /><span class="hint">Recibirán un enlace para registrarse en tu escuela.</span></div>
    <template #pie><button class="btn ghost" @click="fam.abierto = false">Cancelar</button><button class="btn" :disabled="ocupado" @click="invitarFamilias">Enviar</button></template>
  </AppModal>
</template>
