<script setup lang="ts">
import { ref } from 'vue'
import { UserPlus, Users } from 'lucide-vue-next'
import { org } from '@/api'
import { useAsync } from '@/composables/useAsync'
import { iniciales } from '@/lib/dominio'
import AsyncBlock from '@/components/AsyncBlock.vue'
import EmptyState from '@/components/EmptyState.vue'
import InvitarModal from '@/components/InvitarModal.vue'
const props = defineProps<{ orgId: string }>()
const datos = useAsync(() => org.organizadores(props.orgId))
const invitar = ref(false)
</script>
<template>
  <div class="col">
    <div class="row"><div class="grow"><h2>Equipo de organización</h2><p class="sub">Personas que pueden crear y gestionar ligas en tu organización.</p></div><button class="btn s" @click="invitar = true"><UserPlus :size="17" /> Invitar organizador</button></div>
    <AsyncBlock :cargando="datos.cargando.value" :error="datos.error.value" :tiene="!!datos.data.value" @reintentar="datos.recargar">
      <EmptyState v-if="!datos.data.value?.length" texto="Todavía no hay más organizadores"><template #icono><Users :size="40" /></template></EmptyState>
      <div v-else class="card flat list"><div v-for="u in datos.data.value" :key="u.usuarioId" class="list-item"><span class="avatar">{{ iniciales(u.nombre || u.email) }}</span><div class="grow"><div class="strong">{{ u.nombre || u.email }}</div><div v-if="u.nombre" class="small muted">{{ u.email }}</div></div><span class="chip">Organizador</span></div></div>
    </AsyncBlock>
    <InvitarModal v-if="invitar" :org-id="orgId" rol-fijo="ORGANIZADOR_LIGAS" @cerrar="invitar = false" @hecho="datos.recargar" />
  </div>
</template>
