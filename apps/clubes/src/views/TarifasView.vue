<script setup lang="ts">
import { computed, onMounted, ref } from 'vue'
import { ChevronRight, Plus, Tags } from 'lucide-vue-next'
import { api, deportes, type Deporte, type Pista, type Tarifa } from '../api'
import SemanaTarifas from '../components/SemanaTarifas.vue'
import { avisar } from '../lib/estado'
import { aplicaA, letras, plantillas, resumenDias } from '../lib/tarifas'

const tarifas = ref<Tarifa[] | null>(null)
const pistas = ref<Pista[]>([])
const error = ref('')
const confirmar = ref(false)
const aplicando = ref(false)

// Entre semana primero y, dentro de cada grupo, por hora: se lee la semana de arriba abajo.
const filtro = ref<Deporte | null>(null)
// El filtro por deporte solo aparece cuando hay tarifas distintas por deporte.
const hayPorDeporte = computed(() => (tarifas.value ?? []).some((t) => t.deporte))
const cuenta = (d: Deporte | null) => (tarifas.value ?? []).filter((t) => !d || aplicaA(t, d)).length
// Solo los deportes con tarifa propia, o con pistas, merecen botón.
const deportesFiltro = computed(() => deportes.filter((d) => (tarifas.value ?? []).some((t) => t.deporte === d) || pistas.value.some((p) => p.deporte === d)))
const visibles = computed(() => (tarifas.value ?? []).filter((t) => !filtro.value || aplicaA(t, filtro.value)))
const ordenadas = computed(() => [...visibles.value].sort((a, b) => (a.dias[0] ?? 9) - (b.dias[0] ?? 9) || a.desde.localeCompare(b.desde)))

async function cargar() {
  error.value = ''
  try {
    ;[tarifas.value, pistas.value] = await Promise.all([api.tarifas(), api.pistas()])
  } catch (e) {
    error.value = (e as Error).message
  }
}

async function aplicar() {
  aplicando.value = true
  try {
    const r = await api.aplicarTarifas()
    avisar(`Tarifas aplicadas a ${r.pistas} ${r.pistas === 1 ? 'pista' : 'pistas'}.`)
    confirmar.value = false
  } catch (e) {
    avisar((e as Error).message, 'error')
  } finally {
    aplicando.value = false
  }
}

onMounted(cargar)
</script>
<template>
  <main class="pagina col">
    <div class="encabezado">
      <div>
        <h1>Tarifas</h1>
        <p class="sub">El precio por hora según el día y la franja. Se ponen solos en cada pista.</p>
      </div>
      <RouterLink v-if="tarifas?.length" :to="filtro ? { path: '/tarifas/nueva', query: { deporte: filtro } } : '/tarifas/nueva'" class="btn"><Plus :size="18" /> Nueva tarifa</RouterLink>
    </div>

    <p v-if="error" class="error-text" role="alert">{{ error }}</p>
    <div v-if="!tarifas && !error" class="card flat"><i class="skeleton carga" /></div>

    <!-- Sin tarifas: se empieza con una plantilla -->
    <section v-else-if="tarifas && !tarifas.length" class="card vacia">
      <span class="icono"><Tags :size="20" /></span>
      <h2>Aún no hay tarifas</h2>
      <p class="sub">Empieza con una de estas y solo tendrás que ajustar el precio.</p>
      <ul class="inicio">
        <li v-for="(p, i) in plantillas" :key="p.texto">
          <RouterLink :to="`/tarifas/nueva?plantilla=${i}`"><b>{{ p.texto }}</b><small>{{ p.ayuda }}</small><ChevronRight :size="17" /></RouterLink>
        </li>
      </ul>
      <RouterLink to="/tarifas/nueva" class="btn text">Crear una desde cero</RouterLink>
    </section>

    <template v-else-if="tarifas">
      <div v-if="hayPorDeporte" class="seg" role="group" aria-label="Filtrar por deporte">
        <button :class="{ on: !filtro }" :aria-pressed="!filtro" @click="filtro = null">Todas <small class="num">{{ cuenta(null) }}</small></button>
        <button v-for="d in deportesFiltro" :key="d" :class="{ on: filtro === d }" :aria-pressed="filtro === d" @click="filtro = d">{{ d }} <small class="num">{{ cuenta(d) }}</small></button>
      </div>
      <div class="dos">
      <div class="col izq">
      <section class="card flat">
        <ul class="lista">
          <li v-for="t in ordenadas" :key="t.id">
            <RouterLink :to="`/tarifas/${t.id}`" class="fila" :class="{ cerrada: !t.disponible }">
              <span class="semana" aria-hidden="true"><i v-for="(l, d) in letras" :key="l" :class="{ on: t.dias.includes(d + 1) }">{{ l }}</i></span>
              <span class="texto">
                <b class="ellipsis">{{ t.nombre }} <span v-if="t.deporte" class="chip deporte">{{ t.deporte }}</span><span v-else-if="hayPorDeporte" class="chip gris deporte">Todos los deportes</span></b>
                <small class="num">{{ resumenDias(t.dias) }} · {{ t.desde }}–{{ t.hasta }}</small>
              </span>
              <span v-if="t.disponible" class="precio num"><b>{{ t.precioHora.toLocaleString('es-ES') }}</b> €<small>/h</small></span>
              <span v-else class="chip gris">No reservable</span>
              <ChevronRight :size="18" class="flecha" />
            </RouterLink>
          </li>
        </ul>
        <p v-if="!ordenadas.length" class="vacio-filtro sub">No hay tarifas para {{ filtro }}. Las de «todos los deportes» también cuentan; crea una para este deporte.</p>
      </section>

      <section v-if="pistas.length" class="aplicar">
        <div class="grow">
          <h3>Ponerlas en las pistas</h3>
          <p class="sub">{{ confirmar ? `Se sustituirán los horarios actuales de ${pistas.length === 1 ? 'tu pista' : `tus ${pistas.length} pistas`}.` : 'Los cambios de las tarifas no afectan a las pistas hasta que las apliques.' }}</p>
        </div>
        <template v-if="!confirmar"><button class="btn ghost" @click="confirmar = true">Aplicar a {{ pistas.length === 1 ? 'mi pista' : `mis ${pistas.length} pistas` }}</button></template>
        <template v-else>
          <button class="btn" :disabled="aplicando" @click="aplicar">{{ aplicando ? 'Aplicando…' : 'Sí, aplicar' }}</button>
          <button class="btn text" @click="confirmar = false">Cancelar</button>
        </template>
      </section>
      </div>
      <aside class="card semana-card">
        <div class="seccion-cab"><div class="grow"><h2>Tu semana</h2><p>Pulsa una franja para editarla.</p></div></div>
        <SemanaTarifas :tarifas="tarifas" :filtro="filtro" />
      </aside>
      </div>
    </template>
  </main>
</template>
<style scoped>
.dos { display: grid; gap: 20px; align-items: start; grid-template-columns: minmax(0, 1fr); }
.izq { gap: 16px; }
.semana-card { padding: 20px; }
@media (min-width: 1180px) {
  .dos { grid-template-columns: minmax(0, 1fr) minmax(0, 1.15fr); }
  .semana-card { position: sticky; top: 20px; }
}
.carga { display: block; height: 200px; border-radius: 0; }

.lista { list-style: none; margin: 0; padding: 0; }
.lista li + li { border-top: 1px solid var(--borde); }
.fila { display: flex; align-items: center; gap: 18px; padding: 16px 20px; color: var(--texto); transition: background .15s; }
.fila:hover { background: var(--superficie-2); text-decoration: none; }
.fila:hover .flecha { color: var(--lima); transform: translateX(2px); }
.semana { display: flex; gap: 3px; flex: none; }
.semana i { width: 20px; height: 22px; display: grid; place-items: center; border-radius: 6px; font-style: normal; font-size: 10.5px; font-weight: 750; color: #98a2b3; background: var(--superficie-2); }
.semana i.on { background: var(--lima); color: #fff; }
.texto { flex: 1; min-width: 0; display: flex; flex-direction: column; }
.texto b { font-size: 15.5px; }
.chip.deporte { margin-left: 6px; vertical-align: 1px; font-size: 11.5px; padding: 1px 8px; }
.texto small { color: var(--texto-3); font-size: 13px; font-weight: 500; }
.precio { white-space: nowrap; color: var(--texto-3); font-weight: 700; }
.precio b { font-size: 22px; letter-spacing: -.03em; color: var(--texto); }
.precio small { font-weight: 600; }
.fila.cerrada .texto, .fila.cerrada .semana { opacity: .55; }
.flecha { flex: none; color: var(--borde-fuerte); transition: .15s; }

.seg small { margin-left: 4px; opacity: .6; font-weight: 700; }
.vacio-filtro { padding: 22px 20px; }
.aplicar { display: flex; align-items: center; gap: 12px; flex-wrap: wrap; padding: 16px 20px; border-radius: var(--radio); background: var(--lima-suave); }
.aplicar h3 { font-size: 15px; }

.vacia { display: flex; flex-direction: column; align-items: center; text-align: center; gap: 8px; padding: 36px 24px 28px; }
.inicio { list-style: none; margin: 14px 0 6px; padding: 0; width: min(100%, 420px); border: 1px solid var(--borde); border-radius: 12px; overflow: hidden; text-align: left; }
.inicio li + li { border-top: 1px solid var(--borde); }
.inicio a { display: grid; grid-template-columns: 1fr auto; column-gap: 12px; align-items: center; padding: 12px 16px; color: var(--texto); }
.inicio a:hover { background: var(--superficie-2); text-decoration: none; }
.inicio small { grid-column: 1; color: var(--texto-3); font-size: 13px; }
.inicio svg { grid-column: 2; grid-row: 1 / span 2; color: var(--texto-3); }

@media (max-width: 600px) {
  .fila { flex-wrap: wrap; gap: 8px 12px; padding: 14px 16px; }
  .semana { order: 3; width: 100%; }
  .texto { flex-basis: calc(100% - 120px); }
}
</style>
