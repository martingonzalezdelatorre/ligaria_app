<script setup lang="ts">
import { computed, onMounted, ref } from 'vue'
import { useRouter } from 'vue-router'
import { ArrowUpRight, Clock, Euro, LayoutGrid, Plus, Sun } from 'lucide-vue-next'
import { api, type DatosPista, type Pista } from '../api'
import Cabecera from '../components/Cabecera.vue'
import Cancha from '../components/Cancha.vue'
import FormPista from '../components/FormPista.vue'

const router = useRouter()
const pistas = ref<Pista[] | null>(null)
const nueva = ref<DatosPista | null>(null)
const error = ref('')
const guardando = ref(false)
const filtro = ref<'todas' | 'publicadas' | 'borrador'>('todas')

const visibles = computed(() => (pistas.value ?? []).filter((p) => filtro.value === 'todas' || (filtro.value === 'publicadas') === p.activa))
const publicadas = computed(() => (pistas.value ?? []).filter((p) => p.activa).length)
const precioMedio = computed(() => {
  const l = pistas.value ?? []
  return l.length ? Math.round((l.reduce((s, p) => s + p.precioHora, 0) / l.length) * 10) / 10 : 0
})
const tono = (d: string) => (d === 'Tenis' ? 'arcilla' : d === 'Pickleball' ? 'turquesa' : 'esmeralda')

const vacia = (): DatosPista => ({ nombre: '', deporte: 'Pádel', cubierta: false, duracionMin: 90, precioHora: 20, latitud: null, longitud: null, activa: false })

async function cargar() {
  error.value = ''
  try {
    pistas.value = await api.pistas()
  } catch (e) {
    error.value = (e as Error).message
  }
}

async function crear() {
  if (!nueva.value) return
  error.value = ''
  guardando.value = true
  try {
    const { id } = await api.crearPista(nueva.value)
    await router.push({ path: `/pistas/${id}`, query: { ver: 'horarios' } })
  } catch (e) {
    error.value = (e as Error).message
  } finally {
    guardando.value = false
  }
}

onMounted(cargar)
</script>
<template>
  <Cabecera />
  <main class="pagina col gap-l">
    <div class="encabezado">
      <div>
        <p class="sobre">Tu club</p>
        <h1>Pistas</h1>
        <p class="sub">Publica una pista y pon sus horarios para que los jugadores puedan reservarla.</p>
      </div>
      <button v-if="!nueva" class="btn" @click="nueva = vacia()"><Plus :size="18" /> Nueva pista</button>
    </div>
    <form v-if="nueva" class="card seccion" @submit.prevent="crear">
      <h2>Nueva pista</h2>
      <FormPista v-model="nueva" />
      <div class="row wrap">
        <button class="btn" :disabled="guardando">{{ guardando ? 'Creando…' : 'Crear y poner horarios' }}</button>
        <button type="button" class="btn text" @click="nueva = null">Cancelar</button>
      </div>
    </form>
    <p v-if="error" class="error-text" role="alert">{{ error }}</p>
    <p v-if="!pistas && !error" class="muted">Cargando…</p>

    <div v-if="pistas?.length" class="resumen">
      <div class="metrica">
        <span class="icono"><LayoutGrid :size="19" /></span>
        <div><b>{{ pistas.length }}</b><span>{{ pistas.length === 1 ? 'pista' : 'pistas' }} en total</span></div>
      </div>
      <div class="metrica">
        <span class="icono ok"><Sun :size="19" /></span>
        <div><b>{{ publicadas }}</b><span>visibles para jugadores</span></div>
      </div>
      <div class="metrica">
        <span class="icono"><Euro :size="19" /></span>
        <div><b>{{ precioMedio.toLocaleString("es-ES") }} €</b><span>precio medio / hora</span></div>
      </div>
      <div class="seg filtro" role="group" aria-label="Filtrar pistas">
        <button :class="{ on: filtro === 'todas' }" @click="filtro = 'todas'">Todas</button>
        <button :class="{ on: filtro === 'publicadas' }" @click="filtro = 'publicadas'">Publicadas</button>
        <button :class="{ on: filtro === 'borrador' }" @click="filtro = 'borrador'">Sin publicar</button>
      </div>
    </div>

    <div v-else-if="pistas && !pistas.length && !nueva" class="vacio">
      <span class="icono"><LayoutGrid :size="26" /></span>
      <h3>Todavía no hay pistas</h3>
      <p>Los jugadores verán tu club cuando publiques la primera.</p>
      <button class="btn mt-s" @click="nueva = vacia()"><Plus :size="18" /> Crear la primera pista</button>
    </div>

    <div v-if="pistas?.length" class="galeria">
      <RouterLink v-for="(p, i) in visibles" :key="p.id" :to="`/pistas/${p.id}`" class="pista aparece" :class="[tono(p.deporte), { off: !p.activa }]" :style="{ animationDelay: i * 60 + 'ms' }">
        <div class="portada">
          <span class="insignia">{{ p.deporte }}</span>
          <span class="sello" :class="p.activa ? 'on' : 'off'"><i />{{ p.activa ? 'Publicada' : 'Sin publicar' }}</span>
          <Cancha :deporte="p.deporte" class="dibujo" />
        </div>
        <div class="cuerpo">
          <div class="fila">
            <h3 class="ellipsis">{{ p.nombre }}</h3>
            <span class="precio"><b>{{ p.precioHora }}</b> €<small>/h</small></span>
          </div>
          <div class="datos">
            <span><Clock :size="15" /> {{ p.duracionMin }} min</span>
            <span v-if="p.cubierta"><Sun :size="15" /> Cubierta</span>
            <span v-else>Al aire libre</span>
          </div>
          <span class="gestionar">Gestionar horarios <ArrowUpRight :size="16" /></span>
        </div>
      </RouterLink>
      <p v-if="!visibles.length" class="muted sin-resultados">No hay pistas en este filtro.</p>
    </div>
  </main>
</template>
<style scoped>
.resumen { display: flex; flex-wrap: wrap; align-items: center; gap: 12px; }
.metrica { display: flex; align-items: center; gap: 12px; padding: 12px 18px 12px 12px; border-radius: 18px; background: var(--superficie); box-shadow: var(--sombra-tarjeta); }
.metrica b { display: block; font-size: 20px; font-weight: 900; letter-spacing: -.03em; line-height: 1.1; }
.metrica span:not(.icono) { font-size: 12.5px; color: var(--texto-3); font-weight: 600; }
.icono.ok { background: rgba(46, 139, 103, .16); color: var(--menta); }
.filtro { margin-left: auto; }

.galeria { display: grid; gap: 20px; grid-template-columns: repeat(auto-fill, minmax(min(100%, 300px), 1fr)); }
.pista { --a: #0b4a35; --b: #2e8b67; display: flex; flex-direction: column; overflow: hidden; border-radius: 24px; background: var(--superficie); color: var(--texto); box-shadow: var(--sombra-tarjeta); transition: transform .22s cubic-bezier(.2, .8, .2, 1), box-shadow .22s; }
.pista:hover { text-decoration: none; transform: translateY(-5px); box-shadow: 0 22px 44px rgba(16, 42, 32, .2); }
.pista.esmeralda { --a: #0b4a35; --b: #2e8b67; }
.pista.arcilla { --a: #a8431f; --b: #f0683a; }
.pista.turquesa { --a: #0b5963; --b: #2ba5a0; }

.portada { position: relative; height: 150px; padding: 14px; color: rgba(255, 255, 255, .5); overflow: hidden; background: radial-gradient(90% 120% at 100% 0, rgba(255, 255, 255, .22), transparent 55%), linear-gradient(135deg, var(--a), var(--b)); }
.pista.off .portada { filter: saturate(.35) brightness(1.04); }
.dibujo { position: absolute; inset: 22px 18px 6px; width: calc(100% - 36px); height: calc(100% - 28px); transition: transform .4s cubic-bezier(.2, .8, .2, 1); }
.pista:hover .dibujo { transform: scale(1.06) rotate(-1.5deg); }
.insignia, .sello { position: relative; z-index: 1; display: inline-flex; align-items: center; gap: 6px; padding: 5px 12px; border-radius: 999px; font-size: 12px; font-weight: 800; backdrop-filter: blur(8px); }
.insignia { background: rgba(255, 255, 255, .2); color: #fff; border: 1px solid rgba(255, 255, 255, .3); }
.sello { position: absolute; top: 14px; right: 14px; background: rgba(255, 255, 255, .92); color: var(--texto-2); }
.sello i { width: 8px; height: 8px; border-radius: 50%; background: var(--texto-3); }
.sello.on { color: var(--menta); }
.sello.on i { background: #2fcf8b; box-shadow: 0 0 0 4px rgba(47, 207, 139, .25); }

.cuerpo { display: flex; flex-direction: column; gap: 10px; padding: 16px 18px 18px; }
.fila { display: flex; align-items: baseline; justify-content: space-between; gap: 12px; }
.fila h3 { font-size: 19px; }
.precio { white-space: nowrap; font-weight: 800; color: var(--lima); }
.precio b { font-size: 22px; letter-spacing: -.03em; }
.precio small { color: var(--texto-3); font-weight: 700; }
.datos { display: flex; flex-wrap: wrap; gap: 14px; font-size: 13px; color: var(--texto-3); font-weight: 600; }
.datos span { display: inline-flex; align-items: center; gap: 5px; }
.gestionar { display: inline-flex; align-items: center; gap: 4px; margin-top: 4px; padding-top: 12px; border-top: 1px solid var(--borde); font-size: 13.5px; font-weight: 800; color: var(--lima); }
.gestionar svg { transition: transform .2s; }
.pista:hover .gestionar svg { transform: translate(3px, -3px); }
.sin-resultados { grid-column: 1 / -1; }
@media (max-width: 640px) { .filtro { margin-left: 0; width: 100%; } }
</style>
