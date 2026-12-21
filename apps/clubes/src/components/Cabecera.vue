<script setup lang="ts">
import { useRouter } from 'vue-router'
import { CalendarDays, LayoutGrid, LogOut, Store, Tags } from 'lucide-vue-next'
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
    <div class="dentro">
      <RouterLink to="/" class="marca" aria-label="Ligaria Clubes"><Marca /></RouterLink>
      <nav class="menu" aria-label="Secciones">
        <RouterLink to="/" exact-active-class="activo" active-class=""><Store :size="17" /><span>Mi club</span></RouterLink>
        <RouterLink to="/pistas" active-class="activo"><LayoutGrid :size="17" /><span>Pistas</span></RouterLink>
        <RouterLink to="/tarifas" active-class="activo"><Tags :size="17" /><span>Tarifas</span></RouterLink>
        <RouterLink to="/reservas" active-class="activo"><CalendarDays :size="17" /><span>Reservas</span></RouterLink>
      </nav>
      <span class="spacer" />
      <button class="salir" @click="salir"><LogOut :size="17" /><span>Salir</span></button>
    </div>
  </header>
</template>
<style scoped>
.cabecera { position: sticky; top: 0; z-index: 20; background: rgba(255, 255, 255, 0.86); backdrop-filter: saturate(1.4) blur(14px); border-bottom: 1px solid var(--borde); }
.dentro { display: flex; align-items: center; gap: 18px; max-width: 1200px; margin: 0 auto; padding: 10px 24px; }
.marca { color: var(--texto); }
.marca:hover { text-decoration: none; }
.menu { display: flex; gap: 4px; padding: 4px; border-radius: 999px; background: var(--superficie-2); border: 1px solid var(--borde); }
.menu a { display: inline-flex; align-items: center; gap: 7px; padding: 8px 16px; border-radius: 999px; color: var(--texto-2); font-weight: 800; font-size: 13.5px; transition: background .15s, color .15s, box-shadow .15s; }
.menu a:hover { color: var(--texto); text-decoration: none; background: rgba(15, 92, 66, 0.07); }
.menu a.activo { background: var(--lima); color: var(--sobre-primario); box-shadow: 0 3px 10px rgba(15, 92, 66, 0.28); }
.salir { display: inline-flex; align-items: center; gap: 7px; min-height: 38px; padding: 0 14px; border-radius: 999px; border: 1px solid var(--borde); background: var(--superficie); color: var(--texto-2); font-weight: 800; font-size: 13.5px; transition: background .15s, color .15s; }
.salir:hover { background: var(--superficie-2); color: var(--rojo); }
@media (max-width: 640px) {
  .dentro { padding: 8px 12px; gap: 10px; flex-wrap: wrap; }
  .menu { order: 3; width: 100%; justify-content: space-between; }
  .menu a { flex: 1; justify-content: center; padding: 8px 8px; }
  .salir span { display: none; }
  .salir { padding: 0 11px; }
}
</style>
