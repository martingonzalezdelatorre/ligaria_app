<script setup lang="ts">
import { reactive, ref } from 'vue'
import { Building2, Plus, Trophy } from 'lucide-vue-next'
import { admin, ligas } from '@/api'
import { useAsync } from '@/composables/useAsync'
import { useAcciones } from '@/composables/useAcciones'
import { ETQ_ESTADO_LIGA, ETQ_TIPO_ORG, nombreDeporte } from '@/lib/dominio'
import PillTabs from '@/components/PillTabs.vue'
import AsyncBlock from '@/components/AsyncBlock.vue'
import AppModal from '@/components/AppModal.vue'
import EmptyState from '@/components/EmptyState.vue'
import type { Area } from '@/stores/auth'
defineProps<{ area: Area }>()
const { ejecutar, ocupado, ui } = useAcciones()
const tab = ref('orgs')
const orgs = useAsync(() => admin.organizaciones())
const lg = useAsync(() => ligas.mis())
const f = reactive({ abierto: false, nombre: '', tipo: 'ESCUELA', ciudad: '' })
async function crear() {
  if (!f.nombre.trim()) return ui.avisar('Indica el nombre.', 'error')
  await ejecutar(async () => { await admin.crearOrganizacion(f.nombre.trim(), f.tipo, f.ciudad.trim()); ui.ok('Organización creada'); f.abierto = false; f.nombre = ''; f.ciudad = ''; await orgs.recargar() })
}
</script>
<template>
  <div class="col gap-l">
    <PillTabs v-model="tab" :tabs="[{ id: 'orgs', titulo: 'Organizaciones' }, { id: 'ligas', titulo: 'Ligas' }]" />
    <template v-if="tab === 'orgs'">
      <div class="row"><h2 class="grow">Organizaciones</h2><button class="btn s" @click="f.abierto = true"><Plus :size="17" /> Nueva organización</button></div>
      <AsyncBlock :cargando="orgs.cargando.value" :error="orgs.error.value" :tiene="!!orgs.data.value" @reintentar="orgs.recargar">
        <EmptyState v-if="!orgs.data.value?.length" texto="Aún no hay organizaciones"><template #icono><Building2 :size="40" /></template></EmptyState>
        <div class="grid c2"><div v-for="o in orgs.data.value" :key="o.id" class="card col"><div class="row"><span class="avatar"><Building2 :size="19" /></span><div class="grow"><div class="strong" style="font-size: 17px">{{ o.nombre }}</div><div class="small muted">{{ o.ciudad || 'Sin ciudad' }}</div></div></div>
          <div class="row wrap"><span class="chip gris">{{ ETQ_TIPO_ORG[o.tipo] ?? o.tipo }}</span><span class="chip" :class="o.activa ? 'menta' : 'rojo'">{{ o.activa ? 'Activa' : 'Inactiva' }}</span><span class="chip gris">{{ o.administradores ?? 0 }} admin.</span></div></div></div>
      </AsyncBlock>
    </template>
    <AsyncBlock v-else :cargando="lg.cargando.value" :error="lg.error.value" :tiene="!!lg.data.value" @reintentar="lg.recargar">
      <EmptyState v-if="!lg.data.value?.length" texto="No hay ligas"><template #icono><Trophy :size="40" /></template></EmptyState>
      <div v-else class="card flat list"><RouterLink v-for="l in lg.data.value" :key="l.id" :to="{ name: 'liga', params: { ligaId: l.id } }" class="list-item click" style="color: inherit; text-decoration: none"><span class="avatar"><Trophy :size="19" /></span><div class="grow"><div class="strong">{{ l.nombre }}</div><div class="small muted">{{ nombreDeporte(l.deporte) }}</div></div><span class="chip gris">{{ ETQ_ESTADO_LIGA[l.estado] ?? l.estado }}</span></RouterLink></div>
    </AsyncBlock>
  </div>
  <AppModal v-if="f.abierto" titulo="Nueva organización" @cerrar="f.abierto = false">
    <div class="field"><label>Nombre</label><input v-model="f.nombre" class="input" autofocus /></div>
    <div class="field"><label>Tipo</label><select v-model="f.tipo" class="select"><option v-for="(n, k) in ETQ_TIPO_ORG" :key="k" :value="k">{{ n }}</option></select></div>
    <div class="field"><label>Ciudad</label><input v-model="f.ciudad" class="input" /></div>
    <template #pie><button class="btn ghost" @click="f.abierto = false">Cancelar</button><button class="btn" :disabled="ocupado" @click="crear">Crear</button></template>
  </AppModal>
</template>
