<script setup lang="ts">
import { computed, onMounted, ref } from 'vue'
import { Tags } from 'lucide-vue-next'
import { api, type Pista } from '../api'
import { aFranjas, deFranjas, dias, hora, medias, pintar, semanaVacia, sobrante, type Celda, type Semana } from '../horario'

const props = defineProps<{ pista: Pista; otras: Pista[] }>()
const emit = defineEmits<{ guardado: []; cambios: [boolean] }>()

const semana = ref<Semana>(semanaVacia())
const cargado = ref(false)
const sucio = ref(false)
const error = ref('')
const aviso = ref('')
const guardando = ref(false)

const elegidos = ref([0, 1, 2, 3, 4])
const desde = ref('09:00')
const hasta = ref(props.pista.duracionMin === 90 ? '22:30' : '23:00')
const precio = ref(props.pista.precioHora)
const disponible = ref(true)
const copiarDe = ref('')
const tarifas = ref(0)

const franjas = computed(() => aFranjas(semana.value))
/** Franjas con minutos sobrantes, juntando los días que comparten horas. */
const sinTurno = computed(() => {
  const grupos = new Map<string, { horas: string; dias: string[]; minutos: number }>()
  for (const f of franjas.value) {
    const minutos = f.disponible ? sobrante(f, props.pista.duracionMin) : 0
    if (!minutos) continue
    const horas = `${f.desde}–${f.hasta}`
    const g = grupos.get(horas) ?? { horas, dias: [], minutos }
    g.dias.push(dias[f.diaSemana - 1].slice(0, 3))
    grupos.set(horas, g)
  }
  return [...grupos.values()]
})

// La cuadrícula enseña de 7 a 24 h, o antes si hay algo puesto.
const primera = computed(() => Math.min(14, ...semana.value.map((d) => d.findIndex((c) => c)).filter((i) => i >= 0)))
const filas = computed(() => Array.from({ length: 48 - primera.value }, (_, i) => i + primera.value))

function marcar(v: boolean) {
  sucio.value = v
  emit('cambios', v)
}

function aplicar(celda: Celda) {
  error.value = aviso.value = ''
  if (!elegidos.value.length) return void (error.value = 'Elige al menos un día.')
  if (desde.value >= hasta.value) return void (error.value = 'La hora de fin debe ser posterior a la de inicio.')
  if (celda && !(celda.precio >= 0)) return void (error.value = 'Indica un precio.')
  pintar(semana.value, elegidos.value, desde.value, hasta.value, celda)
  marcar(true)
}

async function cargar() {
  error.value = ''
  try {
    semana.value = deFranjas(await api.franjas(props.pista.id))
    cargado.value = true
    marcar(false)
  } catch (e) {
    error.value = (e as Error).message
  }
}

async function copiar() {
  if (!copiarDe.value) return
  error.value = aviso.value = ''
  try {
    const origen = await api.franjas(copiarDe.value)
    if (!origen.length) return void (error.value = 'Esa pista no tiene horarios.')
    semana.value = deFranjas(origen)
    marcar(true)
  } catch (e) {
    error.value = (e as Error).message
  } finally {
    copiarDe.value = ''
  }
}

async function conTarifas() {
  error.value = aviso.value = ''
  if (sucio.value && !window.confirm('Se sustituirán los horarios de esta pista, incluidos los cambios sin guardar. ¿Continuar?')) return
  try {
    await api.aplicarTarifas([props.pista.id])
    await cargar()
    aviso.value = 'Tarifas del club aplicadas.'
    emit('guardado')
  } catch (e) {
    error.value = (e as Error).message
  }
}

async function guardar() {
  error.value = aviso.value = ''
  guardando.value = true
  try {
    await api.guardarFranjas(props.pista.id, franjas.value)
    marcar(false)
    aviso.value = 'Horarios guardados.'
    emit('guardado')
  } catch (e) {
    error.value = (e as Error).message
  } finally {
    guardando.value = false
  }
}

const titulo = (c: Celda, d: number, i: number) =>
  `${dias[d]} ${hora(i)}: ${!c ? 'sin horario' : c.disponible ? `${c.precio} €/h` : 'no disponible'}`

onMounted(() => {
  cargar()
  api.tarifas().then((t) => (tarifas.value = t.length)).catch(() => {})
})
</script>
<template>
  <div class="col gap-l">
    <p v-if="!cargado && !error" class="muted">Cargando…</p>
    <button v-if="!cargado && error" class="btn outline" @click="cargar">Reintentar</button>
    <template v-if="cargado">
      <section v-if="tarifas" class="card tarifas-club">
        <span class="icono"><Tags :size="20" /></span>
        <div class="grow">
          <h3>Tarifas del club</h3>
          <p class="sub">Pon en esta pista los horarios y precios que definiste en Tarifas, sin escribirlos otra vez.</p>
        </div>
        <button type="button" class="btn" @click="conTarifas">Aplicar tarifas</button>
        <RouterLink to="/tarifas" class="btn text s">Editar tarifas</RouterLink>
      </section>

      <section class="card col">
        <h3>Rellenar tramos</h3>
        <div class="row wrap">
          <label v-for="(d, i) in dias" :key="d" class="check"><input v-model="elegidos" type="checkbox" :value="i" /> {{ d.slice(0, 3) }}</label>
        </div>
        <div class="row wrap gap-s">
          <button type="button" class="btn text s" @click="elegidos = [0, 1, 2, 3, 4]">Laborables</button>
          <button type="button" class="btn text s" @click="elegidos = [5, 6]">Fin de semana</button>
          <button type="button" class="btn text s" @click="elegidos = [0, 1, 2, 3, 4, 5, 6]">Todos</button>
        </div>
        <div class="form-grid">
          <div class="field">
            <label for="h-desde">Desde</label>
            <select id="h-desde" v-model="desde" class="select">
              <option v-for="m in medias.slice(0, 48)" :key="m" :value="m">{{ m }}</option>
            </select>
          </div>
          <div class="field">
            <label for="h-hasta">Hasta</label>
            <select id="h-hasta" v-model="hasta" class="select">
              <option v-for="m in medias.slice(1)" :key="m" :value="m">{{ m }}</option>
            </select>
          </div>
          <div class="field">
            <label for="h-precio">Precio por hora (€)</label>
            <input id="h-precio" v-model.number="precio" class="input" type="number" min="0" max="99999" step="0.5" :disabled="!disponible" />
          </div>
        </div>
        <label class="check"><input v-model="disponible" type="checkbox" /> Se puede reservar</label>
        <div class="row wrap">
          <button type="button" class="btn outline" @click="aplicar({ precio: disponible ? precio : pista.precioHora, disponible })">Aplicar a los días elegidos</button>
          <button type="button" class="btn text" @click="aplicar(null)">Vaciar ese tramo</button>
        </div>
        <div v-if="otras.length" class="field">
          <label for="h-copiar">Copiar la semana de otra pista</label>
          <select id="h-copiar" v-model="copiarDe" class="select" @change="copiar">
            <option value="">Elige una pista…</option>
            <option v-for="o in otras" :key="o.id" :value="o.id">{{ o.nombre }}</option>
          </select>
        </div>
      </section>

      <section class="card col">
        <h3>Semana</h3>
        <p v-if="!franjas.length" class="muted">Sin horarios. Rellena un tramo arriba.</p>
        <div v-else class="desplaza">
          <table class="semana">
            <thead>
              <tr><th /><th v-for="d in dias" :key="d">{{ d.slice(0, 3) }}</th></tr>
            </thead>
            <tbody>
              <tr v-for="i in filas" :key="i">
                <th>{{ i % 2 ? '' : hora(i) }}</th>
                <td v-for="(celdas, d) in semana" :key="d" :class="celdas[i] ? (celdas[i]!.disponible ? 'libre' : 'cerrada') : ''" :title="titulo(celdas[i], d, i)">
                  <span v-if="celdas[i] && (i === primera || JSON.stringify(celdas[i]) !== JSON.stringify(celdas[i - 1]))">
                    {{ celdas[i]!.disponible ? `${celdas[i]!.precio} €` : 'No' }}
                  </span>
                </td>
              </tr>
            </tbody>
          </table>
        </div>
        <p v-for="g in sinTurno" :key="g.horas" class="small aviso-turno">
          {{ g.horas }} ({{ g.dias.join(', ') }}): quedan {{ g.minutos }} minutos sin turno de {{ pista.duracionMin }}.
        </p>
      </section>
    </template>
    <p v-if="error" class="error-text" role="alert">{{ error }}</p>
    <div v-if="cargado" class="row wrap">
      <button type="button" class="btn" :disabled="guardando || !sucio" @click="guardar">{{ guardando ? 'Guardando…' : 'Guardar horarios' }}</button>
      <span v-if="sucio" class="sub">Hay cambios sin guardar.</span>
      <span v-else-if="aviso" class="sub" role="status">{{ aviso }}</span>
    </div>
  </div>
</template>
<style scoped>
.tarifas-club { display: flex; align-items: center; gap: 14px; flex-wrap: wrap; background: linear-gradient(135deg, #f1f5fe, #ffffff); }
.desplaza { overflow-x: auto; }
.semana { width: 100%; min-width: 420px; border-collapse: collapse; table-layout: fixed; font-size: 11.5px; }
.semana th { font-weight: 700; color: var(--texto-3); text-align: center; }
.semana th:first-child { width: 46px; }
.semana td { height: 19px; padding: 0; text-align: center; border-left: 3px solid transparent; background: var(--cristal) padding-box; }
.semana td.libre { background: rgba(31, 138, 91, 0.22) padding-box; }
.semana td.cerrada { background: rgba(214, 69, 69, 0.28) padding-box; }
.aviso-turno { color: var(--naranja); }
</style>
