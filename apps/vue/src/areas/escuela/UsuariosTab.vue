<script setup lang="ts">
import { ref } from 'vue'
import { UserPlus, Users } from 'lucide-vue-next'
import { org } from '@/api'
import { useAsync } from '@/composables/useAsync'
import { ETQ_ROL, iniciales } from '@/lib/dominio'
import AsyncBlock from '@/components/AsyncBlock.vue'
import EmptyState from '@/components/EmptyState.vue'
import InvitarModal from '@/components/InvitarModal.vue'

const props = defineProps<{ orgId: string }>()
const emit = defineEmits<{ cambio: [] }>()
const datos = useAsync(() => org.usuarios(props.orgId))
const invitar = ref(false)
const colorRol = (r: string) => (r === 'ADMIN_ESCUELAS' ? 'naranja' : r === 'ENTRENADOR' ? 'menta' : 'gris')
</script>
<template>
  <div class="col">
    <div class="row"><h2 class="grow">Usuarios</h2><button class="btn s" @click="invitar = true"><UserPlus :size="17" /> Invitar</button></div>
    <AsyncBlock :cargando="datos.cargando.value" :error="datos.error.value" :tiene="!!datos.data.value" @reintentar="datos.recargar">
      <EmptyState v-if="!datos.data.value?.length" texto="No hay usuarios todavía"><template #icono><Users :size="40" /></template></EmptyState>
      <div v-else class="card flat list">
        <div v-for="u in datos.data.value" :key="u.usuarioId + u.rol" class="list-item">
          <span class="avatar">{{ iniciales(u.nombre || u.email) }}</span>
          <div class="grow"><div class="strong">{{ u.nombre || u.email }}</div><div v-if="u.nombre" class="small muted">{{ u.email }}</div></div>
          <span class="chip" :class="colorRol(u.rol)">{{ ETQ_ROL[u.rol] ?? u.rol }}</span>
        </div>
      </div>
    </AsyncBlock>
    <InvitarModal v-if="invitar" :org-id="orgId" @cerrar="invitar = false" @hecho="datos.recargar(); emit('cambio')" />
  </div>
</template>
