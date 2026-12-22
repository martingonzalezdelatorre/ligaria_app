<script setup lang="ts">
import { computed, nextTick, onBeforeUnmount, onMounted, ref, watch } from 'vue'
import { CalendarPlus, ChevronLeft, ChevronRight, RefreshCw, Search } from 'lucide-vue-next'
import { api, deportes, type Pista, type Turno } from '../api'
import DialogoTurno from '../components/DialogoTurno.vue'
import { bloquesDe, ponerMotivos, reservasEntre, resumir } from '../lib/calendario'
import { cambios, cargarClub, filtroDeporte, nuevaReserva } from '../lib/estado'
import { enZona, lunesDe, reloj, sumar, texto } from '../fechas'
import { estadoDe, tonoDeporte, type Bloque } from '../tipos'

interface Columna { clave: string; titulo: string; sub?: string; tono?: string; hoy: boolean; fecha: string; pista: Pista; bloques: Bloque[]; ocupacion: number }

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
const resumen = computed(() => resumir(todos.value))
const euros = (n: number) => n.toLocaleString('es-ES', { maximumFractionDigits: 0 }) + ' €'
const esHoy = computed(() => fecha.value === hoyFecha.value)

// ── Buscador: resalta las reservas de ese jugador en lo que se está viendo.
const busca = ref('')
const llano = (t: string) => t.normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase().trim()
const coincide = (b: Bloque) => !!b.reserva && llano(b.reserva.cliente ?? '').includes(llano(busca.value))
const encontradas = computed(() => (llano(busca.value) ? todos.value.filter(coincide) : []))
function irAEncontrada() {
  const b = [...encontradas.value].sort((x, y) => x.fecha.localeCompare(y.fecha) || x.desde - y.desde)[0]
  if (b) visor.value?.querySelector(`[data-reserva="${b.reserva!.id}"]`)?.scrollIntoView({ block: 'center', inline: 'center', behavior: 'smooth' })
}

// ── Panel del día: hoy, lo que queda por jugar; otro día, todas sus reservas.
const lista = computed(() =>
  todos.value.filter((b) => b.reserva && (!esHoy.value || b.hasta > ahora.value)).sort((a, b) => a.desde - b.desde || a.pista.nombre.localeCompare(b.pista.nombre)),
)
const TOPE = 7
const jugando = (b: Bloque) => esHoy.value && b.desde <= ahora.value && b.hasta > ahora.value

const PX = 1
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
    const nuevas: Omit<Columna, 'ocupacion'>[] =
      vista.value === 'dia'
        ? visibles.map((p, i) => ({ clave: p.id, titulo: p.nombre, sub: `${deportesClub.value.length > 1 ? `${p.deporte} · ` : ''}${p.cubierta ? 'Interior' : 'Exterior'}`, tono: tonoDeporte(p.deporte), hoy: false, fecha: desde, pista: p, bloques: bloquesDe(p, turnos[i], reservas, desde, zona.value) }))
        : visibles.flatMap((p) =>
            dias.value.map((d) => ({ clave: d, titulo: texto(d, { weekday: 'short' }), sub: texto(d, { day: 'numeric' }), tono: tonoDeporte(p.deporte), hoy: d === hoyFecha.value, fecha: d, pista: p, bloques: bloquesDe(p, turnos[0] ?? [], reservas, d, zona.value) })),
          )
    await ponerMotivos(nuevas.flatMap((c) => c.bloques))
    if (mio !== pedido) return
    columnas.value = nuevas.map((c) => ({ ...c, ocupacion: resumir(c.bloques).ocupacion }))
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

const etiqueta = (b: Bloque) => (b.reserva ? (b.reserva.cliente ?? 'Sin nombre') : b.turno!.estado === 'LIBRE' ? `${b.turno!.precio} €` : b.turno!.estado === 'PASADA' ? '' : (b.motivo ?? 'Cerrado'))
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
        <p v-if="columnas" class="sub resumen" :class="{ 'en-panel': vista === 'dia' }">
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
      <div class="buscar">
        <Search :size="16" />
        <input v-model="busca" class="input" type="search" placeholder="Buscar jugador" aria-label="Buscar jugador en el calendario" autocomplete="off" @keydown.enter="irAEncontrada" @keydown.esc="busca = ''" />
        <small v-if="busca.trim()" class="num" role="status">{{ encontradas.length || 'Nadie' }}</small>
      </div>
      <button class="btn icon" aria-label="Actualizar" title="Actualizar" @click="cargar()"><RefreshCw :size="17" /></button>
    </div>

    <p v-if="error" class="error-text" role="alert">{{ error }}</p>
    <div v-if="!columnas && !error" class="card"><div class="skeleton cargando" /></div>
    <div v-else-if="columnas && !columnas.length" class="vacio">
      <h3>No hay pistas publicadas</h3>
      <p>Publica una pista con sus horarios para ver aquí su calendario.</p>
      <RouterLink to="/pistas" class="btn mt-s">Ir a Pistas</RouterLink>
    </div>
    <div v-else-if="columnas" class="plano" :class="{ 'con-panel': vista === 'dia' }">
    <div ref="visor" class="card visor">
      <div class="calendario" :style="{ '--cols': columnas.length }">
        <div class="cabecera-cal">
          <div class="esquina" />
          <div v-for="c in columnas" :key="c.clave" class="titulo" :class="[c.tono, { hoy: c.hoy }]">
            <b class="ellipsis">{{ c.titulo }}</b><small v-if="c.sub" class="ellipsis">{{ c.sub }}</small>
            <span class="nivel" :title="`Ocupación ${c.ocupacion} %`"><i><em :style="{ width: c.ocupacion + '%' }" /></i><small class="num">{{ c.ocupacion }} %</small></span>
          </div>
        </div>
        <div class="cuerpo-cal">
          <div class="horas">
            <div v-for="h in horas" :key="h" class="hora num" :style="{ height: alto(60) }"><span v-if="!hayAhora || Math.abs(h - ahora) > 14">{{ reloj(h) }}</span></div>
            <b v-if="hayAhora" class="ahora-hora num" :style="{ top: alto(ahora - abre) }">{{ reloj(ahora) }}</b>
          </div>
          <div v-for="c in columnas" :key="c.clave" class="columna" :class="{ hoy: c.hoy }" :style="{ height: alto(cierra - abre) }">
            <i v-for="h in horas" :key="h" class="linea" :style="{ top: alto(h - abre) }" />
            <button
              v-for="b in c.bloques" :key="b.desde + (b.reserva?.id ?? '')"
              type="button" class="bloque" :class="[estadoDe(b), { tenue: busca.trim() && !coincide(b), hallado: busca.trim() && coincide(b) }]"
              :data-reserva="b.reserva?.id"
              :style="{ top: alto(b.desde - abre), height: `calc(${alto(b.hasta - b.desde)} - 2px)` }"
              :disabled="b.turno?.estado === 'PASADA'"
              :aria-label="`${b.pista.nombre}, ${texto(b.fecha, { day: 'numeric', month: 'long' })}, ${reloj(b.desde)}: ${etiqueta(b) || 'pasado'}`"
              @click="abrir(b)"
            >
              <span class="e ellipsis">{{ etiqueta(b) }}</span>
              <span class="t num">{{ reloj(b.desde) }}–{{ reloj(b.hasta) }}</span>
            </button>
            <i v-if="hayAhora && (vista === 'dia' || c.hoy)" class="ahora" :style="{ top: alto(ahora - abre) }" />
          </div>
        </div>
      </div>
    </div>

    <aside v-if="vista === 'dia'" class="panel">
      <section class="card cifras">
        <h3>{{ esHoy ? 'Hoy' : 'Resumen del día' }}</h3>
        <dl>
          <div><dt>Ocupación</dt><dd class="num">{{ resumen.ocupacion }} %</dd></div>
          <div><dt>Ingresos</dt><dd class="num">{{ euros(resumen.ingresos) }}</dd></div>
          <div><dt>Reservas</dt><dd class="num">{{ resumen.reservas }}</dd><small>{{ resumen.app }} desde la app</small></div>
          <div><dt>Huecos libres</dt><dd class="num">{{ resumen.libres }}</dd></div>
        </dl>
      </section>
      <section class="card">
        <h3>{{ esHoy ? 'Próximas llegadas' : 'Reservas del día' }}</h3>
        <ul v-if="lista.length" class="llegadas">
          <li v-for="b in lista.slice(0, TOPE)" :key="b.reserva!.id">
            <button type="button" @click="abrir(b)">
              <b class="num">{{ reloj(b.desde) }}</b>
              <span class="grow"><b class="ellipsis">{{ etiqueta(b) }}</b><small class="ellipsis">{{ b.pista.nombre }} · {{ b.reserva!.origen === 'APP' ? 'App' : 'Club' }}</small></span>
              <span v-if="jugando(b)" class="chip menta">Jugando</span>
              <small v-else class="num">{{ euros(b.reserva!.precio) }}</small>
            </button>
          </li>
        </ul>
        <p v-if="lista.length > TOPE" class="small muted mas">Y {{ lista.length - TOPE }} más en el calendario.</p>
        <p v-if="!lista.length" class="small muted">{{ esHoy ? 'No quedan reservas por jugar.' : 'Todavía no hay reservas.' }}</p>
      </section>
    </aside>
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
.pista { padding-right: 32px; }
.cargando { height: 420px; }

.buscar { position: relative; display: flex; align-items: center; }
.buscar svg { position: absolute; left: 11px; color: var(--texto-3); pointer-events: none; }
.buscar .input { width: 210px; min-height: 38px; padding: 5px 54px 5px 34px; }
.buscar .input::-webkit-search-cancel-button { display: none; }
.buscar small { position: absolute; right: 11px; font-weight: 700; color: var(--texto-3); }

.plano { display: grid; gap: 18px; align-items: start; }
.plano > * { min-width: 0; }
.panel { display: grid; gap: 18px; }
.panel h3 { font-size: 15px; margin-bottom: 12px; }
.cifras { display: none; }
.cifras dl { display: grid; grid-template-columns: 1fr 1fr; gap: 14px 12px; margin: 0; }
.cifras dt { font-size: 12.5px; color: var(--texto-3); }
.cifras dd { margin: 0; font-size: 21px; font-weight: 750; letter-spacing: -.03em; line-height: 1.25; }
.cifras small { font-size: 12px; color: var(--texto-3); }
.llegadas { list-style: none; margin: 0 -8px; padding: 0; }
.llegadas button { display: flex; align-items: center; gap: 12px; width: 100%; padding: 8px; border: 0; border-radius: 9px; background: transparent; color: var(--texto); text-align: left; font-size: 13.5px; line-height: 1.3; }
.llegadas button:hover { background: var(--superficie-2); }
.llegadas .grow { display: flex; flex-direction: column; }
.llegadas small { font-size: 12.5px; color: var(--texto-3); }
.mas { margin-top: 8px; }
@media (min-width: 1200px) {
  .plano.con-panel { grid-template-columns: minmax(0, 1fr) 270px; }
  .cifras { display: block; }
  .resumen.en-panel { display: none; }
}

.visor { padding: 0; overflow: auto; max-height: calc(100dvh - 250px); min-height: 360px; }
.calendario { min-width: calc(54px + var(--cols) * 116px); }
.cabecera-cal { position: sticky; top: 0; z-index: 6; display: grid; grid-template-columns: 54px repeat(var(--cols), minmax(0, 1fr)); background: rgba(255, 255, 255, .96); backdrop-filter: blur(8px); border-bottom: 1px solid var(--borde); }
.titulo { position: relative; display: flex; flex-direction: column; align-items: center; justify-content: center; padding: 10px 6px 9px; line-height: 1.2; border-left: 1px solid var(--borde); }
.titulo b { font-size: 14px; max-width: 100%; }
.titulo b::first-letter { text-transform: uppercase; }
.titulo small { font-size: 12px; color: var(--texto-3); font-weight: 600; max-width: 100%; }
.nivel { display: flex; align-items: center; gap: 6px; margin-top: 5px; }
.nivel i { width: 38px; height: 4px; border-radius: 2px; background: var(--superficie-3); overflow: hidden; }
.nivel em { display: block; height: 100%; border-radius: 2px; background: var(--lima); }
.titulo .nivel small { font-size: 11.5px; }
.titulo::after { content: ''; position: absolute; left: 12px; right: 12px; bottom: -1px; height: 3px; border-radius: 3px 3px 0 0; background: var(--padel); }
.titulo.arcilla::after { background: var(--arcilla); }
.titulo.laguna::after { background: var(--laguna); }
.titulo.hoy b { color: var(--lima); }
.cuerpo-cal { display: grid; grid-template-columns: 54px repeat(var(--cols), minmax(0, 1fr)); }
.horas { position: relative; }
.hora { position: relative; }
.hora span { position: absolute; top: -8px; right: 8px; font-size: 11.5px; font-weight: 650; color: var(--texto-3); background: var(--superficie); padding: 0 2px; }
.hora:first-child span { display: none; }
.columna { position: relative; border-left: 1px solid var(--borde); }
.columna.hoy { background: rgba(37, 99, 235, .025); }
.linea { position: absolute; left: 0; right: 0; height: 1px; background: var(--borde); pointer-events: none; }
.bloque { position: absolute; left: 4px; right: 4px; z-index: 1; display: flex; flex-direction: column; align-items: flex-start; justify-content: flex-start; gap: 1px; overflow: hidden; padding: 6px 9px; border: 0; border-radius: 9px; text-align: left; font-size: 12.5px; line-height: 1.25; transition: filter .12s, box-shadow .12s, background .12s; margin-top: 1px; }
.bloque:hover:not(:disabled) { z-index: 2; }
.bloque:disabled { cursor: default; }
.t { font-size: 11.5px; font-weight: 550; color: var(--texto-2); white-space: nowrap; }
.e { font-weight: 700; max-width: 100%; }
.bloque.libre { background: #fff; color: var(--texto-3); box-shadow: inset 0 0 0 1px var(--borde); }
.bloque.libre .e { font-weight: 600; }
.bloque.libre .t { color: var(--texto-3); }
.bloque.libre:hover, .bloque.libre:focus-visible { background: var(--lima-suave); color: var(--lima); box-shadow: inset 0 0 0 1.5px var(--lima); }
.bloque.app, .bloque.club { color: var(--texto); padding-left: 12px; }
.bloque.app { background: #e6eefe; box-shadow: inset 3px 0 0 var(--lima); }
.bloque.club { background: #fcebe4; box-shadow: inset 3px 0 0 var(--arcilla); }
.bloque.app:hover { background: #d6e3fd; }
.bloque.club:hover { background: #f9dccf; }
.bloque.cerrado { background: repeating-linear-gradient(135deg, #eceff3 0 6px, #f5f6f8 6px 12px); color: var(--texto-2); }
.bloque.cerrado:hover { filter: brightness(.97); }
.bloque.pasado { background: transparent; box-shadow: none; color: transparent; }
.bloque.pasado .t { color: transparent; }
.bloque.tenue { opacity: .3; }
.bloque.hallado { outline: 2px solid var(--lima); outline-offset: -1px; z-index: 3; }
.ahora-hora { position: absolute; right: 4px; z-index: 5; transform: translateY(-50%); padding: 1px 6px; border-radius: 6px; background: var(--tinta); color: #fff; font-size: 11.5px; line-height: 1.5; }
.ahora { position: absolute; left: 0; right: 0; height: 2px; margin-top: -1px; background: var(--tinta); z-index: 4; pointer-events: none; }
.leyenda { display: flex; flex-wrap: wrap; gap: 6px 18px; align-items: center; }
.leyenda i { display: inline-block; width: 12px; height: 12px; border-radius: 4px; margin-right: 6px; vertical-align: -2px; }
.leyenda .libre { background: #fff; box-shadow: inset 0 0 0 1.5px var(--borde-fuerte); }
.leyenda .app { background: #e6eefe; box-shadow: inset 3px 0 0 var(--lima); }
.leyenda .club { background: #fcebe4; box-shadow: inset 3px 0 0 var(--arcilla); }
.leyenda .cerrado { background: repeating-linear-gradient(135deg, #e1e5eb 0 3px, #f1f3f6 3px 6px); }
.atajos { margin-left: auto; }
@media (max-width: 1140px) { .barra .spacer { display: none; } .buscar { flex: 1; } .buscar .input { width: 100%; } }
@media (max-width: 860px) { .atajos { display: none; } .visor { max-height: calc(100dvh - 330px); } .periodo { font-size: 17px; } .buscar { flex: 1 1 100%; order: 1; } }
</style>
