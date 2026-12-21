<script setup lang="ts">
import { computed, onBeforeUnmount, onMounted, ref, watch } from 'vue'
import { api, type Excepcion, type Pista, type Reserva, type Turno } from '../api'
import Cabecera from '../components/Cabecera.vue'
import { enZona, lunesDe, reloj, sumar, texto } from '../fechas'

interface Bloque {
  pista: Pista
  fecha: string
  desde: number
  hasta: number
  turno?: Turno
  reserva?: Reserva
}
interface Columna { clave: string; titulo: string; bloques: Bloque[] }

const zona = ref('')
const pistas = ref<Pista[]>([])
const vista = ref<'dia' | 'semana'>('dia')
const fecha = ref('')
const pistaSemana = ref('')
const columnas = ref<Columna[] | null>(null)
const error = ref('')

const elegido = ref<Bloque | null>(null)
const dialogo = ref<HTMLDialogElement>()
const excepciones = ref<Excepcion[]>([])
const cliente = ref('')
const motivo = ref('')
const errorDialogo = ref('')
const ocupado = ref(false)
const confirmar = ref(false)

const dias = computed(() => (vista.value === 'dia' ? [fecha.value] : Array.from({ length: 7 }, (_, i) => sumar(lunesDe(fecha.value), i))))
const periodo = computed(() => {
  if (!fecha.value) return ''
  if (vista.value === 'dia') return texto(fecha.value, { weekday: 'long', day: 'numeric', month: 'long' })
  return `${texto(dias.value[0], { day: 'numeric', month: 'short' })} – ${texto(dias.value[6], { day: 'numeric', month: 'short', year: 'numeric' })}`
})

// El calendario empieza y acaba en horas en punto, ajustado a lo que hay.
const todos = computed(() => columnas.value?.flatMap((c) => c.bloques) ?? [])
const abre = computed(() => (todos.value.length ? Math.floor(Math.min(...todos.value.map((b) => b.desde)) / 60) * 60 : 540))
const cierra = computed(() => (todos.value.length ? Math.ceil(Math.max(...todos.value.map((b) => b.hasta)) / 60) * 60 : 1380))
const horas = computed(() => Array.from({ length: (cierra.value - abre.value) / 60 }, (_, i) => abre.value + i * 60))
const alto = (minutos: number) => `${minutos * 0.8}px`

let pedido = 0
async function cargar() {
  if (!fecha.value) return
  const mio = ++pedido
  error.value = ''
  try {
    const desde = dias.value[0]
    // Un día de margen a cada lado cubre la diferencia horaria con UTC; luego se filtra por la fecha local.
    const reservas = await api.reservas(`${sumar(desde, -1)}T00:00:00Z`, `${sumar(desde, dias.value.length + 1)}T00:00:00Z`)
    const conFecha = reservas.map((r) => ({ r, ini: enZona(r.inicio, zona.value), fin: enZona(r.fin, zona.value) }))
    const visibles =
      vista.value === 'semana'
        ? pistas.value.filter((p) => p.id === pistaSemana.value)
        : pistas.value.filter((p) => p.activa || conFecha.some((x) => x.r.pistaId === p.id && x.ini.fecha === desde))
    const turnos = await Promise.all(visibles.map((p) => (p.activa ? api.turnos(p.id, desde, dias.value.length) : Promise.resolve([]))))
    if (mio !== pedido) return

    const bloques = (p: Pista, t: Turno[], dia: string): Bloque[] => [
      ...t
        .filter((x) => x.estado !== 'RESERVADA' && enZona(x.inicio, zona.value).fecha === dia)
        .map((x) => {
          const desde = enZona(x.inicio, zona.value).minutos
          return { pista: p, fecha: dia, desde, hasta: desde + (Date.parse(x.fin) - Date.parse(x.inicio)) / 60000, turno: x }
        }),
      ...conFecha
        .filter((x) => x.r.pistaId === p.id && x.ini.fecha === dia)
        .map((x) => ({ pista: p, fecha: dia, desde: x.ini.minutos, hasta: x.fin.minutos || 1440, reserva: x.r })),
    ]
    columnas.value =
      vista.value === 'dia'
        ? visibles.map((p, i) => ({ clave: p.id, titulo: p.nombre, bloques: bloques(p, turnos[i], desde) }))
        : visibles.flatMap((p) => dias.value.map((d) => ({ clave: d, titulo: texto(d, { weekday: 'short', day: 'numeric' }), bloques: bloques(p, turnos[0], d) })))
  } catch (e) {
    if (mio === pedido) error.value = (e as Error).message
  }
}

async function iniciar() {
  error.value = ''
  try {
    const [club, lista] = await Promise.all([api.miClub(), api.pistas()])
    zona.value = club.zonaHoraria
    pistas.value = lista
    pistaSemana.value = lista.find((p) => p.activa)?.id ?? lista[0]?.id ?? ''
    fecha.value = enZona(new Date(), zona.value).fecha
  } catch (e) {
    error.value = (e as Error).message
  }
}

const mover = (n: number) => (fecha.value = sumar(fecha.value, n * (vista.value === 'dia' ? 1 : 7)))
const hoy = () => (fecha.value = enZona(new Date(), zona.value).fecha)

const claseDe = (b: Bloque) => (b.reserva ? (b.reserva.origen === 'APP' ? 'app' : 'club') : b.turno!.estado === 'LIBRE' ? 'libre' : b.turno!.estado === 'PASADA' ? 'pasado' : 'cerrado')
const etiqueta = (b: Bloque) =>
  b.reserva ? (b.reserva.cliente ?? 'Sin nombre') : b.turno!.estado === 'LIBRE' ? `${b.turno!.precio} €` : b.turno!.estado === 'PASADA' ? '' : 'Cerrado'

/** Excepciones que cierran el turno elegido. */
const queCierran = computed(() => {
  const b = elegido.value
  if (!b?.turno || b.turno.estado !== 'NO_DISPONIBLE') return []
  return excepciones.value.filter((x) => !x.disponible && x.fecha === b.fecha && x.desde < reloj(b.hasta) && x.hasta > reloj(b.desde))
})

async function abrir(b: Bloque) {
  if (b.turno?.estado === 'PASADA') return
  elegido.value = b
  cliente.value = motivo.value = errorDialogo.value = ''
  confirmar.value = false
  excepciones.value = []
  dialogo.value!.showModal()
  if (b.turno?.estado === 'NO_DISPONIBLE') {
    try {
      excepciones.value = await api.excepciones(b.pista.id)
    } catch (e) {
      errorDialogo.value = (e as Error).message
    }
  }
}

async function accion(f: () => Promise<unknown>) {
  errorDialogo.value = ''
  ocupado.value = true
  try {
    await f()
    // Se recarga antes de cerrar para que no se pueda tocar un turno con datos antiguos.
    await cargar()
    dialogo.value!.close()
  } catch (e) {
    errorDialogo.value = (e as Error).message
    await cargar()
  } finally {
    ocupado.value = false
  }
}

const reservar = () => accion(() => api.reservar(elegido.value!.pista.id, elegido.value!.turno!.inicio, cliente.value.trim()))
const cancelar = () => accion(() => api.cancelarReserva(elegido.value!.reserva!.id))
const bloquear = () =>
  accion(() => {
    const b = elegido.value!
    return api.crearExcepcion(b.pista.id, { fecha: b.fecha, desde: reloj(b.desde), hasta: reloj(b.hasta), disponible: false, precioHora: null, motivo: motivo.value.trim() || null })
  })
const desbloquear = () =>
  accion(async () => {
    for (const x of queCierran.value) await api.borrarExcepcion(elegido.value!.pista.id, x.id)
  })

watch([fecha, vista, pistaSemana], () => {
  columnas.value = null
  cargar()
})

// Las reservas hechas desde la app aparecen solas.
let reloj60: number
const alVolver = () => document.visibilityState === 'visible' && cargar()
onMounted(() => {
  iniciar()
  reloj60 = window.setInterval(alVolver, 60_000)
  document.addEventListener('visibilitychange', alVolver)
})
onBeforeUnmount(() => {
  window.clearInterval(reloj60)
  document.removeEventListener('visibilitychange', alVolver)
})
</script>
<template>
  <Cabecera />
  <main class="pagina ancha col">
    <div class="encabezado">
      <div>
        <p class="sobre">Tu club</p>
        <h1>Reservas</h1>
        <p class="sub">Controla qué turnos están libres, reservados o cerrados.</p>
      </div>
      <div class="seg" role="group" aria-label="Vista">
        <button :class="{ on: vista === 'dia' }" :aria-pressed="vista === 'dia'" @click="vista = 'dia'">Día</button>
        <button :class="{ on: vista === 'semana' }" :aria-pressed="vista === 'semana'" @click="vista = 'semana'">Semana</button>
      </div>
    </div>
    <div v-if="fecha" class="card barra row wrap">
      <button class="btn ghost s" aria-label="Anterior" @click="mover(-1)">‹</button>
      <button class="btn ghost s" @click="hoy">Hoy</button>
      <button class="btn ghost s" aria-label="Siguiente" @click="mover(1)">›</button>
      <input v-model="fecha" class="input fecha" type="date" aria-label="Fecha" required />
      <select v-if="vista === 'semana'" v-model="pistaSemana" class="select pista" aria-label="Pista">
        <option v-for="p in pistas" :key="p.id" :value="p.id">{{ p.nombre }}</option>
      </select>
      <span class="strong periodo">{{ periodo }}</span>
      <span class="spacer" />
      <button class="btn text s" @click="cargar">Actualizar</button>
    </div>
    <p v-if="error" class="error-text" role="alert">{{ error }}</p>
    <p v-if="!columnas && !error" class="muted">Cargando…</p>
    <div v-else-if="columnas && !columnas.length" class="vacio">
      <h3>No hay pistas publicadas</h3>
      <p>Publica una pista con sus horarios para ver aquí su calendario.</p>
      <RouterLink to="/pistas" class="btn mt-s">Ir a Pistas</RouterLink>
    </div>
    <div v-else-if="columnas" class="card desplaza">
      <div class="calendario">
        <div class="horas">
          <div class="titulo" />
          <div v-for="h in horas" :key="h" class="hora" :style="{ height: alto(60) }">{{ reloj(h) }}</div>
        </div>
        <div v-for="c in columnas" :key="c.clave" class="columna">
          <div class="titulo ellipsis">{{ c.titulo }}</div>
          <div class="cuerpo" :style="{ height: alto(cierra - abre) }">
            <button
              v-for="b in c.bloques"
              :key="b.desde + (b.reserva?.id ?? '')"
              type="button"
              class="bloque"
              :class="claseDe(b)"
              :style="{ top: alto(b.desde - abre), height: alto(b.hasta - b.desde) }"
              :disabled="b.turno?.estado === 'PASADA'"
              :aria-label="`${b.pista.nombre}, ${texto(b.fecha, { day: 'numeric', month: 'long' })}, ${reloj(b.desde)}: ${etiqueta(b) || 'pasado'}`"
              @click="abrir(b)"
            >
              <span class="small">{{ reloj(b.desde) }}</span>
              <span class="strong ellipsis">{{ etiqueta(b) }}</span>
            </button>
          </div>
        </div>
      </div>
    </div>
    <p class="row wrap small muted leyenda">
      <span><i class="libre" /> Libre</span><span><i class="app" /> Desde la app</span><span><i class="club" /> Apuntada por el club</span><span><i class="cerrado" /> Cerrado</span>
    </p>

    <dialog ref="dialogo" class="dialogo" @close="elegido = null">
      <div v-if="elegido" class="col">
        <div>
          <h2>{{ elegido.pista.nombre }}</h2>
          <p class="sub mt-s">{{ texto(elegido.fecha, { weekday: 'long', day: 'numeric', month: 'long' }) }}, {{ reloj(elegido.desde) }}–{{ reloj(elegido.hasta) }}</p>
        </div>

        <template v-if="elegido.reserva">
          <p><span class="strong">{{ elegido.reserva.cliente }}</span> · {{ elegido.reserva.precio }} € · {{ elegido.reserva.origen === 'APP' ? 'desde la app' : 'apuntada por el club' }}</p>
          <button v-if="!confirmar" class="btn danger" @click="confirmar = true">Cancelar reserva</button>
          <template v-else>
            <p class="sub">{{ elegido.reserva.origen === 'APP' ? 'Se avisará al jugador.' : 'El turno volverá a quedar libre.' }}</p>
            <button class="btn danger" :disabled="ocupado" @click="cancelar">Sí, cancelar la reserva</button>
          </template>
        </template>

        <template v-else-if="elegido.turno?.estado === 'LIBRE'">
          <form class="col" @submit.prevent="reservar">
            <div class="field">
              <label for="r-cliente">Reservar a nombre de</label>
              <input id="r-cliente" v-model="cliente" class="input" maxlength="120" required />
            </div>
            <button class="btn" :disabled="ocupado">Reservar · {{ elegido.turno.precio }} €</button>
          </form>
          <hr class="divider" />
          <div class="field">
            <label for="r-motivo">Motivo del bloqueo (opcional)</label>
            <input id="r-motivo" v-model="motivo" class="input" maxlength="120" />
          </div>
          <button class="btn ghost" :disabled="ocupado" @click="bloquear">Bloquear este turno</button>
        </template>

        <template v-else>
          <template v-if="queCierran.length">
            <p v-for="x in queCierran" :key="x.id" class="sub">
              Excepción de {{ x.desde }} a {{ x.hasta }}{{ x.motivo ? `: ${x.motivo}` : '' }}. Al desbloquear se quita entera.
            </p>
            <button class="btn outline" :disabled="ocupado" @click="desbloquear">Desbloquear</button>
          </template>
          <p v-else class="sub">Cerrado por el horario semanal. Se cambia en <RouterLink :to="`/pistas/${elegido.pista.id}?ver=horarios`">los horarios de la pista</RouterLink>.</p>
        </template>

        <p v-if="errorDialogo" class="error-text" role="alert">{{ errorDialogo }}</p>
        <button class="btn text" @click="dialogo?.close()">Cerrar</button>
      </div>
    </dialog>
  </main>
</template>
<style scoped>
.ancha { max-width: 1200px; }
.barra { padding: 10px 14px; gap: 8px; }
.fecha, .pista { width: auto; min-height: 40px; padding: 6px 12px; }
.periodo { margin-left: 6px; font-size: 15px; }
.periodo::first-letter { text-transform: uppercase; }
.desplaza { overflow-x: auto; padding: 12px; }
.calendario { display: flex; gap: 6px; }
.horas { width: 46px; flex: none; }
.hora { font-size: 11.5px; font-weight: 700; color: var(--texto-3); border-top: 1px solid var(--borde); }
.columna { flex: 1; min-width: 104px; }
.titulo { height: 34px; text-align: center; font-weight: 800; font-size: 13px; color: var(--texto-2); }
.cuerpo { position: relative; background: #f6f8f7; border-radius: 12px; }
.bloque { position: absolute; left: 0; right: 0; display: flex; flex-direction: column; align-items: center; justify-content: center; overflow: hidden; padding: 0 4px; border-radius: 11px; border: 2px solid var(--superficie); font-size: 12.5px; line-height: 1.25; transition: filter .15s, transform .15s; }
.bloque:hover:not(:disabled) { filter: brightness(.95); transform: scale(1.015); z-index: 1; }
.bloque:disabled { cursor: default; }
.libre { background: rgba(15, 92, 66, 0.13); color: var(--lima); }
.app { background: rgba(46, 139, 103, 0.55); }
.club { background: rgba(240, 104, 58, 0.5); }
.cerrado { background: rgba(214, 69, 69, 0.24); }
.pasado { background: transparent; color: var(--texto-3); border-style: dashed; border-color: var(--borde); }
.leyenda i { display: inline-block; width: 12px; height: 12px; border-radius: 4px; margin-right: 6px; vertical-align: -1px; }
.dialogo { width: min(92vw, 380px); padding: 20px; color: var(--texto); background: var(--superficie); border: 1px solid var(--borde-fuerte); border-radius: var(--radio); }
.dialogo::backdrop { background: rgba(0, 0, 0, 0.6); }
</style>
