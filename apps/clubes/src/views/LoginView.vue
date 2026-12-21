<script setup lang="ts">
import { ref } from 'vue'
import { useRouter } from 'vue-router'
import { api, sesion } from '../api'
import { Eye, EyeOff, Lock, Mail } from 'lucide-vue-next'
import Acceso from '../components/Acceso.vue'

const router = useRouter()
const email = ref('')
const password = ref('')
const error = ref('')
const enviando = ref(false)
const ver = ref(false)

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
        <div class="pw">
          <Mail class="ico" :size="18" />
          <input id="email" v-model="email" class="input" type="email" placeholder="tu@club.com" autocomplete="username" required />
        </div>
      </div>
      <div class="field">
        <label for="password">Contraseña</label>
        <div class="pw">
          <Lock class="ico" :size="18" />
          <input id="password" v-model="password" class="input" :type="ver ? 'text' : 'password'" placeholder="••••••••" autocomplete="current-password" required />
          <button type="button" class="ojo" :aria-label="ver ? 'Ocultar contraseña' : 'Mostrar contraseña'" @click="ver = !ver">
            <EyeOff v-if="ver" :size="18" /><Eye v-else :size="18" />
          </button>
        </div>
      </div>
      <p v-if="error" class="error-text caja-error" role="alert">{{ error }}</p>
      <button class="btn block" :disabled="enviando">{{ enviando ? 'Entrando…' : 'Entrar' }}</button>
    </form>
    <p class="sub center">¿Tu club aún no está? <RouterLink to="/inscribir"><strong>Inscríbelo</strong></RouterLink></p>
  </Acceso>
</template>
<style scoped>
.pw { position: relative; }
.pw .input { padding-left: 44px; padding-right: 48px; background: var(--fondo); border-color: transparent; }
.pw .input:focus { background: #fff; border-color: var(--lima); }
.ico { position: absolute; left: 15px; top: 50%; transform: translateY(-50%); color: var(--texto-3); pointer-events: none; transition: color .15s; }
.pw:focus-within .ico { color: var(--lima); }
.btn.block { min-height: 50px; font-size: 15px; background: linear-gradient(135deg, #14744f, #0f5c42); box-shadow: 0 8px 20px rgba(15, 92, 66, .28); }
.ojo { position: absolute; right: 6px; top: 50%; transform: translateY(-50%); width: 36px; height: 36px; display: grid; place-items: center; border: 0; background: transparent; color: var(--texto-3); border-radius: 10px; }
.ojo:hover { color: var(--lima); background: var(--lima-suave); }
.caja-error { background: rgba(214, 69, 69, .09); border: 1px solid rgba(214, 69, 69, .3); border-radius: 12px; padding: 10px 14px; }
</style>
