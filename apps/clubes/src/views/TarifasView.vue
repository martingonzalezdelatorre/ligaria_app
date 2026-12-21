<script setup lang="ts">
import { computed, onMounted, ref } from 'vue'
import { Check, Plus, Sparkles, Trash2, Wand2 } from 'lucide-vue-next'
import { api, type Pista, type Tarifa } from '../api'
import Cabecera from '../components/Cabecera.vue'
import { medias } from '../horario'

const letras = ['L', 'M', 'X', 'J', 'V', 'S', 'D']
const nombresDia = ['Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo']

const tarifas = ref<Tarifa[] | null>(null)
const pistas = ref<Pista[]>([])
const sucio = ref(false)
const guardando = ref(false)
const error = ref('')
const aviso = ref('')

/** Plantillas habituales: un clic crea la tarifa con sus días y horas puestos. */
const plantillas: { texto: string; t: Omit<Tarifa, 'id'> }[] = [
  { texto: 'Mañana entre semana', t: { nombre: 'Mañana', dias: [1, 2, 3, 4, 5], desde: '09:00', hasta: '17:00', precioHora: 16, disponible: true } },
  { texto: 'Tarde entre semana', t: { nombre: 'Tarde', dias: [1, 2, 3, 4, 5], desde: '17:00', hasta: '23:00', precioHora: 24, disponible: true } },
  { texto: 'Fin de semana', t: { nombre: 'Fin de semana', dias: [6, 7], desde: '09:00', hasta: '23:00', precioHora: 28, disponible: true } },
]

const nuevaVacia = (): Omit<Tarifa, 'id'> => ({ nombre: '', dias: [1, 2, 3, 4, 5], desde: '09:00', hasta: '23:00', precioHora: 20, disponible: true })

async function cargar() {
  error.value = ''
  try {
    ;[tarifas.value, pistas.value] = await Promise.all([api.tarifas(), api.pistas()])
  } catch (e) {
    error.value = (e as Error).message
  }
}

function anadir(t: Omit<Tarifa, 'id'> = nuevaVacia()) {
  tarifas.value = [...(tarifas.value ?? []), { ...t, dias: [...t.dias] }]
  cambio()
}
const quitar = (i: number) => {
  tarifas.value = tarifas.value!.filter((_, k) => k !== i)
  cambio()
}
function cambio() {
  sucio.value = true
  aviso.value = ''
}
function alternar(t: Tarifa, d: number) {
  t.dias = t.dias.includes(d) ? t.dias.filter((x) => x !== d) : [...t.dias, d].sort()
  cambio()
}
const resumenDias = (dias: number[]) => {
  const d = [...dias].sort()
  if (d.length === 7) return 'Todos los días'
  if (d.join() === '1,2,3,4,5') return 'Lunes a viernes'
  if (d.join() === '6,7') return 'Sábado y domingo'
  return d.map((x) => nombresDia[x - 1].slice(0, 3)).join(', ') || 'Sin días'
}

/** Mismo día y horas que se pisan entre dos tarifas: se avisa antes de guardar. */
const solapes = computed(() => {
  const l = tarifas.value ?? []
  const out: string[] = []
  for (let i = 0; i < l.length; i++)
    for (let j = i + 1; j < l.length; j++) {
      const comun = l[i].dias.filter((d) => l[j].dias.includes(d))
      if (comun.length && l[i].desde < l[j].hasta && l[j].desde < l[i].hasta) out.push(`«${l[i].nombre || 'Sin nombre'}» y «${l[j].nombre || 'Sin nombre'}» se pisan.`)
    }
  return out
})
const valida = computed(() => (tarifas.value ?? []).every((t) => t.nombre.trim() && t.dias.length && t.desde < t.hasta && t.precioHora >= 0) && !solapes.value.length)

async function guardar(aplicar: boolean) {
  error.value = aviso.value = ''
  guardando.value = true
  try {
    tarifas.value = await api.guardarTarifas(tarifas.value!.map((t) => ({ ...t, nombre: t.nombre.trim() })))
    sucio.value = false
    if (aplicar) {
      const r = await api.aplicarTarifas()
      aviso.value = `Tarifas guardadas y aplicadas a ${r.pistas} ${r.pistas === 1 ? 'pista' : 'pistas'}.`
    } else aviso.value = 'Tarifas guardadas.'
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
  <main class="pagina col">
    <div class="encabezado">
      <div>
        <p class="sobre">Tu club</p>
        <h1>Tarifas</h1>
        <p class="sub">Define tus precios una sola vez. Se ponen solos en cada pista, y en las que crees de aquí en adelante.</p>
      </div>
      <button class="btn" @click="anadir()"><Plus :size="18" /> Nueva tarifa</button>
    </div>

    <p v-if="!tarifas && !error" class="muted">Cargando…</p>
    <p v-if="error" class="error-text" role="alert">{{ error }}</p>

    <template v-if="tarifas">
      <section class="plantillas card">
        <span class="icono"><Wand2 :size="20" /></span>
        <div class="grow">
          <h3>Empieza con una plantilla</h3>
          <p class="sub">Un clic añade la tarifa con días y horas ya puestos; solo ajustas el precio.</p>
        </div>
        <div class="row wrap gap-s">
          <button v-for="p in plantillas" :key="p.texto" class="btn outline s" @click="anadir(p.t)"><Plus :size="15" /> {{ p.texto }}</button>
        </div>
      </section>

      <div v-if="!tarifas.length" class="vacio">
        <span class="icono"><Sparkles :size="26" /></span>
        <h3>Aún no hay tarifas</h3>
        <p>Crea una tarifa o usa una plantilla. Después podrás aplicarla a todas tus pistas de una vez.</p>
      </div>

      <TransitionGroup name="lista" tag="div" class="tarifas">
        <article v-for="(t, i) in tarifas" :key="t.id ?? `n${i}-${t.nombre}`" class="tarifa card">
          <div class="cab">
            <input v-model="t.nombre" class="input nombre" placeholder="Nombre de la tarifa" maxlength="60" aria-label="Nombre" @input="cambio" />
            <label class="precio">
              <input v-model.number="t.precioHora" class="input" type="number" min="0" max="99999" step="0.5" aria-label="Precio por hora" :disabled="!t.disponible" @input="cambio" />
              <span>€/h</span>
            </label>
            <button class="btn icon danger" type="button" :aria-label="`Quitar ${t.nombre || 'tarifa'}`" @click="quitar(i)"><Trash2 :size="18" /></button>
          </div>
          <div class="dias" role="group" aria-label="Días">
            <button v-for="(l, d) in letras" :key="l" type="button" class="dia" :class="{ on: t.dias.includes(d + 1) }" :aria-pressed="t.dias.includes(d + 1)" :aria-label="nombresDia[d]" @click="alternar(t, d + 1)">{{ l }}</button>
            <span class="resumen sub">{{ resumenDias(t.dias) }}</span>
          </div>
          <div class="row wrap">
            <div class="field horas">
              <label>Desde</label>
              <select v-model="t.desde" class="select" @change="cambio"><option v-for="m in medias.slice(0, 48)" :key="m" :value="m">{{ m }}</option></select>
            </div>
            <div class="field horas">
              <label>Hasta</label>
              <select v-model="t.hasta" class="select" @change="cambio"><option v-for="m in medias.slice(1)" :key="m" :value="m">{{ m }}</option></select>
            </div>
            <label class="check libre"><input v-model="t.disponible" type="checkbox" @change="cambio" /> Se puede reservar</label>
          </div>
        </article>
      </TransitionGroup>

      <p v-for="s in solapes" :key="s" class="error-text" role="alert">{{ s }} Cambia los días o las horas.</p>

      <div class="barra card">
        <div class="grow">
          <b v-if="sucio">Hay cambios sin guardar</b>
          <b v-else-if="aviso" class="ok"><Check :size="16" /> {{ aviso }}</b>
          <b v-else>{{ tarifas.length }} {{ tarifas.length === 1 ? 'tarifa' : 'tarifas' }}</b>
          <p class="sub">Al aplicarlas se sustituyen los horarios de {{ pistas.length === 1 ? 'tu pista' : `tus ${pistas.length} pistas` }}.</p>
        </div>
        <button class="btn ghost" :disabled="guardando || !sucio || !valida" @click="guardar(false)">Guardar</button>
        <button class="btn" :disabled="guardando || !tarifas.length || !valida || !pistas.length" @click="guardar(true)">{{ guardando ? 'Aplicando…' : 'Guardar y aplicar a todas' }}</button>
      </div>
    </template>
  </main>
</template>
<style scoped>
.plantillas { display: flex; align-items: center; gap: 16px; flex-wrap: wrap; padding: 18px 20px; background: linear-gradient(135deg, #f1f8f4, #ffffff); }
.tarifas { display: flex; flex-direction: column; gap: 14px; }
.tarifa { display: flex; flex-direction: column; gap: 14px; padding: 18px 20px; border-left: 5px solid var(--menta); }
.cab { display: flex; align-items: center; gap: 12px; }
.nombre { flex: 1; font-weight: 800; font-size: 16px; }
.precio { display: flex; align-items: center; gap: 8px; font-weight: 800; color: var(--texto-2); }
.precio .input { width: 96px; text-align: right; font-weight: 900; font-size: 17px; color: var(--lima); }
.dias { display: flex; align-items: center; gap: 6px; flex-wrap: wrap; }
.dia { width: 38px; height: 38px; border-radius: 12px; border: 1px solid var(--borde); background: var(--superficie); font-weight: 800; color: var(--texto-3); transition: .15s; }
.dia:hover { border-color: var(--borde-fuerte); color: var(--texto); }
.dia.on { background: var(--lima); border-color: var(--lima); color: #fff; box-shadow: 0 3px 10px rgba(15, 92, 66, .28); }
.resumen { margin-left: 8px; }
.horas { width: 120px; }
.libre { margin-left: auto; }
.barra { position: sticky; bottom: 16px; z-index: 5; display: flex; align-items: center; gap: 12px; flex-wrap: wrap; padding: 14px 18px; box-shadow: 0 14px 40px rgba(16, 42, 32, .2); border: 1px solid var(--borde); }
.barra .ok { display: inline-flex; align-items: center; gap: 6px; color: var(--menta); }
.lista-enter-active, .lista-leave-active { transition: all .25s ease; }
.lista-enter-from, .lista-leave-to { opacity: 0; transform: translateY(10px) scale(.98); }
@media (max-width: 640px) { .libre { margin-left: 0; } .cab { flex-wrap: wrap; } .nombre { flex-basis: 100%; } }
</style>
