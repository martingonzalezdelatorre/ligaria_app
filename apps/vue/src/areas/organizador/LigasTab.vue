<script setup lang="ts">
import { ref } from 'vue'
import { useRouter } from 'vue-router'
import { Plus, Trophy, ChevronRight, Lock, Globe } from 'lucide-vue-next'
import { ligas } from '@/api'
import { useAsync } from '@/composables/useAsync'
import { ETQ_ESTADO_LIGA, ETQ_FORMATO, ETQ_TIPO_COMPETICION, fmtFecha, nombreDeporte } from '@/lib/dominio'
import AsyncBlock from '@/components/AsyncBlock.vue'
import EmptyState from '@/components/EmptyState.vue'
import CrearLigaModal from './CrearLigaModal.vue'

const props = defineProps<{ orgId: string; orgTipo?: string | null; coorganizador?: boolean }>()
const router = useRouter()
const datos = useAsync(() => ligas.deOrg(props.orgId))
const crear = ref(false)
const color = (e: string) => (e === 'en_curso' ? 'menta' : e === 'publicada' ? '' : e === 'borrador' ? 'gris' : e === 'cancelada' ? 'rojo' : 'gris')
const abrir = (id: string) => router.push({ name: 'liga', params: { ligaId: id } })
</script>
<template>
  <div class="col">
    <div class="row"><h2 class="grow">{{ coorganizador ? 'Ligas que co-organizo' : 'Ligas que organizo' }}</h2><button v-if="!coorganizador" class="btn s" @click="crear = true"><Plus :size="17" /> Nueva liga</button></div>
    <AsyncBlock :cargando="datos.cargando.value" :error="datos.error.value" :tiene="!!datos.data.value" @reintentar="datos.recargar">
      <EmptyState v-if="!datos.data.value?.length" texto="Aún no hay ligas" detalle="Crea tu primera liga, abre la inscripción y genera el calendario."><template #icono><Trophy :size="40" /></template>
        <button v-if="!coorganizador" class="btn" @click="crear = true"><Plus :size="17" /> Crear liga</button></EmptyState>
      <div class="grid c2"><div v-for="l in datos.data.value" :key="l.id" class="card hover col" @click="abrir(l.id)">
        <div class="row"><span class="avatar"><Trophy :size="19" /></span><div class="grow"><div class="strong" style="font-size: 17px">{{ l.nombre }}</div><div class="small muted">{{ nombreDeporte(l.deporte) }} · {{ ETQ_TIPO_COMPETICION[l.tipo ?? ''] ?? l.tipo }}</div></div><ChevronRight :size="18" class="muted" /></div>
        <div class="row wrap"><span class="chip" :class="color(l.estado)">{{ ETQ_ESTADO_LIGA[l.estado] ?? l.estado }}</span><span class="chip gris">{{ ETQ_FORMATO[l.formato ?? 'LIGA']?.split(' (')[0] }}</span>
          <span class="chip gris"><component :is="l.visibilidad === 'PRIVADA' ? Lock : Globe" :size="12" />{{ l.visibilidad === 'PRIVADA' ? 'Privada' : 'Pública' }}</span></div>
        <div v-if="l.fechaInicio" class="small muted">{{ fmtFecha(l.fechaInicio) }} → {{ fmtFecha(l.fechaFin) }}</div>
      </div></div>
    </AsyncBlock>
    <CrearLigaModal v-if="crear" :org-id="orgId" :org-tipo="orgTipo" @cerrar="crear = false" @creada="datos.recargar" />
  </div>
</template>
