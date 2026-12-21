<script setup lang="ts">
import { useRouter } from 'vue-router'
import { sesion } from '../api'
import Marca from './Marca.vue'

const router = useRouter()
function salir() {
  sesion.fijar(null)
  router.push('/entrar')
}
</script>
<template>
  <header class="cabecera">
    <Marca />
    <nav class="row gap-s">
      <RouterLink to="/" class="btn text s" active-class="" exact-active-class="activo">Mi club</RouterLink>
      <RouterLink to="/pistas" class="btn text s" active-class="activo">Pistas</RouterLink>
      <RouterLink to="/reservas" class="btn text s" active-class="activo">Reservas</RouterLink>
    </nav>
    <span class="spacer" />
    <button class="btn ghost s" @click="salir">Salir</button>
  </header>
</template>
<style scoped>
.cabecera { display: flex; flex-wrap: wrap; align-items: center; gap: 12px; padding: 14px 20px; border-bottom: 1px solid var(--borde); }
.activo { background: var(--lima-suave); }
</style>
