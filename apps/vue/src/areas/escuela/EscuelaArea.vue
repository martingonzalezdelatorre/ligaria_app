<script setup lang="ts">
import { computed, ref } from 'vue'
import { Check, Circle, ChevronDown } from 'lucide-vue-next'
import { equipos as apiEq, ligas, org } from '@/api'
import { useAsync } from '@/composables/useAsync'
import PillTabs from '@/components/PillTabs.vue'
import UsuariosTab from './UsuariosTab.vue'
import PersonasTab from './PersonasTab.vue'
import EquiposTab from './EquiposTab.vue'
import InscribirmeTab from './InscribirmeTab.vue'
import LigasTab from '../organizador/LigasTab.vue'
import type { Area } from '@/stores/auth'

const props = defineProps<{ area: Area }>()
const orgId = computed(() => props.area.orgId!)
const tab = ref('personas')
const tabs = [{ id: 'usuarios', titulo: 'Usuarios' }, { id: 'personas', titulo: 'Jugadores y tutores' }, { id: 'equipos', titulo: 'Equipos' }, { id: 'inscribirme', titulo: 'Inscribirme' }, { id: 'ligas', titulo: 'Ligas que organizo' }]
const progreso = useAsync(async () => {
  const [j, e, u, i] = await Promise.all([org.jugadores(orgId.value).catch(() => []), org.equipos(orgId.value).catch(() => []), org.usuarios(orgId.value).catch(() => []), org.tieneInscripciones(orgId.value).catch(() => false)])
  return [
    { t: 'Da de alta a tus jugadores', hecho: j.length > 0, tab: 'personas' },
    { t: 'Crea tus equipos y añade jugadores', hecho: e.length > 0, tab: 'equipos' },
    { t: 'Invita a un entrenador', hecho: u.some((x) => x.rol === 'ENTRENADOR'), tab: 'usuarios' },
    { t: 'Inscribe un equipo en una liga', hecho: i, tab: 'inscribirme' },
  ]
})
void apiEq; void ligas
const pasos = computed(() => progreso.data.value ?? [])
const hechos = computed(() => pasos.value.filter((p) => p.hecho).length)
const plegado = ref(false)
</script>

<template>
  <div class="col gap-l">
    <div v-if="pasos.length && hechos < pasos.length" class="card col aparece" style="border-color: rgba(37, 99, 235, .3)">
      <button class="row" style="background: none; border: 0; padding: 0; text-align: left" @click="plegado = !plegado">
        <strong class="grow" style="font-size: 17px">Primeros pasos · {{ hechos }}/{{ pasos.length }}</strong><ChevronDown :size="20" :style="{ transform: plegado ? 'rotate(180deg)' : '', transition: '.2s' }" /></button>
      <div style="height: 8px; border-radius: 4px; background: var(--superficie-3); overflow: hidden"><div :style="{ width: (hechos / pasos.length) * 100 + '%', height: '100%', background: 'var(--lima)', transition: 'width .4s' }" /></div>
      <div v-if="!plegado" class="col gap-s">
        <button v-for="p in pasos" :key="p.t" class="row" style="background: none; border: 0; text-align: left; padding: 6px 0" @click="tab = p.tab">
          <span class="avatar round" :style="{ width: '26px', height: '26px', background: p.hecho ? 'var(--lima)' : 'var(--cristal)', color: p.hecho ? 'var(--sobre-lima)' : 'var(--texto-3)' }"><Check v-if="p.hecho" :size="15" /><Circle v-else :size="12" /></span>
          <span :class="{ muted: p.hecho }" :style="{ textDecoration: p.hecho ? 'line-through' : 'none' }">{{ p.t }}</span>
        </button>
      </div>
    </div>
    <PillTabs v-model="tab" :tabs="tabs" />
    <UsuariosTab v-if="tab === 'usuarios'" :org-id="orgId" @cambio="progreso.recargar" />
    <PersonasTab v-else-if="tab === 'personas'" :org-id="orgId" @cambio="progreso.recargar" />
    <EquiposTab v-else-if="tab === 'equipos'" :org-id="orgId" @cambio="progreso.recargar" />
    <InscribirmeTab v-else-if="tab === 'inscribirme'" :org-id="orgId" @cambio="progreso.recargar" />
    <LigasTab v-else :org-id="orgId" :org-tipo="area.orgTipo ?? 'ESCUELA'" />
  </div>
</template>
