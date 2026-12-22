<script setup lang="ts">
import { ref } from 'vue'
import { useRouter, RouterLink } from 'vue-router'
import { Eye, EyeOff, Trophy, CalendarDays, Users } from 'lucide-vue-next'
import { useAuth } from '@/stores/auth'
import { ApiError } from '@/api/client'
import { config } from '@/config'
import LogoLigaria from '@/components/LogoLigaria.vue'
import LanguageSelect from '@/components/LanguageSelect.vue'

const auth = useAuth()
const router = useRouter()
const email = ref('')
const password = ref('')
const ver = ref(false)
const cargando = ref(false)
const error = ref<string | null>(null)

function traducir(e: unknown) {
  if (!(e instanceof ApiError)) return 'No se pudo iniciar sesión.'
  if (e.codigo === 'CONEXION') return 'No se pudo conectar con el servidor. Revisa tu conexión.'
  if (e.status === 423 || /bloquead/i.test(e.message)) return `Cuenta bloqueada por demasiados intentos. Escribe a ${config.correoSoporte} para desbloquearla.`
  if (e.status === 401 || e.status === 400) return 'Correo o contraseña incorrectos.'
  return e.message
}
async function entrar() {
  error.value = null
  if (!email.value.trim() || !password.value) { error.value = 'Introduce tu correo y tu contraseña.'; return }
  cargando.value = true
  try { await auth.login(email.value, password.value); router.replace({ name: 'home' }) }
  catch (e) { error.value = traducir(e) }
  finally { cargando.value = false }
}
</script>

<template>
  <div class="fondo login">
    <section class="hero">
      <div class="row"><LogoLigaria :tam="48" class="logo" /><span style="font-size: 26px; font-weight: 900; letter-spacing: -.04em">Ligaria IA</span></div>
      <h1 style="font-size: clamp(34px, 4.4vw, 54px); margin-top: 38px">Tu liga, sin complicaciones.</h1>
      <p class="sub" style="font-size: 17px; max-width: 460px; margin-top: 14px">Inscripciones, calendarios, resultados y clasificaciones de tenis y pádel para escuelas, ayuntamientos y grupos de amigos.</p>
      <ul class="col" style="margin: 34px 0 0; padding: 0; list-style: none">
        <li class="row"><span class="avatar"><Trophy :size="20" /></span><span>Clasificaciones y cuadros al instante</span></li>
        <li class="row"><span class="avatar menta"><CalendarDays :size="20" /></span><span>Calendarios, convocatorias y entrenos</span></li>
        <li class="row"><span class="avatar"><Users :size="20" /></span><span>Familias, entrenadores y organizadores conectados</span></li>
      </ul>
    </section>

    <section class="panel">
      <div style="position: absolute; top: 18px; right: 18px; width: 170px"><LanguageSelect compacto /></div>
      <form class="card col aparece" style="padding: 32px; gap: 18px" @submit.prevent="entrar">
        <div><h2 style="font-size: 27px">Iniciar sesión</h2><p class="sub mt-s">Accede con tu cuenta de Ligaria.</p></div>
        <div class="field"><label>Correo electrónico</label><input v-model="email" class="input" type="email" autocomplete="username" placeholder="tu@correo.com" autofocus /></div>
        <div class="field">
          <label>Contraseña</label>
          <div style="position: relative">
            <input v-model="password" class="input" :type="ver ? 'text' : 'password'" autocomplete="current-password" placeholder="••••••••" style="padding-right: 52px" />
            <button type="button" class="btn icon" style="position: absolute; right: 4px; top: 4px" @click="ver = !ver" :aria-label="ver ? 'Ocultar' : 'Mostrar'"><EyeOff v-if="ver" :size="19" /><Eye v-else :size="19" /></button>
          </div>
        </div>
        <p v-if="error" class="error-text" role="alert">{{ error }}</p>
        <button class="btn block" :disabled="cargando" style="min-height: 50px">{{ cargando ? 'Entrando…' : 'Entrar' }}</button>
        <div class="center"><RouterLink :to="{ name: 'recuperar' }">¿Has olvidado tu contraseña?</RouterLink></div>
        <hr class="divider" style="margin: 2px 0" />
        <p class="sub small center">¿Aún no tienes cuenta?</p>
        <div class="row wrap" style="justify-content: center">
          <a class="btn outline s" :href="config.familiasUrl" target="_blank" rel="noopener">Soy familia o tutor</a>
          <a class="btn outline s" :href="config.registroUrl" target="_blank" rel="noopener">Registrar mi escuela</a>
        </div>
      </form>
    </section>
  </div>
</template>

<style scoped>
.login { display: grid; grid-template-columns: 1.1fr 1fr; min-height: 100dvh; }
.hero { margin: 20px 0 20px 20px; border-radius: 24px; color: #fff; background: linear-gradient(150deg, #2563eb, #1e3a8a); padding: 56px 5vw; display: flex; flex-direction: column; justify-content: center; }
.hero .logo { background: rgba(255, 255, 255, .18) !important; }
.hero .sub { color: rgba(255, 255, 255, .85); }
.hero .avatar { background: rgba(255, 255, 255, .16); color: #fff; border-color: rgba(255, 255, 255, .22); }
.panel { position: relative; display: grid; place-items: center; padding: 24px; }
.panel .card { width: min(100%, 440px); }
@media (max-width: 900px) { .login { grid-template-columns: 1fr; } .hero { display: none; } }
</style>
