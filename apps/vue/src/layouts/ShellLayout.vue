<script setup lang="ts">
import { computed, ref, watch } from 'vue'
import { RouterView, useRoute, useRouter } from 'vue-router'
import { CircleHelp, Menu, User, X, Trophy, Users, GraduationCap, Settings, Landmark, ShieldCheck, Dumbbell, Handshake } from 'lucide-vue-next'
import { useAuth, type Area } from '@/stores/auth'
import { iniciales } from '@/lib/dominio'
import LogoLigaria from '@/components/LogoLigaria.vue'
import NotificationBell from '@/components/NotificationBell.vue'
import AvisoSuscripcion from '@/components/AvisoSuscripcion.vue'
import LanguageSelect from '@/components/LanguageSelect.vue'
import AsyncBlock from '@/components/AsyncBlock.vue'
import { useAsync } from '@/composables/useAsync'

const auth = useAuth()
const route = useRoute()
const router = useRouter()
const abierto = ref(false)

const { cargando, error, recargar } = useAsync(() => auth.cargarPertenencias())
watch(() => route.fullPath, () => (abierto.value = false))
watch(() => auth.autenticado, (v) => { if (!v) router.replace({ name: 'login' }) })

const icono = (a: Area) => {
  switch (a.tipo) {
    case 'familia': return Trophy
    case 'entrenador': return Dumbbell
    case 'escuela': return GraduationCap
    case 'organizador': return a.orgTipo === 'AYUNTAMIENTO' ? Landmark : a.orgTipo === 'GRUPO_AMIGOS' ? Handshake : Trophy
    case 'coorg': return Users
    case 'admin': return Settings
    default: return ShieldCheck
  }
}
const areaActual = computed(() => route.params.areaId as string | undefined)
const enArea = (a: Area) => areaActual.value === a.id
function salir() { auth.logout(); router.push({ name: 'login' }) }
const tiene = computed(() => auth.cargadas)
</script>

<template>
  <div class="fondo" style="display: flex; min-height: 100dvh">
    <aside class="menu" :class="{ abierto }">
      <div class="row" style="padding: 22px 18px 18px">
        <LogoLigaria :tam="42" />
        <div class="grow"><div style="font-size: 21px; font-weight: 900; letter-spacing: -.04em">Ligaria <span style="color: var(--lima)">IA</span></div></div>
        <NotificationBell />
        <button class="btn icon menu-cerrar" @click="abierto = false"><X :size="20" /></button>
      </div>
      <nav class="col gap-s" style="padding: 4px 12px; flex: 1; overflow-y: auto">
        <RouterLink v-for="a in auth.areas" :key="a.id" :to="{ name: 'area', params: { areaId: a.id } }" class="item" :class="{ activo: enArea(a) }">
          <component :is="icono(a)" :size="20" />
          <span class="grow">
            <span class="strong" style="display: block">{{ a.titulo }}</span>
            <span v-if="a.subtitulo" class="small muted ellipsis" style="display: block; max-width: 150px">{{ a.subtitulo }}</span>
          </span>
        </RouterLink>
      </nav>
      <div class="col gap-s" style="padding: 12px">
        <RouterLink :to="{ name: 'tutorial' }" class="item"><CircleHelp :size="20" /> <span class="strong">Tutorial</span></RouterLink>
        <RouterLink :to="{ name: 'cuenta' }" class="item" active-class="activo">
          <span class="avatar round" style="width: 34px; height: 34px; font-size: 12px"><User v-if="!auth.email" :size="16" /><template v-else>{{ iniciales(auth.email) }}</template></span>
          <span class="grow"><span class="strong" style="display: block">Mi cuenta</span><span class="small muted ellipsis" style="display: block; max-width: 140px">{{ auth.email }}</span></span>
        </RouterLink>
        <LanguageSelect compacto />
        <button class="btn ghost s" @click="salir">Cerrar sesión</button>
      </div>
    </aside>
    <div v-if="abierto" class="velo" @click="abierto = false" />

    <main style="flex: 1; min-width: 0">
      <header class="barra">
        <button class="btn icon" @click="abierto = true"><Menu :size="22" /></button>
        <LogoLigaria :tam="32" />
        <strong class="grow">Ligaria <span style="color: var(--lima)">IA</span></strong>
        <NotificationBell />
      </header>
      <AvisoSuscripcion v-if="auth.autenticado" />
      <AsyncBlock :cargando="cargando" :error="error" :tiene="tiene" @reintentar="recargar">
        <RouterView v-slot="{ Component }">
          <component :is="Component" class="aparece" />
        </RouterView>
      </AsyncBlock>
    </main>
  </div>
</template>

<style scoped>
.menu { position: sticky; top: 0; align-self: flex-start; height: 100dvh; width: var(--menu-ancho); flex: none; display: flex; flex-direction: column; background: rgba(12, 24, 20, 0.85); backdrop-filter: blur(18px); border-right: 1px solid var(--borde); z-index: 50; }
.item { display: flex; align-items: center; gap: 12px; padding: 11px 14px; border-radius: 16px; color: var(--texto-2); text-decoration: none; border: 1px solid transparent; transition: .15s; }
.item:hover { background: var(--cristal-2); color: #fff; text-decoration: none; }
.item.activo { background: var(--lima-suave); color: var(--lima); border-color: rgba(198, 255, 61, 0.3); }
.barra, .menu-cerrar { display: none; }
.velo { display: none; }
main > :deep(*:not(header)) { max-width: 1160px; margin-inline: auto; }
@media (max-width: 900px) {
  .menu { position: fixed; inset: 0 auto 0 0; transform: translateX(-102%); transition: transform .25s; box-shadow: var(--sombra); background: var(--superficie); }
  .menu.abierto { transform: none; }
  .menu-cerrar { display: inline-flex; }
  .velo { display: block; position: fixed; inset: 0; background: rgba(0, 0, 0, .6); z-index: 40; }
  .barra { display: flex; align-items: center; gap: 10px; padding: 10px 14px; position: sticky; top: 0; z-index: 30; background: rgba(6, 17, 14, .85); backdrop-filter: blur(14px); border-bottom: 1px solid var(--borde); }
}
</style>
