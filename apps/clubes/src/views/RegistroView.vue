<script setup lang="ts">
import { ref } from 'vue'
import { api } from '../api'
import Acceso from '../components/Acceso.vue'

const nombre = ref('')
const email = ref('')
const password = ref('')
const error = ref('')
const enviando = ref(false)
const enviado = ref(false)

async function inscribir() {
  error.value = ''
  enviando.value = true
  try {
    await api.registrar(email.value.trim(), password.value, nombre.value.trim())
    enviado.value = true
  } catch (e) {
    error.value = (e as Error).message
  } finally {
    enviando.value = false
  }
}
</script>
<template>
  <Acceso v-if="enviado" titulo="Revisa tu correo" :subtitulo="`Hemos enviado un enlace a ${email}. Confírmalo y ya podrás entrar.`">
    <RouterLink class="btn" to="/entrar">Ir a entrar</RouterLink>
  </Acceso>
  <Acceso v-else titulo="Inscribe tu club" subtitulo="Después podrás marcar su ubicación y dar de alta las pistas.">
    <form class="col" @submit.prevent="inscribir">
      <div class="field">
        <label for="nombre">Nombre del club</label>
        <input id="nombre" v-model="nombre" class="input" maxlength="160" autocomplete="organization" required />
      </div>
      <div class="field">
        <label for="email">Correo</label>
        <input id="email" v-model="email" class="input" type="email" autocomplete="email" required />
      </div>
      <div class="field">
        <label for="password">Contraseña</label>
        <input id="password" v-model="password" class="input" type="password" autocomplete="new-password" minlength="8" maxlength="128" required />
        <span class="muted small">8 caracteres como mínimo, con letras y números.</span>
      </div>
      <p v-if="error" class="error-text" role="alert">{{ error }}</p>
      <button class="btn" :disabled="enviando">{{ enviando ? 'Enviando…' : 'Inscribir club' }}</button>
    </form>
    <p class="sub center">¿Ya lo inscribiste? <RouterLink to="/entrar">Entra</RouterLink></p>
  </Acceso>
</template>
