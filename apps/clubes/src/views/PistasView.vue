<script setup lang="ts">
import { computed, onMounted, ref } from 'vue'
import { Plus } from 'lucide-vue-next'
import { api, deportes, type Deporte, type Pista, type Tarifa } from '../api'
import { avisar, cargarPistas, filtroDeporte } from '../lib/estado'
import { precioDesde, publicarPista } from '../lib/pistas'
import Cancha from '../components/Cancha.vue'

const pistas = ref<Pista[] | null>(null)
const tarifas = ref<Tarifa[] | null>(null)
const error = ref('')
/** Ids que se están publicando ahora mismo. */
const publicando = ref<string[]>([])
const filtro = ref<'todas' | 'publicadas' | 'borrador'>('todas')

const todas = computed(() => pistas.value ?? [])
const sinPublicar = computed(() => todas.value.filter((p) => !p.activa))
const publicadas = computed(() => todas.value.length - sinPublicar.value.length)
const mixto = computed(() => publicadas.value > 0 && sinPublicar.value.length > 0)
const deportesClub = computed(() => deportes.filter((d) => todas.value.some((p) => p.deporte === d)))
const cuenta = (d: Deporte) => todas.value.filter((p) => p.deporte === d).length
// Los filtros solo cuentan mientras se ven sus botones: si no, una pista podría quedar oculta sin forma de recuperarla.
const deporteActivo = computed(() => (deportesClub.value.length > 1 && filtroDeporte.value && deportesClub.value.includes(filtroDeporte.value) ? filtroDeporte.value : null))
const estadoActivo = computed(() => (mixto.value ? filtro.value : 'todas'))
const visibles = computed(() => todas.value.filter((p) => (!deporteActivo.value || p.deporte === deporteActivo.value) && (estadoActivo.value === 'todas' || (estadoActivo.value === 'publicadas') === p.activa)))
// «Pista 10» va detrás de «Pista 9».
const grupos = computed(() => deportes.map((d) => ({ deporte: d, pistas: visibles.value.filter((p) => p.deporte === d).sort((a, b) => a.nombre.localeCompare(b.nombre, 'es', { numeric: true })) })).filter((g) => g.pistas.length))

const resumen = computed(() => {
  const n = todas.value.length
  if (!sinPublicar.value.length) return n === 1 ? 'Tu pista está abierta a reservas.' : `Tus ${n} pistas están abiertas a reservas.`
  if (!publicadas.value) return n === 1 ? 'Tu pista aún no está abierta a reservas.' : `Ninguna de tus ${n} pistas está abierta a reservas todavía.`
  return `${publicadas.value} de ${n} pistas abiertas a reservas.`
})

async function cargar() {
  error.value = ''
  try {
    ;[pistas.value, tarifas.value] = await Promise.all([cargarPistas(), api.tarifas().catch(() => null)])
  } catch (e) {
    error.value = (e as Error).message
  }
}

async function publicar(lista: Pista[]) {
  publicando.value = lista.map((p) => p.id)
  let hechas = 0
  try {
    for (const p of lista) {
      await publicarPista(p)
      hechas++
    }
    avisar(lista.length === 1 ? `${lista[0].nombre} publicada.` : `${hechas} pistas publicadas.`)
  } catch (e) {
    avisar(`${lista[hechas].nombre} no se ha publicado. ${(e as Error).message}`, 'error')
  } finally {
    await cargar()
    publicando.value = []
  }
}

onMounted(cargar)
</script>
<template>
  <main class="pagina col">
    <div class="encabezado">
      <div>
        <h1>Pistas</h1>
        <p v-if="todas.length" class="sub">{{ resumen }}</p>
      </div>
      <RouterLink v-if="todas.length" to="/pistas/nueva" class="btn"><Plus :size="18" /> Añadir pistas</RouterLink>
    </div>

    <div v-if="error" class="card col">
      <p class="error-text" role="alert">{{ error }}</p>
      <button class="btn outline reintentar" @click="cargar">Reintentar</button>
    </div>
    <div v-if="!pistas && !error" class="plano" aria-busy="true" aria-label="Cargando pistas"><i v-for="n in 6" :key="n" class="skeleton hueco" /></div>

    <section v-if="pistas && !pistas.length" class="primera">
      <div class="muestra"><Cancha v-for="d in deportes" :key="d" :deporte="d" :pintada="false" /></div>
      <h2>Dibuja el plano de tu club</h2>
      <p class="sub">Di qué pistas tienes y los jugadores podrán reservarlas en cuanto las publiques.</p>
      <RouterLink to="/pistas/nueva" class="btn mt-s"><Plus :size="18" /> Añadir pistas</RouterLink>
    </section>

    <div v-if="sinPublicar.length" class="pendientes">
      <p class="grow"><b>{{ sinPublicar.length === 1 ? `${sinPublicar[0].nombre} está sin publicar.` : `${sinPublicar.length} pistas están sin publicar.` }}</b> Los jugadores no {{ sinPublicar.length === 1 ? 'la' : 'las' }} ven.</p>
      <button v-if="sinPublicar.length > 1" class="btn s" :disabled="!!publicando.length" @click="publicar(sinPublicar)">{{ publicando.length > 1 ? 'Publicando…' : `Publicar las ${sinPublicar.length}` }}</button>
    </div>

    <div v-if="deportesClub.length > 1 || mixto" class="filtros">
      <div v-if="deportesClub.length > 1" class="seg" role="group" aria-label="Deporte">
        <button :class="{ on: !deporteActivo }" :aria-pressed="!deporteActivo" @click="filtroDeporte = null">Todos <small class="num">{{ todas.length }}</small></button>
        <button v-for="d in deportesClub" :key="d" :class="{ on: deporteActivo === d }" :aria-pressed="deporteActivo === d" @click="filtroDeporte = d">{{ d }} <small class="num">{{ cuenta(d) }}</small></button>
      </div>
      <div v-if="mixto" class="seg" role="group" aria-label="Estado">
        <button :class="{ on: filtro === 'todas' }" :aria-pressed="filtro === 'todas'" @click="filtro = 'todas'">Todas</button>
        <button :class="{ on: filtro === 'publicadas' }" :aria-pressed="filtro === 'publicadas'" @click="filtro = 'publicadas'">Publicadas</button>
        <button :class="{ on: filtro === 'borrador' }" :aria-pressed="filtro === 'borrador'" @click="filtro = 'borrador'">Sin publicar</button>
      </div>
    </div>

    <section v-for="g in grupos" :key="g.deporte" class="grupo">
      <div class="grupo-cab">
        <h2>{{ g.deporte }}</h2>
        <span v-if="tarifas && precioDesde(tarifas, g.deporte) !== null" class="sub num">Tarifa desde {{ precioDesde(tarifas, g.deporte)!.toLocaleString('es-ES') }} €/h</span>
        <RouterLink v-else-if="tarifas" :to="{ path: '/tarifas/nueva', query: { deporte: g.deporte } }" class="sin-tarifa">Sin tarifa: crear una</RouterLink>
      </div>
      <ul class="plano">
        <li v-for="p in g.pistas" :key="p.id" class="pista" :class="{ off: !p.activa }">
          <div class="terreno"><Cancha :deporte="p.deporte" :cubierta="p.cubierta" :pintada="p.activa" /></div>
          <div class="pie">
            <div class="grow">
              <RouterLink :to="`/pistas/${p.id}`" class="nombre">{{ p.nombre }}</RouterLink>
              <p class="detalle">{{ p.cubierta ? 'Cubierta' : 'Al aire libre' }}, {{ p.duracionMin }} min<span v-if="!p.activa" class="solo-lector">. Sin publicar</span></p>
            </div>
            <button v-if="!p.activa" class="btn outline s publicar" :disabled="!!publicando.length" :aria-label="`Publicar ${p.nombre}`" @click="publicar([p])">{{ publicando.includes(p.id) ? 'Publicando…' : 'Publicar' }}</button>
          </div>
        </li>
      </ul>
    </section>

    <p v-if="todas.length && !visibles.length" class="muted">No hay pistas con estos filtros. <button class="btn text s" @click="filtro = 'todas'; filtroDeporte = null">Quitar filtros</button></p>
  </main>
</template>
<style scoped>
.reintentar { align-self: flex-start; }
.filtros { display: flex; flex-wrap: wrap; gap: 10px 16px; }
.seg small { margin-left: 4px; opacity: .7; font-weight: 700; }

.pendientes { display: flex; align-items: center; flex-wrap: wrap; gap: 8px 16px; min-height: 52px; padding: 10px 16px; border-radius: var(--radio-m); background: var(--lima-suave); }

.grupo { display: flex; flex-direction: column; gap: 12px; }
.grupo + .grupo { margin-top: 10px; }
.grupo-cab { display: flex; align-items: baseline; flex-wrap: wrap; gap: 4px 12px; }
.sin-tarifa { font-weight: 650; font-size: 14px; color: #a83c17; }

.plano { list-style: none; margin: 0; padding: 0; display: grid; gap: 24px 18px; grid-template-columns: repeat(auto-fill, minmax(min(100%, 210px), 1fr)); }
.hueco { display: block; aspect-ratio: 30 / 19; }
.pista { position: relative; display: flex; flex-direction: column; gap: 10px; min-width: 0; }
.terreno { padding: 10px; border-radius: var(--radio-m); background: var(--superficie-3); transition: box-shadow .15s; }
.off .terreno { background: var(--superficie); box-shadow: inset 0 0 0 1px var(--borde); }
.pista:hover .terreno { box-shadow: inset 0 0 0 2px var(--lima); }
.pista:has(.nombre:focus-visible) .terreno { box-shadow: inset 0 0 0 3px var(--lima); }
.pie { display: flex; align-items: center; gap: 10px; padding: 0 2px; }
.nombre { display: block; font-size: 16px; font-weight: 750; letter-spacing: -.015em; line-height: 1.3; color: var(--texto); overflow-wrap: anywhere; }
.nombre:hover { text-decoration: none; }
.nombre:focus-visible { outline: none; }
/* Toda la pista abre su ficha; «Publicar» queda por encima. */
.nombre::after { content: ''; position: absolute; inset: 0; }
.publicar { position: relative; z-index: 1; }
.detalle { font-size: 13.5px; color: var(--texto-3); }

/* En móvil, una fila por pista: el plano a la izquierda y los datos al lado. */
@media (max-width: 600px) {
  .grupo .plano { gap: 12px; grid-template-columns: minmax(0, 1fr); }
  .pista { flex-direction: row; align-items: center; gap: 14px; }
  .terreno { flex: none; width: 124px; padding: 6px; }
  .pie { flex: 1; min-width: 0; }
}

.primera { display: flex; flex-direction: column; align-items: center; text-align: center; gap: 8px; padding: 32px 0; }
.primera .sub { max-width: 44ch; }
.muestra { display: grid; grid-template-columns: repeat(3, 1fr); width: min(100%, 640px); margin-bottom: 12px; }
</style>
