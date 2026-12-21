<script setup lang="ts">
import { computed, onMounted, ref, watch } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { ArrowLeft, Minus, Plus } from 'lucide-vue-next'
import { api, deportes, type Deporte, type Pista, type Tarifa } from '../api'
import Cancha from '../components/Cancha.vue'
import { avisar, cargarPistas, filtroDeporte } from '../lib/estado'
import { nombresLibres, normal, precioDesde, reservables } from '../lib/pistas'
import { resumenDias } from '../lib/tarifas'

const MAX = 12
const route = useRoute()
const router = useRouter()

const existentes = ref<Pista[]>([])
const tarifas = ref<Tarifa[] | null>(null)
const deporte = ref<Deporte>(deportes.find((d) => d === route.query.deporte) ?? filtroDeporte.value ?? 'Pádel')
const cantidad = ref(1)
const cubierta = ref(false)
const duracion = ref<60 | 90>(90)
const publicar = ref(true)
const nombres = ref<string[]>([])
const ocupado = ref(false)
const error = ref('')

const usados = computed(() => new Set(existentes.value.map((p) => normal(p.nombre))))
const suyas = computed(() => reservables(tarifas.value ?? [], deporte.value))
const repetido = (i: number) => {
  const n = normal(nombres.value[i])
  return !!n && (usados.value.has(n) || nombres.value.some((o, j) => j !== i && normal(o) === n))
}
const nombresMal = computed(() => nombres.value.some((n, i) => !n.trim() || repetido(i)))

function proponer() {
  nombres.value = nombresLibres(deporte.value, cantidad.value, usados.value)
}
/** Añade o quita por el final, sin perder los nombres ya escritos. */
function cambiar(d: number) {
  cantidad.value = Math.min(MAX, Math.max(1, cantidad.value + d))
  if (nombres.value.length > cantidad.value) nombres.value = nombres.value.slice(0, cantidad.value)
  else {
    const ocupados = new Set([...usados.value, ...nombres.value.map(normal)])
    nombres.value = [...nombres.value, ...nombresLibres(deporte.value, cantidad.value - nombres.value.length, ocupados)]
  }
}
// Cada deporte trae su duración habitual y sus propios nombres.
watch(deporte, (d) => {
  duracion.value = d === 'Pádel' ? 90 : 60
  proponer()
}, { immediate: true })

async function cargar() {
  error.value = ''
  try {
    ;[existentes.value, tarifas.value] = await Promise.all([cargarPistas(), api.tarifas()])
    proponer()
  } catch (e) {
    error.value = (e as Error).message
  }
}

async function crear() {
  if (ocupado.value || !suyas.value.length || nombresMal.value) return
  error.value = ''
  ocupado.value = true
  const total = nombres.value.length
  const creadas: Pista[] = []
  let abiertas = 0
  try {
    for (const nombre of nombres.value) {
      const datos = { nombre: nombre.trim(), deporte: deporte.value, cubierta: cubierta.value, duracionMin: duracion.value, precioHora: precioDesde(tarifas.value!, deporte.value) ?? 0, latitud: null, longitud: null, activa: false }
      creadas.push({ ...datos, id: (await api.crearPista(datos)).id })
    }
    await api.aplicarTarifas(creadas.map((p) => p.id))
    if (publicar.value)
      for (const { id, ...datos } of creadas) {
        await api.guardarPista(id, { ...datos, activa: true })
        abiertas++
      }
    const hecho = publicar.value ? 'publicada' : 'creada'
    avisar(total === 1 ? `${creadas[0].nombre} ${hecho}.` : `${total} pistas ${hecho}s.`)
  } catch (e) {
    const motivo = (e as Error).message
    if (!creadas.length) {
      error.value = motivo
      ocupado.value = false
      return
    }
    // Lo creado ya existe: se enseña en el listado en vez de dejar repetir el formulario y duplicarlo.
    avisar(creadas.length < total ? `Creadas ${creadas.length} de ${total} pistas, sin publicar. ${motivo}` : `Pistas creadas, pero solo ${abiertas} de ${total} publicadas. ${motivo}`, 'error')
  }
  // Que el filtro recordado no esconda lo recién creado.
  if (filtroDeporte.value && filtroDeporte.value !== deporte.value) filtroDeporte.value = null
  await router.push('/pistas')
}

onMounted(cargar)
</script>
<template>
  <main class="pagina col">
    <RouterLink to="/pistas" class="volver-enlace"><ArrowLeft :size="16" /> Pistas</RouterLink>
    <h1>Añadir pistas</h1>

    <form class="dos" @submit.prevent="crear">
      <div class="opciones">
        <fieldset>
          <legend>Deporte</legend>
          <div class="deportes">
            <label v-for="d in deportes" :key="d" class="deporte" :class="{ on: deporte === d }">
              <input v-model="deporte" type="radio" name="deporte" :value="d" class="solo-lector" />
              <Cancha :deporte="d" :pintada="deporte === d" />
              <b>{{ d }}</b>
            </label>
          </div>
        </fieldset>

        <div class="par">
          <div class="grupo" role="group" aria-labelledby="np-cuantas">
            <span id="np-cuantas" class="titulo">Cuántas</span>
            <div class="paso">
              <button type="button" class="btn icon" aria-label="Quitar una" :disabled="cantidad <= 1" @click="cambiar(-1)"><Minus :size="17" /></button>
              <b class="num" aria-live="polite">{{ cantidad }}</b>
              <button type="button" class="btn icon" aria-label="Añadir una" :disabled="cantidad >= MAX" @click="cambiar(1)"><Plus :size="17" /></button>
            </div>
          </div>
          <div class="grupo" role="group" aria-labelledby="np-techo">
            <span id="np-techo" class="titulo">Instalación</span>
            <div class="seg">
              <button type="button" :class="{ on: !cubierta }" :aria-pressed="!cubierta" @click="cubierta = false">Al aire libre</button>
              <button type="button" :class="{ on: cubierta }" :aria-pressed="cubierta" @click="cubierta = true">Cubierta</button>
            </div>
          </div>
          <div class="grupo" role="group" aria-labelledby="np-dur">
            <span id="np-dur" class="titulo">Cada reserva dura</span>
            <div class="seg">
              <button type="button" :class="{ on: duracion === 60 }" :aria-pressed="duracion === 60" @click="duracion = 60">60 min</button>
              <button type="button" :class="{ on: duracion === 90 }" :aria-pressed="duracion === 90" @click="duracion = 90">90 min</button>
            </div>
          </div>
        </div>

        <div class="grupo">
          <span class="titulo">Horario y precio</span>
          <template v-if="suyas.length">
            <ul class="tarifas">
              <li v-for="t in suyas" :key="t.id"><span class="grow"><b>{{ t.nombre }}</b> <span class="num">{{ resumenDias(t.dias) }}, {{ t.desde }}–{{ t.hasta }}</span></span><b class="num">{{ t.precioHora.toLocaleString('es-ES') }} €/h</b></li>
            </ul>
            <p class="hint">Salen de las tarifas del club. Después podrás cambiarlos en cada pista.</p>
          </template>
          <div v-else-if="tarifas" class="avisos" role="alert">
            <b>Falta una tarifa para {{ deporte.toLocaleLowerCase('es') }}</b>
            <p class="sub">Sin ella las pistas no tendrían horario ni precio. <RouterLink :to="{ path: '/tarifas/nueva', query: { deporte } }">Crear la tarifa</RouterLink></p>
          </div>
          <p v-else-if="!error" class="muted">Cargando tarifas…</p>
        </div>
      </div>

      <section class="previa" aria-labelledby="np-previa">
        <h2 id="np-previa">{{ cantidad === 1 ? 'Tu pista nueva' : `Tus ${cantidad} pistas nuevas` }}</h2>
        <ul class="plano" :class="{ una: cantidad === 1 }">
          <li v-for="(_, i) in nombres" :key="i">
            <Cancha :deporte="deporte" :cubierta="cubierta" :pintada="publicar" />
            <input v-model="nombres[i]" class="input" maxlength="120" :aria-label="`Nombre de la pista ${i + 1}`" :aria-invalid="!nombres[i].trim() || repetido(i)" :aria-describedby="!nombres[i].trim() || repetido(i) ? `np-mal-${i}` : undefined" />
            <p v-if="!nombres[i].trim() || repetido(i)" :id="`np-mal-${i}`" class="error-text">{{ repetido(i) ? 'Ya hay una pista con este nombre.' : 'Escribe un nombre.' }}</p>
          </li>
        </ul>

        <div class="cierre">
          <label class="publicar">
            <span class="grow"><b>Publicar al crear</b><small>{{ publicar ? 'Los jugadores podrán reservar enseguida.' : 'Los jugadores no las verán hasta que las publiques.' }}</small></span>
            <span class="switch"><input v-model="publicar" type="checkbox" role="switch" /></span>
          </label>
          <p v-if="error" class="error-text" role="alert">{{ error }} <button v-if="!tarifas" type="button" class="btn text s" @click="cargar">Reintentar</button></p>
          <button class="btn block" :disabled="ocupado || !suyas.length || nombresMal">{{ ocupado ? 'Creando…' : `${publicar ? 'Crear y publicar' : 'Crear'} ${cantidad === 1 ? 'pista' : `${cantidad} pistas`}` }}</button>
        </div>
      </section>
    </form>
  </main>
</template>
<style scoped>
.dos { display: grid; gap: 28px 36px; align-items: start; grid-template-columns: minmax(0, 1fr); }
.opciones { display: flex; flex-direction: column; gap: 28px; min-width: 0; }
fieldset { border: 0; margin: 0; padding: 0; min-width: 0; }
legend, .titulo { padding: 0; font-size: 15px; font-weight: 750; letter-spacing: -.015em; }
legend { margin-bottom: 10px; }
.grupo { display: flex; flex-direction: column; gap: 10px; }

.deportes { display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 10px; }
.deporte { position: relative; display: flex; flex-direction: column; gap: 4px; padding: 8px 8px 12px; border-radius: var(--radio); background: var(--superficie); box-shadow: inset 0 0 0 1px var(--borde-fuerte); text-align: center; cursor: pointer; transition: box-shadow .15s; }
.deporte:hover { box-shadow: inset 0 0 0 1px var(--texto-3); }
.deporte.on { box-shadow: inset 0 0 0 2px var(--lima); }
.deporte:has(:focus-visible) { outline: 2px solid var(--lima); outline-offset: 2px; }

.par { display: flex; flex-wrap: wrap; gap: 24px 28px; }
.paso { display: inline-flex; align-items: center; width: fit-content; border: 1px solid var(--borde-fuerte); border-radius: var(--radio-m); background: var(--superficie); }
.paso b { min-width: 34px; text-align: center; font-size: 17px; font-weight: 800; }
.par .seg { width: fit-content; }

.tarifas { list-style: none; margin: 0; padding: 0; }
.tarifas li { display: flex; align-items: baseline; gap: 16px; padding: 9px 0; border-bottom: 1px solid var(--borde); }
.tarifas li > span span { color: var(--texto-3); margin-left: 6px; }

.previa { display: flex; flex-direction: column; border-radius: var(--radio); background: var(--superficie-3); min-width: 0; }
.previa h2 { padding: 20px 20px 0; }
.plano { list-style: none; margin: 0; padding: 14px 20px 20px; display: grid; gap: 18px 16px; grid-template-columns: repeat(auto-fill, minmax(min(100%, 140px), 1fr)); }
.plano li { display: flex; flex-direction: column; gap: 8px; min-width: 0; }
.plano .input { text-align: center; font-weight: 700; }
.plano .input[aria-invalid='true'] { border-color: var(--rojo); }
.cierre { display: flex; flex-direction: column; gap: 14px; padding: 16px 20px 20px; border-top: 1px solid var(--borde-fuerte); border-radius: 0 0 var(--radio) var(--radio); background: var(--superficie-3); }
.publicar { display: flex; align-items: center; gap: 14px; cursor: pointer; }
.publicar small { display: block; color: var(--texto-2); font-size: 13px; }

.plano.una { grid-template-columns: minmax(0, 360px); justify-content: center; }

@media (min-width: 1100px) {
  .dos { grid-template-columns: minmax(0, 1fr) minmax(0, 400px); }
  .plano:not(.una) { grid-template-columns: repeat(2, minmax(0, 1fr)); }
  /* Con muchas pistas, el botón sigue a la vista. */
  .cierre { position: sticky; bottom: 0; }
}
/* Deja sitio al botón flotante para que no tape «Crear». */
@media (max-width: 860px) { .pagina { padding-bottom: 156px; } }
</style>
