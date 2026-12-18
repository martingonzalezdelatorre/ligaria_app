<script setup lang="ts">
import { computed, ref, watchEffect } from 'vue'
import { useRouter } from 'vue-router'
import { School, RefreshCw } from 'lucide-vue-next'
import { useAuth } from '@/stores/auth'
import EmptyState from '@/components/EmptyState.vue'

const auth = useAuth()
const router = useRouter()
const sigue = ref(false)
const cargando = ref(false)
const primera = computed(() => auth.areas[0])
watchEffect(() => { if (primera.value) router.replace({ name: 'area', params: { areaId: primera.value.id } }) })

async function actualizar() {
  cargando.value = true; sigue.value = false
  try { await auth.cargarPertenencias(true); sigue.value = auth.areas.length === 0 } finally { cargando.value = false }
}
function otroCorreo() { auth.logout(); router.push({ name: 'login' }) }
</script>

<template>
  <div v-if="!primera" class="pagina" style="padding-top: 60px">
    <EmptyState texto="Aún no perteneces a ninguna organización" detalle="Tu cuenta no está asociada a ninguna escuela, ayuntamiento o grupo. Pide a tu escuela que te invite con este correo.">
      <template #icono><School :size="40" /></template>
      <p v-if="auth.email" class="strong">Conectado como {{ auth.email }}</p>
      <button class="btn" :disabled="cargando" @click="actualizar"><RefreshCw :size="18" /> Ya me han invitado</button>
      <p v-if="sigue" class="error-text">Todavía no encontramos ninguna invitación para este correo.</p>
      <button class="btn text" @click="otroCorreo">Entrar con otro correo</button>
    </EmptyState>
  </div>
</template>
