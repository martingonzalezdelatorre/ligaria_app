<script setup lang="ts">
import { ref } from 'vue'
import { RouterLink } from 'vue-router'
import { MailCheck } from 'lucide-vue-next'
import { auth } from '@/api'
import LogoLigaria from '@/components/LogoLigaria.vue'
import LanguageSelect from '@/components/LanguageSelect.vue'

const email = ref('')
const enviado = ref(false)
const cargando = ref(false)
const error = ref<string | null>(null)
async function enviar() {
  if (!email.value.includes('@')) { error.value = 'Introduce un correo válido.'; return }
  cargando.value = true; error.value = null
  try { await auth.solicitarReset(email.value); enviado.value = true }
  catch (e) { error.value = (e as Error).message }
  finally { cargando.value = false }
}
</script>
<template>
  <div class="fondo" style="min-height: 100dvh; display: grid; place-items: center; padding: 24px">
    <div style="position: absolute; top: 18px; right: 18px; width: 170px"><LanguageSelect compacto /></div>
    <div class="card col aparece" style="width: min(100%, 440px); padding: 32px; gap: 18px; background: rgba(16,29,25,.8)">
      <LogoLigaria :tam="46" />
      <template v-if="!enviado">
        <div><h2 style="font-size: 26px">Recuperar contraseña</h2><p class="sub mt-s">Te enviaremos un enlace por correo para elegir una nueva.</p></div>
        <form class="col" @submit.prevent="enviar">
          <div class="field"><label>Correo electrónico</label><input v-model="email" class="input" type="email" placeholder="tu@correo.com" autofocus /></div>
          <p v-if="error" class="error-text">{{ error }}</p>
          <button class="btn block" :disabled="cargando" style="min-height: 50px">{{ cargando ? 'Enviando…' : 'Enviar enlace' }}</button>
        </form>
      </template>
      <div v-else class="col center" style="align-items: center">
        <div class="medallon"><MailCheck :size="40" /></div>
        <h2>Revisa tu correo</h2>
        <p class="sub">Si <strong>{{ email }}</strong> tiene una cuenta, recibirás un enlace para restablecer la contraseña.</p>
      </div>
      <RouterLink :to="{ name: 'login' }" class="center">← Volver a iniciar sesión</RouterLink>
    </div>
  </div>
</template>
