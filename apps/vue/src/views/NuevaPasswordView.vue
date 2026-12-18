<script setup lang="ts">
import { ref } from 'vue'
import { useRouter } from 'vue-router'
import { auth } from '@/api'
import { useAuth } from '@/stores/auth'
import { useUi } from '@/stores/ui'
import LogoLigaria from '@/components/LogoLigaria.vue'
import LanguageSelect from '@/components/LanguageSelect.vue'

const a = useAuth(), router = useRouter(), ui = useUi()
const pass = ref(''), repetir = ref('')
const cargando = ref(false)
const error = ref<string | null>(null)
async function guardar() {
  error.value = null
  if (pass.value.length < 8) { error.value = 'La contraseña debe tener al menos 8 caracteres.'; return }
  if (pass.value !== repetir.value) { error.value = 'Las contraseñas no coinciden.'; return }
  if (!a.recuperacion) { error.value = 'Enlace de recuperación no válido.'; return }
  cargando.value = true
  try {
    await auth.restablecer(a.recuperacion.email, a.recuperacion.token, pass.value)
    a.recuperacion = null
    ui.ok('Contraseña actualizada. Ya puedes iniciar sesión.')
    router.replace({ name: 'login' })
  } catch (e) { error.value = (e as Error).message }
  finally { cargando.value = false }
}
function cancelar() { a.recuperacion = null; router.replace({ name: 'login' }) }
</script>
<template>
  <div class="fondo" style="min-height: 100dvh; display: grid; place-items: center; padding: 24px">
    <div style="position: absolute; top: 18px; right: 18px; width: 170px"><LanguageSelect compacto /></div>
    <form class="card col aparece" style="width: min(100%, 440px); padding: 32px; gap: 18px; background: rgba(16,29,25,.8)" @submit.prevent="guardar">
      <LogoLigaria :tam="46" />
      <div><h2 style="font-size: 26px">Nueva contraseña</h2><p class="sub mt-s">Elige una contraseña de al menos 8 caracteres.</p></div>
      <div class="field"><label>Nueva contraseña</label><input v-model="pass" class="input" type="password" autocomplete="new-password" autofocus /></div>
      <div class="field"><label>Repite la contraseña</label><input v-model="repetir" class="input" type="password" autocomplete="new-password" /></div>
      <p v-if="error" class="error-text">{{ error }}</p>
      <button class="btn block" :disabled="cargando" style="min-height: 50px">{{ cargando ? 'Guardando…' : 'Guardar contraseña' }}</button>
      <button type="button" class="btn text" @click="cancelar">Cancelar</button>
    </form>
  </div>
</template>
