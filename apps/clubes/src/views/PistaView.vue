<script setup lang="ts">
import { computed, onMounted, ref } from 'vue'
import { onBeforeRouteLeave, useRoute, useRouter } from 'vue-router'
import { ArrowLeft } from 'lucide-vue-next'
import { api, type DatosPista, type Pista } from '../api'
import Cabecera from '../components/Cabecera.vue'
import Excepciones from '../components/Excepciones.vue'
import FormPista from '../components/FormPista.vue'
import Horarios from '../components/Horarios.vue'

const route = useRoute()
const router = useRouter()
const id = route.params.id as string

const vistas = [['datos', 'Datos'], ['horarios', 'Horarios y precios'], ['excepciones', 'Excepciones']] as const
const vista = ref<string>((route.query.ver as string) || 'datos')

const todas = ref<Pista[]>([])
const pista = ref<Pista | null>(null)
const borrador = ref<DatosPista | null>(null)
const error = ref('')
const aviso = ref('')
const ocupado = ref(false)
const sinGuardar = ref(false)
const confirmarBorrado = ref(false)
const otras = computed(() => todas.value.filter((p) => p.id !== id))

async function cargar() {
  try {
    todas.value = await api.pistas()
    const p = todas.value.find((x) => x.id === id)
    if (!p) return void (error.value = 'Esa pista no existe.')
    pista.value = p
    const { id: _, ...datos } = p
    borrador.value = { ...datos }
  } catch (e) {
    error.value = (e as Error).message
  }
}

async function accion(f: () => Promise<unknown>, hecho: string) {
  error.value = aviso.value = ''
  ocupado.value = true
  try {
    await f()
    await cargar()
    aviso.value = hecho
  } catch (e) {
    error.value = (e as Error).message
  } finally {
    ocupado.value = false
  }
}

const guardar = () => accion(() => api.guardarPista(id, borrador.value!), 'Datos guardados.')

/** Publica o retira la pista sin arrastrar cambios sin guardar del formulario. */
function publicar(activa: boolean) {
  const { id: _, ...datos } = pista.value!
  return accion(() => api.guardarPista(id, { ...datos, activa }), activa ? 'Pista publicada.' : 'Pista retirada.')
}

async function borrar() {
  error.value = ''
  try {
    await api.borrarPista(id)
    sinGuardar.value = false
    await router.push('/pistas')
  } catch (e) {
    error.value = (e as Error).message
    confirmarBorrado.value = false
  }
}

onBeforeRouteLeave(() => !sinGuardar.value || window.confirm('Hay horarios sin guardar. ¿Salir sin guardarlos?'))
onMounted(cargar)
</script>
<template>
  <Cabecera />
  <main class="pagina col gap-l">
    <RouterLink to="/pistas" class="volver-enlace"><ArrowLeft :size="16" /> Pistas</RouterLink>
    <p v-if="!pista && !error" class="muted">Cargando…</p>
    <template v-if="pista && borrador">
      <div class="encabezado">
        <div>
          <p class="sobre">{{ pista.deporte }} · {{ pista.duracionMin }} min</p>
          <h1>{{ pista.nombre }}</h1>
          <p class="sub"><span class="chip" :class="pista.activa ? 'menta' : 'gris'"><i class="punto" />{{ pista.activa ? 'Publicada' : 'Sin publicar' }}</span> <span class="ms">{{ pista.activa ? 'Los jugadores pueden reservarla.' : 'Los jugadores no la ven.' }}</span></p>
        </div>
        <button class="btn" :class="{ ghost: pista.activa }" :disabled="ocupado" @click="publicar(!pista.activa)">{{ pista.activa ? 'Retirar' : 'Publicar' }}</button>
      </div>
      <p v-if="error" class="error-text" role="alert">{{ error }}</p>
      <p v-if="aviso" class="sub" role="status">{{ aviso }}</p>
      <div class="pildoras pequeno" role="tablist">
        <button v-for="[v, texto] in vistas" :key="v" type="button" role="tab" :class="{ on: vista === v }" :aria-selected="vista === v" @click="vista = v">{{ texto }}</button>
      </div>

      <form v-show="vista === 'datos'" class="card seccion" @submit.prevent="guardar">
        <FormPista v-model="borrador" />
        <div class="row wrap">
          <button class="btn" :disabled="ocupado">Guardar datos</button>
          <span class="spacer" />
          <button v-if="!confirmarBorrado" type="button" class="btn danger" @click="confirmarBorrado = true">Borrar pista</button>
          <template v-else>
            <span class="sub">Se borran también sus horarios e historial.</span>
            <button type="button" class="btn danger" @click="borrar">Sí, borrar</button>
            <button type="button" class="btn text" @click="confirmarBorrado = false">No</button>
          </template>
        </div>
      </form>
      <Horarios v-show="vista === 'horarios'" :pista="pista" :otras="otras" @cambios="sinGuardar = $event" @guardado="cargar" />
      <Excepciones v-if="vista === 'excepciones'" :pista="pista" />
    </template>
    <p v-else-if="error" class="error-text" role="alert">{{ error }}</p>
  </main>
</template>
<style scoped>
.ms { margin-left: 6px; }
</style>
