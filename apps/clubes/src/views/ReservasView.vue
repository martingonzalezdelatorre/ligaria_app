<script setup lang="ts">
import { computed, nextTick, onBeforeUnmount, onMounted, ref, watch } from 'vue'
import { CalendarPlus, ChevronLeft, ChevronRight, RefreshCw } from 'lucide-vue-next'
import { api, deportes, type Pista, type Turno } from '../api'
import DialogoTurno from '../components/DialogoTurno.vue'
import { bloquesDe, reservasEntre } from '../lib/calendario'
import { cambios, cargarClub, filtroDeporte, nuevaReserva } from '../lib/estado'
import { enZona, lunesDe, reloj, sumar, texto } from '../fechas'
import { estadoDe, tonoDeporte, type Bloque } from '../tipos'

interface Columna { clave: string; titulo: string; sub?: string; tono?: string; hoy: boolean; fecha: string; pista: Pista; bloques: Bloque[] }

const zona = ref('')
const pistas = ref<Pista[]>([])
const vista = ref<'dia' | 'semana'>('dia')
const fecha = ref('')
const pistaSemana = ref('')
const columnas = ref<Columna[] | null>(null)
const error = ref('')
const elegido = ref<Bloque | null>(null)
const ahora = ref(0)
const visor = ref<HTMLElement>()
const hoyFecha = ref('')

// Selector de disciplina: solo aparece si el club tiene pistas de más de un deporte.
const deportesClub = computed(() => deportes.filter((d) => pistas.value.some((p) => p.deporte === d)))
const delDeporte = computed(() => pistas.value.filter((p) => !filtroDeporte.value || p.deporte === filtroDeporte.value))

const dias = computed(() => (vista.value === 'dia' ? [fecha.value] : Array.from({ length: 7 }, (_, i) => sumar(lunesDe(fecha.value), i))))
const periodo = computed(() => {
  if (!fecha.value) return ''
  if (vista.value === 'dia') return texto(fecha.value, { weekday: 'long', day: 'numeric', month: 'long' })
  return `${texto(dias.value[0], { day: 'numeric', month: 'short' })} – ${texto(dias.value[6], { day: 'numeric', month: 'short', year: 'numeric' })}`
})
// Resumen de lo que se ve: reservas, ocupación de los huecos abiertos e ingresos.
const resumen = computed(() => {
  let reservas = 0, ingresos = 0, ocupados = 0, abiertos = 0
  for (const b of todos.value) {
    const min = b.hasta - b.desde
    if (b.reserva) { reservas++; ingresos += b.reserva.precio; ocupados += min; abiertos += min }
    else if (b.turno && b.turno.estado !== 'NO_DISPONIBLE') abiertos += min
  }
  return { reservas, ingresos, ocupacion: abiertos ? Math.round((ocupados / abiertos) * 100) : 0 }
})
const euros = (n: number) => n.toLocaleString('es-ES', { maximumFractionDigits: 0 }) + ' €'
const esHoy = computed(() => fecha.value === hoyFecha.value)

const PX = 0.95
const todos = computed(() => columnas.value?.flatMap((c) => c.bloques) ?? [])
const abre = computed(() => (todos.value.length ? Math.floor(Math.min(...todos.value.map((b) => b.desde)) / 60) * 60 : 540))
const cierra = computed(() => (todos.value.length ? Math.ceil(Math.max(...todos.value.map((b) => b.hasta)) / 60) * 60 : 1380))
const horas = computed(() => Array.from({ length: (cierra.value - abre.value) / 60 }, (_, i) => abre.value + i * 60))
const alto = (min: number) => `${min * PX}px`
const hayAhora = computed(() => (vista.value === 'dia' ? esHoy.value : dias.value.includes(hoyFecha.value)) && ahora.value >= abre.value && ahora.value <= cierra.value)

let pedido = 0
async function cargar(inicial = false) {
  if (!fecha.value) return
  const mio = ++pedido
  error.value = ''
  ahora.value = enZona(new Date(), zona.value).minutos
  try {
    const desde = dias.value[0]
    const reservas = await reservasEntre(desde, dias.value.length, zona.value)
    const visibles =
      vista.value === 'semana'
        ? pistas.value.filter((p) => p.id === pistaSemana.value)
        : delDeporte.value.filter((p) => p.activa || reservas.some((x) => x.r.pistaId === p.id && x.ini.fecha === desde))
    const turnos = await Promise.all(visibles.map((p) => (p.activa ? api.turnos(p.id, desde, dias.value.length) : Promise.resolve([] as Turno[]))))
    if (mio !== pedido) return
    columnas.value =
      vista.value === 'dia'
        ? visibles.map((p, i) => ({ clave: p.id, titulo: p.nombre, sub: p.deporte, tono: tonoDeporte(p.deporte), hoy: false, fecha: desde, pista: p, bloques: bloquesDe(p, turnos[i], reservas, desde, zona.value) }))
        : visibles.flatMap((p) =>
            dias.value.map((d) => ({ clave: d, titulo: texto(d, { weekday: 'short' }), sub: texto(d, { day: 'numeric' }), tono: tonoDeporte(p.deporte), hoy: d === hoyFecha.value, fecha: d, pista: p, bloques: bloquesDe(p, turnos[0] ?? [], reservas, d, zona.value) })),
          )
    if (inicial) await irAhora()
  } catch (e) {
    if (mio === pedido) error.value = (e as Error).message
  }
}

/** Al abrir el día de hoy el calendario ya se ve por la hora actual, sin tener que desplazarse. */
async function irAhora() {
  await nextTick()
  if (visor.value && hayAhora.value) visor.value.scrollTop = Math.max(0, (ahora.value - abre.value - 60) * PX)
}

async function iniciar() {
  error.value = ''
  try {
    const [club, lista] = await Promise.all([cargarClub(), api.pistas()])
    zona.value = club.zonaHoraria
    pistas.value = lista
    if (filtroDeporte.value && !lista.some((p) => p.deporte === filtroDeporte.value)) filtroDeporte.value = null
    const base = lista.filter((p) => !filtroDeporte.value || p.deporte === filtroDeporte.value)
    pistaSemana.value = base.find((p) => p.activa)?.id ?? base[0]?.id ?? ''
    hoyFecha.value = enZona(new Date(), zona.value).fecha
    fecha.value = hoyFecha.value
  } catch (e) {
    error.value = (e as Error).message
  }
}

const mover = (n: number) => (fecha.value = sumar(fecha.value, n * (vista.value === 'dia' ? 1 : 7)))
const hoy = () => (fecha.value = enZona(new Date(), zona.value).fecha)

const etiqueta = (b: Bloque) => (b.reserva ? (b.reserva.cliente ?? 'Sin nombre') : b.turno!.estado === 'LIBRE' ? `${b.turno!.precio} €` : b.turno!.estado === 'PASADA' ? '' : 'Cerrado')
const abrir = (b: Bloque) => {
  if (b.turno?.estado !== 'PASADA') elegido.value = b
}

watch(filtroDeporte, () => {
  if (!delDeporte.value.some((p) => p.id === pistaSemana.value)) pistaSemana.value = delDeporte.value.find((p) => p.activa)?.id ?? delDeporte.value[0]?.id ?? ''
  columnas.value = null
  cargar()
})
watch([fecha, vista, pistaSemana], (nuevo, viejo) => {
  columnas.value = null
  cargar(viejo[0] === '' || nuevo[1] !== viejo[1])
})
watch(cambios, () => cargar())

function tecla(e: KeyboardEvent) {
  const t = e.target as HTMLElement
  if (/^(INPUT|TEXTAREA|SELECT)$/.test(t.tagName) || e.metaKey || e.ctrlKey || e.altKey || document.querySelector('dialog[open]')) return
  if (e.key === 'ArrowLeft') mover(-1)
  else if (e.key === 'ArrowRight') mover(1)
  else if (e.key.toLowerCase() === 't') hoy()
}

// Las reservas hechas desde la app aparecen solas.
let reloj60 = 0
const alVolver = () => document.visibilityState === 'visible' && cargar()
onMounted(() => {
  iniciar()
  reloj60 = window.setInterval(alVolver, 60_000)
  document.addEventListener('visibilitychange', alVolver)
  addEventListener('keydown', tecla)
})
onBeforeUnmount(() => {
  window.clearInterval(reloj60)
  document.removeEventListener('visibilitychange', alVolver)
  removeEventListener('keydown', tecla)
})
</script>
<template>
  <main class="pagina ancha col">
    <div class="encabezado">
      <div>
        <h1>Reservas</h1>
        <p v-if="columnas" class="sub resumen">
          <span><b class="num">{{ resumen.reservas }}</b> {{ resumen.reservas === 1 ? 'reserva' : 'reservas' }}</span>
          <span><b class="num">{{ resumen.ocupacion }}%</b> ocupado</span>
          <span><b class="num">{{ euros(resumen.ingresos) }}</b> en reservas</span>
        </p>
        <p v-else class="sub">Pulsa un hueco para reservarlo o una reserva para gestionarla.</p>
      </div>
      <div class="row wrap">
        <div v-if="deportesClub.length > 1" class="seg" role="group" aria-label="Disciplina">
          <button :class="{ on: !filtroDeporte }" :aria-pressed="!filtroDeporte" @click="filtroDeporte = null">Todas</button>
          <button v-for="d in deportesClub" :key="d" :class="{ on: filtroDeporte === d }" :aria-pressed="filtroDeporte === d" @click="filtroDeporte = d">{{ d }}</button>
        </div>
        <div class="seg" role="group" aria-label="Vista">
          <button :class="{ on: vista === 'dia' }" :aria-pressed="vista === 'dia'" @click="vista = 'dia'">Día</button>
          <button :class="{ on: vista === 'semana' }" :aria-pressed="vista === 'semana'" @click="vista = 'semana'">Semana</button>
        </div>
        <button class="btn solo-escritorio" @click="nuevaReserva = { fecha }"><CalendarPlus :size="18" /> Nueva reserva</button>
      </div>
    </div>

    <div v-if="fecha" class="barra row wrap">
      <div class="nav">
        <button class="btn ghost icon" aria-label="Anterior" @click="mover(-1)"><ChevronLeft :size="18" /></button>
        <button class="btn ghost s hoy" :disabled="esHoy && vista === 'dia'" @click="hoy">Hoy</button>
        <button class="btn ghost icon" aria-label="Siguiente" @click="mover(1)"><ChevronRight :size="18" /></button>
      </div>
      <h2 class="periodo">{{ periodo }}</h2>
      <input v-model="fecha" class="input fecha" type="date" aria-label="Ir a una fecha" required />
      <select v-if="vista === 'semana'" v-model="pistaSemana" class="select pista" aria-label="Pista">
        <option v-for="p in delDeporte" :key="p.id" :value="p.id">{{ p.nombre }}</option>
      </select>
      <span class="spacer" />
      <button class="btn text s" @click="cargar()"><RefreshCw :size="15" /> Actualizar</button>
    </div>

    <p v-if="error" class="error-text" role="alert">{{ error }}</p>
    <div v-if="!columnas && !error" class="card"><div class="skeleton cargando" /></div>
    <div v-else-if="columnas && !columnas.length" class="vacio">
      <h3>No hay pistas publicadas</h3>
      <p>Publica una pista con sus horarios para ver aquí su calendario.</p>
      <RouterLink to="/pistas" class="btn mt-s">Ir a Pistas</RouterLink>
    </div>
    <div v-else-if="columnas" ref="visor" class="card visor">
      <div class="calendario" :style="{ '--cols': columnas.length }">
        <div class="cabecera-cal">
          <div class="esquina" />
          <div v-for="c in columnas" :key="c.clave" class="titulo" :class="[c.tono, { hoy: c.hoy }]">
            <b class="ellipsis">{{ c.titulo }}</b><small v-if="c.sub">{{ c.sub }}</small>
          </div>
        </div>
        <div class="cuerpo-cal">
          <div class="horas">
            <div v-for="h in horas" :key="h" class="hora num" :style="{ height: alto(60) }"><span>{{ reloj(h) }}</span></div>
          </div>
          <div v-for="c in columnas" :key="c.clave" class="columna" :class="{ hoy: c.hoy }" :style="{ height: alto(cierra - abre) }">
            <i v-for="h in horas" :key="h" class="linea" :style="{ top: alto(h - abre) }" />
            <button
              v-for="b in c.bloques" :key="b.desde + (b.reserva?.id ?? '')"
              type="button" class="bloque" :class="estadoDe(b)"
              :style="{ top: alto(b.desde - abre), height: `calc(${alto(b.hasta - b.desde)} - 2px)` }"
              :disabled="b.turno?.estado === 'PASADA'"
              :aria-label="`${b.pista.nombre}, ${texto(b.fecha, { day: 'numeric', month: 'long' })}, ${reloj(b.desde)}: ${etiqueta(b) || 'pasado'}`"
              @click="abrir(b)"
            >
              <span class="t num">{{ reloj(b.desde) }}</span>
              <span class="e ellipsis">{{ etiqueta(b) }}</span>
            </button>
            <i v-if="hayAhora && (vista === 'dia' || c.hoy)" class="ahora" :style="{ top: alto(ahora - abre) }" />
          </div>
        </div>
      </div>
    </div>
    <p v-if="columnas?.length" class="leyenda small muted">
      <span><i class="libre" /> Libre</span><span><i class="app" /> Desde la app</span><span><i class="club" /> Apuntada por el club</span><span><i class="cerrado" /> Cerrado</span>
      <span class="atajos">Atajos: <kbd>←</kbd> <kbd>→</kbd> cambiar de día · <kbd>T</kbd> hoy · <kbd>N</kbd> nueva reserva</span>
    </p>

    <DialogoTurno :bloque="elegido" @cerrar="elegido = null" @cambio="cargar()" />
  </main>
</template>
<style scoped>
.barra { gap: 10px; }
.resumen { display: flex; flex-wrap: wrap; gap: 4px 16px; }
.resumen b { color: var(--texto); }
.nav { display: flex; gap: 6px; }
.hoy { min-height: 38px; }
.periodo { font-size: 20px; margin: 0 6px; letter-spacing: -.03em; }
.periodo::first-letter { text-transform: uppercase; }
.fecha, .pista { width: auto; min-height: 38px; padding: 5px 10px; }
.cargando { height: 420px; }

.visor { padding: 0; overflow: auto; max-height: calc(100dvh - 250px); min-height: 360px; }
.calendario { min-width: calc(54px + var(--cols) * 112px); }
.cabecera-cal { position: sticky; top: 0; z-index: 6; display: grid; grid-template-columns: 54px repeat(var(--cols), minmax(0, 1fr)); background: rgba(255, 255, 255, .96); backdrop-filter: blur(8px); border-bottom: 1px solid var(--borde); }
.titulo { position: relative; display: flex; flex-direction: column; align-items: center; justify-content: center; padding: 10px 6px 9px; line-height: 1.2; border-left: 1px solid var(--borde); }
.titulo b { font-size: 14px; max-width: 100%; }
.titulo b::first-letter { text-transform: uppercase; }
.titulo small { font-size: 12px; color: var(--texto-3); font-weight: 600; }
.titulo::after { content: ''; position: absolute; left: 12px; right: 12px; bottom: -1px; height: 3px; border-radius: 3px 3px 0 0; background: var(--lima); }
.titulo.arcilla::after { background: var(--arcilla); }
.titulo.laguna::after { background: var(--laguna); }
.titulo.hoy b { color: var(--lima); }
.cuerpo-cal { display: grid; grid-template-columns: 54px repeat(var(--cols), minmax(0, 1fr)); }
.horas { position: relative; }
.hora { position: relative; }
.hora span { position: absolute; top: -8px; right: 8px; font-size: 11.5px; font-weight: 650; color: var(--texto-3); background: var(--superficie); padding: 0 2px; }
.hora:first-child span { display: none; }
.columna { position: relative; border-left: 1px solid var(--borde); }
.columna.hoy { background: rgba(15, 92, 66, .025); }
.linea { position: absolute; left: 0; right: 0; height: 1px; background: var(--borde); pointer-events: none; }
.bloque { position: absolute; left: 4px; right: 4px; z-index: 1; display: flex; flex-direction: column; align-items: flex-start; justify-content: flex-start; gap: 1px; overflow: hidden; padding: 6px 9px; border: 0; border-radius: 9px; text-align: left; font-size: 12.5px; line-height: 1.25; transition: filter .12s, box-shadow .12s, background .12s; margin-top: 1px; }
.bloque:hover:not(:disabled) { z-index: 2; }
.bloque:disabled { cursor: default; }
.t { font-size: 11.5px; font-weight: 600; opacity: .8; }
.e { font-weight: 750; max-width: 100%; }
.bloque.libre { background: #fff; color: rgba(15, 92, 66, .8); box-shadow: inset 0 0 0 1px rgba(15, 92, 66, .22); }
.bloque.libre:hover { background: var(--lima-suave); box-shadow: inset 0 0 0 1.5px var(--lima); }
.bloque.app { background: var(--lima); color: #fff; }
.bloque.club { background: var(--arcilla); color: #fff; }
.bloque.app:hover, .bloque.club:hover { filter: brightness(1.08); box-shadow: 0 6px 16px rgba(12, 36, 28, .25); }
.bloque.cerrado { background: repeating-linear-gradient(135deg, #e3e9e5 0 6px, #eef2ef 6px 12px); color: var(--texto-3); }
.bloque.cerrado:hover { filter: brightness(.96); }
.bloque.pasado { background: rgba(255, 255, 255, .55); box-shadow: inset 0 0 0 1px var(--borde); color: transparent; }
.ahora { position: absolute; left: 0; right: 0; height: 2px; margin-top: -1px; background: var(--tinta); z-index: 4; pointer-events: none; }
.ahora::before { content: ''; position: absolute; left: -5px; top: -4px; width: 10px; height: 10px; border-radius: 50%; background: var(--bola); box-shadow: 0 0 0 2px var(--tinta); }
.leyenda { display: flex; flex-wrap: wrap; gap: 6px 18px; align-items: center; }
.leyenda i { display: inline-block; width: 12px; height: 12px; border-radius: 4px; margin-right: 6px; vertical-align: -2px; }
.leyenda .libre { background: #fff; box-shadow: inset 0 0 0 1.5px rgba(15, 92, 66, .4); }
.leyenda .app { background: var(--lima); }
.leyenda .club { background: var(--arcilla); }
.leyenda .cerrado { background: repeating-linear-gradient(135deg, #dfe5e1 0 3px, #eef2ef 3px 6px); }
.atajos { margin-left: auto; }
@media (max-width: 860px) { .atajos { display: none; } .visor { max-height: calc(100dvh - 330px); } .periodo { font-size: 17px; } }
</style>
