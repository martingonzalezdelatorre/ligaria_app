<script setup lang="ts">
import { computed, onBeforeUnmount, onMounted, ref, watch } from 'vue'
import { ArrowRight, Check, CalendarPlus, ChevronDown } from 'lucide-vue-next'
import { api, deportes, type Tarifa } from '../api'
import DialogoTurno from '../components/DialogoTurno.vue'
import { cargarDia, ocupacion, type DiaCargado } from '../lib/calendario'
import { avisar, cambios, cargarClub, cargarPistas, club, filtroDeporte, hoyClub, nuevaReserva, pistas, zonaClub } from '../lib/estado'
import { enZona, reloj, texto } from '../fechas'
import { estadoDe, tonoDeporte, type Bloque } from '../tipos'

const dia = ref<DiaCargado | null>(null)
const tarifas = ref<Tarifa[] | null>(null)
const error = ref('')
const elegido = ref<Bloque | null>(null)
const ahora = ref(0)
const preparando = ref(false)
const verPasos = ref(false)

const fecha = computed(() => hoyClub())
const saludo = computed(() => {
  const h = Math.floor(ahora.value / 60)
  return h < 6 ? 'Buenas noches' : h < 13 ? 'Buenos días' : h < 21 ? 'Buenas tardes' : 'Buenas noches'
})

async function cargar() {
  error.value = ''
  try {
    await cargarClub()
    const lista = await cargarPistas()
    ahora.value = enZona(new Date(), zonaClub()).minutos
    ;[dia.value, tarifas.value] = await Promise.all([cargarDia(lista, fecha.value, zonaClub()), api.tarifas().catch(() => [] as Tarifa[])])
  } catch (e) {
    error.value = (e as Error).message
  }
}

// ── Arranque guiado: cada paso se marca solo cuando los datos lo cumplen.
const pasos = computed(() => {
  const c = club.value
  const l = pistas.value ?? []
  return [
    { id: 'datos', texto: 'Datos de contacto del club', hecho: !!(c?.direccion && c?.ciudad && c?.telefono), ruta: '/club', boton: 'Completar' },
    { id: 'mapa', texto: 'Ubicación en el mapa', hecho: c?.latitud != null, ruta: '/club', boton: 'Marcar' },
    { id: 'tarifas', texto: 'Tarifas de precio', hecho: !!tarifas.value?.length, ruta: '/tarifas', boton: 'Crear' },
    { id: 'pistas', texto: 'Al menos una pista', hecho: l.length > 0, ruta: '/pistas/nueva', boton: 'Crear pistas' },
    { id: 'publicar', texto: 'Pistas publicadas con horarios', hecho: l.some((p) => p.activa), ruta: '', boton: 'Poner horarios y publicar' },
  ]
})
// Con una pista publicada ya se puede reservar: lo que falte es completar la ficha, no un requisito.
const abierto = computed(() => (pistas.value ?? []).some((p) => p.activa))
const siguiente = computed(() => pasos.value.find((p) => !p.hecho))
const hechos = computed(() => pasos.value.filter((p) => p.hecho).length)
const pendientes = computed(() => !!tarifas.value && !!pistas.value && hechos.value < pasos.value.length)

/** Aplica las tarifas del club a todas las pistas y las publica, en un solo paso. */
async function publicarTodo() {
  const l = pistas.value ?? []
  if (!l.length || !tarifas.value?.length) return void avisar('Primero crea las pistas y las tarifas.', 'error')
  preparando.value = true
  try {
    await api.aplicarTarifas()
    for (const { id, ...datos } of l.filter((p) => !p.activa)) await api.guardarPista(id, { ...datos, activa: true })
    avisar('Pistas con horarios y publicadas.')
    await cargar()
  } catch (e) {
    avisar((e as Error).message, 'error')
  } finally {
    preparando.value = false
  }
}

// ── Números del día
const deportesClub = computed(() => deportes.filter((d) => (pistas.value ?? []).some((p) => p.deporte === d)))
const filas = computed(() => (dia.value?.filas ?? []).filter((f) => !filtroDeporte.value || f.pista.deporte === filtroDeporte.value))
const oc = computed(() => ocupacion(filas.value))
const idsVisibles = computed(() => new Set(filas.value.map((f) => f.pista.id)))
const reservasHoy = computed(() => (dia.value?.reservas ?? []).filter((x) => idsVisibles.value.has(x.r.pistaId)))
const enCurso = (x: { ini: { minutos: number }; fin: { minutos: number } }) => x.ini.minutos <= ahora.value && (x.fin.minutos > ahora.value || x.fin.minutos === 0)
const ingresos = computed(() => reservasHoy.value.reduce((s, x) => s + x.r.precio, 0))
const desdeApp = computed(() => reservasHoy.value.filter((x) => x.r.origen === 'APP').length)
const proximas = computed(() => [...reservasHoy.value].filter((x) => x.fin.minutos > ahora.value || x.fin.minutos === 0).sort((a, b) => a.ini.minutos - b.ini.minutos))
const proximoLibre = computed(() => {
  const libres = filas.value.flatMap((f) => f.bloques).filter((b) => b.turno?.estado === 'LIBRE' && b.hasta > ahora.value).sort((a, b) => a.desde - b.desde)
  return libres[0] ?? null
})

// ── Línea de tiempo
const todos = computed(() => filas.value.flatMap((f) => f.bloques))
const abre = computed(() => (todos.value.length ? Math.floor(Math.min(...todos.value.map((b) => b.desde)) / 60) * 60 : 540))
const cierra = computed(() => (todos.value.length ? Math.ceil(Math.max(...todos.value.map((b) => b.hasta)) / 60) * 60 : 1320))
const horas = computed(() => Array.from({ length: (cierra.value - abre.value) / 60 + 1 }, (_, i) => abre.value + i * 60))
const pct = (m: number) => `${((m - abre.value) / (cierra.value - abre.value)) * 100}%`
const ancho = (b: Bloque) => `${((b.hasta - b.desde) / (cierra.value - abre.value)) * 100}%`
const enRango = computed(() => ahora.value >= abre.value && ahora.value <= cierra.value)
const etiqueta = (b: Bloque) => (b.reserva ? (b.reserva.cliente ?? 'Reserva') : b.turno!.estado === 'LIBRE' ? 'Libre' : '')
const abrir = (b: Bloque) => {
  if (b.turno?.estado === 'PASADA') return
  elegido.value = b
}

let reloj60 = 0
onMounted(() => {
  ahora.value = enZona(new Date(), 'Europe/Madrid').minutos
  cargar()
  reloj60 = window.setInterval(() => document.visibilityState === 'visible' && cargar(), 60_000)
})
onBeforeUnmount(() => window.clearInterval(reloj60))
watch(cambios, cargar)
</script>
<template>
  <main class="pagina ancha col">
    <div class="encabezado">
      <div>
        <h1>{{ saludo }}<template v-if="club">, {{ club.nombre }}</template></h1>
        <p class="sub fecha">{{ texto(fecha, { weekday: 'long', day: 'numeric', month: 'long' }) }}</p>
      </div>
      <button class="btn solo-escritorio" @click="nuevaReserva = {}"><CalendarPlus :size="18" /> Nueva reserva</button>
    </div>

    <div v-if="error" class="card col">
      <p class="error-text" role="alert">{{ error }}</p>
      <button class="btn outline" @click="cargar">Reintentar</button>
    </div>

    <!-- Arranque guiado: solo el siguiente paso, y el resto a un clic -->
    <section v-if="pendientes && siguiente" class="arranque">
      <div class="arranque-fila">
        <div class="progreso" role="progressbar" :aria-valuenow="hechos" aria-valuemin="0" :aria-valuemax="pasos.length" :aria-label="`${hechos} de ${pasos.length} pasos`">
          <i v-for="p in pasos" :key="p.id" :class="{ hecho: p.hecho }" />
        </div>
        <p class="grow"><b>{{ abierto ? 'Completa tu club:' : 'Para abrir reservas:' }}</b> {{ siguiente.texto.charAt(0).toLowerCase() + siguiente.texto.slice(1) }}</p>
        <button v-if="siguiente.id === 'publicar'" class="btn s" :disabled="preparando || !pistas?.length || !tarifas?.length" @click="publicarTodo">{{ preparando ? 'Preparando…' : siguiente.boton }}</button>
        <RouterLink v-else :to="siguiente.ruta" class="btn s">{{ siguiente.boton }}</RouterLink>
        <button class="btn text s" :aria-expanded="verPasos" @click="verPasos = !verPasos">{{ hechos }}/{{ pasos.length }} <ChevronDown :size="15" class="giro" :class="{ abierto: verPasos }" /></button>
      </div>
      <ol v-if="verPasos" class="pasos">
        <li v-for="p in pasos" :key="p.id" :class="{ hecho: p.hecho }">
          <span class="marca"><Check v-if="p.hecho" :size="13" :stroke-width="3" /></span>
          <span class="grow">{{ p.texto }}</span>
          <RouterLink v-if="!p.hecho && p.id !== 'publicar'" :to="p.ruta" class="btn text s">{{ p.boton }}</RouterLink>
        </li>
      </ol>
    </section>

    <!-- Números del día: una sola franja -->
    <section v-if="dia" class="cifras card">
      <div class="cifra">
        <div class="anillo" :style="{ '--p': oc.porcentaje }" role="img" :aria-label="`Ocupación ${oc.porcentaje}%`"><b class="num">{{ oc.porcentaje }}<small>%</small></b></div>
        <div><b>Ocupación</b><small>{{ oc.reservados }} de {{ oc.total }} turnos</small></div>
      </div>
      <div class="cifra">
        <b class="gran num">{{ reservasHoy.length }}</b>
        <div><b>{{ reservasHoy.length === 1 ? 'Reserva' : 'Reservas' }}</b><small>{{ reservasHoy.filter((x) => x.r.origen === 'APP').length }} desde la app</small></div>
      </div>
      <div class="cifra">
        <b class="gran num">{{ ingresos.toLocaleString('es-ES', { maximumFractionDigits: 0 }) }} €</b>
        <div><b>Previstos</b><small>en reservas de hoy</small></div>
      </div>
      <button v-if="proximoLibre" class="cifra hueco" @click="nuevaReserva = { pistaId: proximoLibre.pista.id, fecha }">
        <b class="gran num">{{ reloj(proximoLibre.desde) }}</b>
        <div><b>Próximo hueco</b><small>{{ proximoLibre.pista.nombre }} <ArrowRight :size="13" /></small></div>
      </button>
      <div v-else class="cifra"><div><b>Sin huecos libres</b><small>No quedan turnos hoy</small></div></div>
    </section>
    <div v-else-if="!error" class="skeleton cifras-sk" />

    <div v-if="dia" class="dos">
      <!-- Línea de tiempo de las pistas -->
      <section class="card tiempo">
        <div class="seccion-cab">
          <div class="grow"><h2>Hoy en las pistas</h2></div>
          <div v-if="deportesClub.length > 1" class="seg" role="group" aria-label="Disciplina">
            <button :class="{ on: !filtroDeporte }" :aria-pressed="!filtroDeporte" @click="filtroDeporte = null">Todas</button>
            <button v-for="d in deportesClub" :key="d" :class="{ on: filtroDeporte === d }" :aria-pressed="filtroDeporte === d" @click="filtroDeporte = d">{{ d }}</button>
          </div>
          <RouterLink to="/reservas" class="btn text s">Calendario <ArrowRight :size="15" /></RouterLink>
        </div>

        <div v-if="!filas.length" class="vacio">
          <h3>{{ filtroDeporte ? `No hay pistas de ${filtroDeporte} publicadas` : 'No hay pistas publicadas' }}</h3>
          <p>Cuando publiques una pista con sus horarios, aparecerá aquí.</p>
          <RouterLink to="/pistas" class="btn mt-s">Ir a Pistas</RouterLink>
        </div>
        <div v-else class="plano">
          <div class="eje">
            <span class="nombre" />
            <div class="pista-h">
              <span v-for="h in horas" :key="h" class="h num" :style="{ left: pct(h) }">{{ reloj(h).slice(0, 2) }}</span>
            </div>
          </div>
          <div v-for="f in filas" :key="f.pista.id" class="fila">
            <RouterLink :to="`/pistas/${f.pista.id}`" class="nombre" :class="tonoDeporte(f.pista.deporte)">
              <i /><span class="ellipsis">{{ f.pista.nombre }}</span><small>{{ f.pista.deporte }}</small>
            </RouterLink>
            <div class="pista-h">
              <i v-for="h in horas" :key="h" class="linea" :style="{ left: pct(h) }" />
              <button
                v-for="b in f.bloques" :key="b.desde + (b.reserva?.id ?? '')"
                type="button" class="b" :class="estadoDe(b)"
                :style="{ left: pct(b.desde), width: ancho(b) }"
                :disabled="b.turno?.estado === 'PASADA'"
                :title="`${reloj(b.desde)}–${reloj(b.hasta)} ${etiqueta(b)}`"
                :aria-label="`${f.pista.nombre}, ${reloj(b.desde)}: ${etiqueta(b) || 'pasado'}`"
                @click="abrir(b)"
              ><span>{{ etiqueta(b) }}</span></button>
              <i v-if="enRango" class="ahora" :style="{ left: pct(ahora) }" />
            </div>
          </div>
        </div>
        <p v-if="filas.length" class="leyenda small muted">
          <span><i class="libre" /> Libre</span><span><i class="app" /> Desde la app</span><span><i class="club" /> Apuntada por el club</span><span><i class="cerrado" /> Cerrado</span>
        </p>
      </section>

      <!-- Próximas reservas -->
      <aside class="card viene">
        <div class="seccion-cab"><div class="grow"><h2>Lo que viene</h2></div></div>
        <ul v-if="proximas.length" class="proximas">
          <li v-for="x in proximas.slice(0, 8)" :key="x.r.id" :class="{ ahora: enCurso(x) }">
            <b class="hora num">{{ reloj(x.ini.minutos) }}</b>
            <div class="grow">
              <b class="ellipsis">{{ x.r.cliente ?? 'Sin nombre' }}</b>
              <p class="small muted ellipsis">{{ x.r.pista }} · {{ x.r.origen === 'APP' ? 'App' : 'Club' }}</p>
            </div>
            <span v-if="enCurso(x)" class="chip menta">Jugando</span>
            <b v-else class="num precio">{{ x.r.precio.toLocaleString('es-ES') }} €</b>
          </li>
        </ul>
        <p v-else class="sub vacia-viene">No quedan reservas por jugar hoy.</p>
        <button v-if="filas.length" class="btn outline s anadir" @click="nuevaReserva = {}"><CalendarPlus :size="16" /> Nueva reserva</button>
      </aside>
    </div>

    <DialogoTurno :bloque="elegido" @cerrar="elegido = null" @cambio="cargar" />
  </main>
</template>
<style scoped>
.fecha::first-letter { text-transform: uppercase; }

.arranque { padding: 12px 16px; border-radius: var(--radio); background: var(--lima-suave); border: 1px solid rgba(15, 92, 66, .18); }
.arranque-fila { display: flex; align-items: center; gap: 14px; flex-wrap: wrap; }
.arranque-fila p { margin: 0; min-width: 200px; font-size: 14.5px; }
.progreso { display: flex; gap: 4px; }
.progreso i { width: 22px; height: 6px; border-radius: 6px; background: rgba(15, 92, 66, .18); }
.progreso i.hecho { background: var(--lima); }
.giro { transition: transform .15s; }
.giro.abierto { transform: rotate(180deg); }
.pasos { list-style: none; margin: 10px 0 0; padding: 8px 0 0; border-top: 1px solid rgba(15, 92, 66, .15); display: grid; gap: 2px 24px; grid-template-columns: repeat(auto-fit, minmax(min(100%, 320px), 1fr)); }
.pasos li { display: flex; align-items: center; gap: 10px; padding: 5px 0; font-size: 14px; font-weight: 600; }
.pasos .marca { flex: none; width: 20px; height: 20px; border-radius: 50%; border: 1.5px solid var(--borde-fuerte); background: #fff; display: grid; place-items: center; color: #fff; }
.pasos li.hecho { color: var(--texto-3); font-weight: 500; }
.pasos li.hecho .marca { background: var(--lima); border-color: var(--lima); }

.cifras { display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); padding: 0; }
.cifras-sk { height: 84px; border-radius: var(--radio); }
.cifra { display: flex; align-items: center; gap: 14px; padding: 16px 20px; border: 0; background: none; text-align: left; font: inherit; color: inherit; }
.cifra + .cifra { border-left: 1px solid var(--borde); }
.cifra > div:not(.anillo) { display: flex; flex-direction: column; min-width: 0; }
.cifra b { font-size: 14.5px; }
.cifra small { color: var(--texto-3); font-size: 13px; display: inline-flex; align-items: center; gap: 3px; }
.cifra .gran { font-size: 30px; font-weight: 800; letter-spacing: -.04em; line-height: 1; white-space: nowrap; }
.hueco { cursor: pointer; transition: background .12s; border-radius: 0 var(--radio) var(--radio) 0; }
.hueco:hover { background: var(--lima-suave); }
.hueco .gran { color: var(--lima); }
.anillo { --p: 0; flex: none; width: 52px; height: 52px; border-radius: 50%; display: grid; place-items: center; background: conic-gradient(var(--lima) calc(var(--p) * 1%), var(--superficie-3) 0); position: relative; }
.anillo::before { content: ''; position: absolute; inset: 6px; border-radius: 50%; background: var(--superficie); }
.anillo b { position: relative; font-size: 14.5px; font-weight: 800; letter-spacing: -.03em; }
.anillo small { font-size: 10px; color: var(--texto-3); }

.dos { display: grid; gap: 20px; align-items: start; grid-template-columns: minmax(0, 1fr); }
@media (min-width: 1100px) { .dos { grid-template-columns: minmax(0, 1fr) 320px; } }
.viene { padding: 18px 18px 16px; display: flex; flex-direction: column; gap: 6px; }
.vacia-viene { margin: 8px 0; }
.anadir { align-self: flex-start; margin-top: 8px; }
.tiempo { padding: 18px 18px 14px; display: flex; flex-direction: column; gap: 16px; overflow: hidden; }
.plano { --alto: 54px; display: flex; flex-direction: column; gap: 8px; overflow-x: auto; padding-bottom: 4px; }
.plano > * { min-width: 640px; }
.eje, .fila { display: grid; grid-template-columns: 138px minmax(0, 1fr); gap: 12px; align-items: center; padding-right: 14px; }
.eje { height: 20px; }
.pista-h { position: relative; height: var(--alto); }
.eje .pista-h { height: 20px; }
.h { position: absolute; transform: translateX(-50%); font-size: 11.5px; font-weight: 650; color: var(--texto-3); }
.linea { position: absolute; top: 0; bottom: 0; width: 1px; background: var(--borde); }
.nombre { display: flex; flex-direction: column; justify-content: center; gap: 0; min-width: 0; padding-left: 12px; position: relative; color: var(--texto); font-weight: 750; line-height: 1.25; }
.nombre:hover { text-decoration: none; color: var(--lima); }
.nombre i { position: absolute; left: 0; top: 4px; bottom: 4px; width: 4px; border-radius: 4px; background: var(--lima); }
.nombre.arcilla i { background: var(--arcilla); }
.nombre.laguna i { background: var(--laguna); }
.nombre small { color: var(--texto-3); font-weight: 600; font-size: 12px; }
.fila .pista-h { background: var(--superficie-2); border-radius: 10px; }
.b { position: absolute; top: 4px; bottom: 4px; min-width: 0; padding: 0 6px; border: 0; border-radius: 7px; border-left: 2px solid var(--superficie-2); border-right: 2px solid var(--superficie-2); font-size: 12px; font-weight: 700; display: flex; align-items: center; overflow: hidden; transition: filter .12s, transform .12s; }
.b span { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.b:hover:not(:disabled) { filter: brightness(.94); z-index: 2; }
.b:disabled { cursor: default; }
.b.libre { background: #fff; color: rgba(15, 92, 66, .75); font-weight: 600; box-shadow: inset 0 0 0 1px rgba(15, 92, 66, .25); }
.b.libre:hover { background: var(--lima-suave); color: var(--lima); box-shadow: inset 0 0 0 1.5px var(--lima); }
.b.app { background: var(--lima); color: #fff; }
.b.club { background: var(--arcilla); color: #fff; }
.b.cerrado { background: repeating-linear-gradient(135deg, #dfe5e1 0 5px, #eaefec 5px 10px); color: transparent; }
.b.pasado { background: transparent; color: transparent; box-shadow: inset 0 0 0 1px var(--borde); }
.ahora { position: absolute; top: -6px; bottom: -6px; width: 2px; margin-left: -1px; background: var(--tinta); z-index: 3; pointer-events: none; }
.ahora::before { content: ''; position: absolute; top: 0; left: -4px; width: 10px; height: 10px; border-radius: 50%; background: var(--bola); box-shadow: 0 0 0 2px var(--tinta); }
.leyenda { display: flex; flex-wrap: wrap; gap: 6px 18px; }
.leyenda i { display: inline-block; width: 12px; height: 12px; border-radius: 4px; margin-right: 6px; vertical-align: -2px; }
.leyenda .libre { background: #fff; box-shadow: inset 0 0 0 1.5px rgba(15, 92, 66, .4); }
.leyenda .app { background: var(--lima); }
.leyenda .club { background: var(--arcilla); }
.leyenda .cerrado { background: repeating-linear-gradient(135deg, #dfe5e1 0 3px, #eef2ef 3px 6px); }

.proximas { list-style: none; margin: 0; padding: 0; }
.proximas li { display: flex; align-items: center; gap: 12px; padding: 10px 8px; margin: 0 -8px; border-radius: 10px; }
.proximas li + li { border-top: 1px solid var(--borde); border-radius: 0; }
.proximas li.ahora { background: var(--lima-suave); border-radius: 10px; border-top-color: transparent; }
.hora { width: 44px; font-size: 14.5px; }
.precio { text-align: right; font-size: 14px; }
/* Las cuatro cifras van en una fila, en 2 × 2 o apiladas; nunca 3 + 1. */
@media (max-width: 1340px) {
  .cifras { grid-template-columns: repeat(2, minmax(0, 1fr)); }
  .cifra:nth-child(odd) { border-left: 0; }
  .cifra:nth-child(n + 3) { border-top: 1px solid var(--borde); }
  .hueco { border-radius: 0 0 var(--radio) 0; }
}
@media (max-width: 560px) {
  .cifras { grid-template-columns: minmax(0, 1fr); }
  .cifra + .cifra { border-left: 0; border-top: 1px solid var(--borde); }
  .hueco { border-radius: 0 0 var(--radio) var(--radio); }
}
@media (max-width: 700px) {
  .eje, .fila { grid-template-columns: 96px minmax(0, 1fr); gap: 8px; }
  .nombre small { display: none; }
}
</style>
