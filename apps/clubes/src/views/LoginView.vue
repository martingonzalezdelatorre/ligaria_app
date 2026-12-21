<script setup lang="ts">
import { ref } from 'vue'
import { useRouter } from 'vue-router'
import { api, sesion } from '../api'
import Acceso from '../components/Acceso.vue'

const router = useRouter()
const email = ref('')
const password = ref('')
const error = ref('')
const enviando = ref(false)

async function entrar() {
  error.value = ''
  enviando.value = true
  try {
    await api.entrar(email.value.trim(), password.value)
    try {
      await api.miClub()
    } catch (e) {
      sesion.fijar(null)
      throw e
    }
    await router.push('/')
  } catch (e) {
    error.value = (e as Error).message
  } finally {
    enviando.value = false
  }
}
</script>
<template>
  <Acceso titulo="Entrar" subtitulo="Gestiona las pistas y reservas de tu club.">
    <form class="col" @submit.prevent="entrar">
      <div class="field">
        <label for="email">Correo</label>
        <input id="email" v-model="email" class="input" type="email" autocomplete="username" required />
      </div>
      <div class="field">
        <label for="password">Contraseña</label>
        <input id="password" v-model="password" class="input" type="password" autocomplete="current-password" required />
      </div>
      <p v-if="error" class="error-text" role="alert">{{ error }}</p>
      <button class="btn" :disabled="enviando">{{ enviando ? 'Entrando…' : 'Entrar' }}</button>
    </form>
    <p class="sub center">¿Tu club aún no está? <RouterLink to="/inscribir">Inscríbelo</RouterLink></p>
  </Acceso>
</template>
