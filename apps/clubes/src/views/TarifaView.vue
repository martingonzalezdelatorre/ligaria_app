<script setup lang="ts">
import { computed, ref, watch } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { ArrowLeft, Trash2 } from 'lucide-vue-next'
import { api, deportes, type Deporte, type Pista, type Tarifa } from '../api'
import SemanaTarifas from '../components/SemanaTarifas.vue'
import { medias } from '../horario'
import { avisar } from '../lib/estado'
import { letras, nombresDia, plantillas, quePisan, resumenDias, tarifaNueva, type TarifaNueva } from '../lib/tarifas'

const ACTUAL = '__actual'
const route = useRoute()
const router = useRouter()
// La misma página sirve para todas las tarifas: si cambia la ruta (otra tarifa, o «nueva»), se recarga.
const id = computed(() => route.params.id as string)
const esNueva = computed(() => id.value === 'nueva')

const todas = ref<Tarifa[]>([])
const pistas = ref<Pista[]>([])
const t = ref<TarifaNueva | null>(null)
const cargada = ref(false)
const titulo = ref('')
const error = ref('')
const ocupado = ref(false)
const confirmarBorrado = ref(false)

const resto = computed(() => todas.value.filter((o) => o.id !== id.value))
const pisadas = computed(() => (t.value ? quePisan(t.value, resto.value) : []))
const valida = computed(() => !!t.value && !!t.value.nombre.trim() && t.value.dias.length > 0 && t.value.desde < t.value.hasta && t.value.precioHora >= 0 && !pisadas.value.length)

async function cargar() {
  cargada.value = false
  error.value = ''
  confirmarBorrado.value = false
  t.value = null
  try {
    ;[todas.value, pistas.value] = await Promise.all([api.tarifas(), api.pistas()])
    if (esNueva.value) {
      const p = plantillas[Number(route.query.plantilla)]
      const dep = deportes.find((d) => d === route.query.deporte) ?? null
      t.value = p ? { ...p.t, dias: [...p.t.dias], deporte: dep } : tarifaNueva(todas.value, dep)
    } else {
      const { id: _, ...datos } = todas.value.find((x) => x.id === id.value) ?? ({} as Tarifa)
      if (!_) return void (error.value = 'Esa tarifa no existe.')
      t.value = { ...(datos as TarifaNueva), dias: [...(datos as TarifaNueva).dias] }
      titulo.value = t.value.nombre
    }
  } catch (e) {
    error.value = (e as Error).message
  } finally {
    cargada.value = true
  }
}

function alternar(d: number) {
  const x = t.value!
  x.dias = x.dias.includes(d) ? x.dias.filter((n) => n !== d) : [...x.dias, d].sort()
}
const usar = (i: number) => (t.value = { ...plantillas[i].t, dias: [...plantillas[i].t.dias], deporte: t.value?.deporte ?? null })
const opcionesDeporte: [Deporte | null, string][] = [[null, 'Todos'], ...deportes.map((d) => [d, d] as [Deporte, string])]

async function guardar(aplicar: boolean) {
  if (!valida.value || !t.value) return
  error.value = ''
  ocupado.value = true
  try {
    const nueva = { ...t.value, nombre: t.value.nombre.trim() }
    const lista = esNueva.value ? [...todas.value, nueva] : todas.value.map((o) => (o.id === id.value ? { ...nueva, id: id.value } : o))
    await api.guardarTarifas(lista)
    if (aplicar) {
      const r = await api.aplicarTarifas()
      avisar(`Tarifa guardada y aplicada a ${r.pistas} ${r.pistas === 1 ? 'pista' : 'pistas'}.`)
    } else avisar(esNueva.value ? 'Tarifa creada.' : 'Tarifa guardada.')
    await router.push('/tarifas')
  } catch (e) {
    error.value = (e as Error).message
  } finally {
    ocupado.value = false
  }
}

async function borrar() {
  ocupado.value = true
  try {
    await api.guardarTarifas(resto.value)
    avisar('Tarifa eliminada.')
    await router.push('/tarifas')
  } catch (e) {
    error.value = (e as Error).message
    confirmarBorrado.value = false
  } finally {
    ocupado.value = false
  }
}

watch(() => route.fullPath, () => route.path.startsWith('/tarifas/') && cargar(), { immediate: true })
</script>
<template>
  <main class="pagina ancha col">
    <RouterLink to="/tarifas" class="volver-enlace"><ArrowLeft :size="16" /> Tarifas</RouterLink>
    <div class="cabecera">
      <h1>{{ esNueva ? 'Nueva tarifa' : (titulo || 'Tarifa') }}</h1>
      <div v-if="t && esNueva" class="plantillas">
        <span class="sub">Empezar con</span>
        <button v-for="(p, i) in plantillas" :key="p.texto" type="button" class="atajo" @click="usar(i)">{{ p.texto }}</button>
      </div>
    </div>

    <p v-if="!cargada" class="muted">Cargando…</p>
    <p v-else-if="error && !t" class="error-text" role="alert">{{ error }}</p>

    <form v-if="t" class="card form" @submit.prevent="guardar(false)">
      <div class="campos">
        <div class="arriba">
          <div class="field grow">
            <label for="t-nombre">Nombre</label>
            <input id="t-nombre" v-model="t.nombre" class="input" maxlength="60" placeholder="Por ejemplo, Tardes" required autofocus />
          </div>
          <div class="field precio">
            <label for="t-precio">Precio por hora</label>
            <div class="con-unidad"><input id="t-precio" v-model.number="t.precioHora" class="input num" type="number" min="0" max="99999" step="0.5" required /><span>€</span></div>
          </div>
        </div>

        <div class="field">
          <span class="label" id="t-deporte">Deporte</span>
          <div class="seg" role="group" aria-labelledby="t-deporte">
            <button v-for="[valor, texto] in opcionesDeporte" :key="texto" type="button" :class="{ on: (t.deporte ?? null) === valor }" :aria-pressed="(t.deporte ?? null) === valor" @click="t.deporte = valor">{{ texto }}</button>
          </div>
        </div>

        <div class="field">
          <span class="label" id="t-dias">Días</span>
          <div class="dias" role="group" aria-labelledby="t-dias">
            <button v-for="(l, d) in letras" :key="l" type="button" class="dia" :class="{ on: t.dias.includes(d + 1) }" :aria-pressed="t.dias.includes(d + 1)" :aria-label="nombresDia[d]" @click="alternar(d + 1)">{{ l }}</button>
          </div>
        </div>

        <div class="horas">
          <div class="field">
            <label for="t-desde">Desde</label>
            <select id="t-desde" v-model="t.desde" class="select"><option v-for="m in medias.slice(0, 48)" :key="m" :value="m">{{ m }}</option></select>
          </div>
          <div class="field">
            <label for="t-hasta">Hasta</label>
            <select id="t-hasta" v-model="t.hasta" class="select"><option v-for="m in medias.slice(1)" :key="m" :value="m">{{ m }}</option></select>
          </div>
          <label class="interruptor">
            <span class="switch"><input v-model="t.disponible" type="checkbox" role="switch" /></span>
            <span><b>Se puede reservar</b></span>
          </label>
        </div>

        <p class="resumen-final sub">{{ t.deporte ? `Pistas de ${t.deporte}; manda sobre las tarifas de todos los deportes` : 'Pistas de todos los deportes' }} · {{ resumenDias(t.dias) || 'sin días' }} · {{ t.desde }}–{{ t.hasta }}</p>
      </div>

      <div class="avisos" v-if="pisadas.length" role="alert">
        <b>Se pisa con otra tarifa</b>
        <p class="sub">
          <template v-for="(o, i) in pisadas" :key="o.id"><RouterLink :to="`/tarifas/${o.id}`">{{ o.nombre }}</RouterLink> ({{ o.deporte ?? 'todos los deportes' }}, {{ resumenDias(o.dias) }}, {{ o.desde }}–{{ o.hasta }})<template v-if="i < pisadas.length - 1">, </template></template>.
          Cambia los días, las horas o el deporte para guardar.
        </p>
      </div>
      <p v-if="error" class="error-text" role="alert">{{ error }}</p>

      <div class="pie">
        <button class="btn" :disabled="ocupado || !valida">{{ ocupado ? 'Guardando…' : 'Guardar' }}</button>
        <button v-if="pistas.length" type="button" class="btn ghost" :disabled="ocupado || !valida" @click="guardar(true)">Guardar y aplicar a las pistas</button>
        <RouterLink to="/tarifas" class="btn text">Cancelar</RouterLink>
        <span class="spacer" />
        <template v-if="!esNueva">
          <button v-if="!confirmarBorrado" type="button" class="btn icon danger" aria-label="Eliminar tarifa" title="Eliminar tarifa" @click="confirmarBorrado = true"><Trash2 :size="18" /></button>
          <template v-else>
            <button type="button" class="btn danger" :disabled="ocupado" @click="borrar">Sí, eliminar</button>
            <button type="button" class="btn text" @click="confirmarBorrado = false">No</button>
          </template>
        </template>
      </div>
    </form>

    <section v-if="t" class="card semana" aria-labelledby="t-semana">
      <div class="semana-cab">
        <h2 id="t-semana">Así queda tu semana</h2>
        <p class="sub">{{ resto.length ? 'En color pleno, esta tarifa; en suave, las demás.' : 'Se actualiza mientras editas.' }}</p>
      </div>
      <SemanaTarifas :tarifas="[...resto, { ...t, id: ACTUAL }]" :px="0.5" :resaltar="ACTUAL" />
    </section>
  </main>
</template>
<style scoped>
.ancha { max-width: 980px; }
.cabecera { display: flex; align-items: center; justify-content: space-between; gap: 12px 24px; flex-wrap: wrap; }
.cabecera h1 { margin: 0; }
.plantillas { display: flex; flex-wrap: wrap; align-items: center; gap: 8px; }
.atajo { border: 1px solid var(--borde-fuerte); background: var(--superficie); border-radius: 999px; padding: 4px 12px; font-size: 13px; font-weight: 650; color: var(--texto-2); }
.atajo:hover { border-color: var(--lima); color: var(--lima); background: var(--lima-suave); }
.form { display: flex; flex-direction: column; gap: 20px; padding: 22px 24px; }
.campos { display: grid; grid-template-columns: minmax(0, 1fr); gap: 18px 32px; align-items: start; }
@media (min-width: 760px) { .campos { grid-template-columns: minmax(0, 1fr) minmax(0, 1fr); } }
.semana { display: flex; flex-direction: column; gap: 16px; padding: 22px 24px; }
.semana-cab { display: flex; align-items: baseline; justify-content: space-between; gap: 4px 16px; flex-wrap: wrap; }
@media (max-width: 600px) { .form, .semana { padding: 18px 14px; } }
.arriba { display: flex; gap: 14px; align-items: flex-end; }
.arriba .grow { flex: 1 1 auto; min-width: 0; }
.precio { width: 150px; }
.con-unidad { position: relative; }
.con-unidad .input { height: 42px; padding-block: 0; padding-right: 34px; font-size: 17px; font-weight: 800; }
.con-unidad span { position: absolute; right: 14px; top: 50%; transform: translateY(-50%); color: var(--texto-3); font-weight: 650; }
.dias { display: flex; gap: 6px; }
.dia { flex: 1 1 0; max-width: 46px; height: 40px; border-radius: 10px; border: 1px solid var(--borde-fuerte); background: var(--superficie); font-weight: 750; color: var(--texto-3); transition: .15s; }
.dia:hover { border-color: var(--lima); color: var(--lima); }
.dia.on { background: var(--lima); border-color: var(--lima); color: #fff; }
.horas { display: grid; grid-template-columns: 1fr 1fr; gap: 14px; align-items: end; }
.interruptor { grid-column: 1 / -1; display: flex; align-items: center; gap: 12px; cursor: pointer; }
.resumen-final { margin: 0; grid-column: 1 / -1; }
.pie { display: flex; align-items: center; gap: 10px; flex-wrap: wrap; padding-top: 16px; border-top: 1px solid var(--borde); }
</style>
