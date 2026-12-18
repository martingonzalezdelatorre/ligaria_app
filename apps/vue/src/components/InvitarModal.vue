<script setup lang="ts">
import { computed, onMounted, ref } from 'vue'
import { ShieldCheck, Dumbbell, Trophy, Baby, Users } from 'lucide-vue-next'
import { org } from '@/api'
import type { JugadorLite, Rol } from '@/api/types'
import { useAcciones } from '@/composables/useAcciones'
import AppModal from './AppModal.vue'

const props = defineProps<{ orgId: string; rolFijo?: Rol }>()
const emit = defineEmits<{ cerrar: []; hecho: [] }>()
const { ejecutar, ocupado, ui } = useAcciones()
const roles: { id: Rol; titulo: string; desc: string; icono: any }[] = [
  { id: 'ENTRENADOR', titulo: 'Entrenador', desc: 'Gestiona equipos, convocatorias y resultados.', icono: Dumbbell },
  { id: 'ADMIN_ESCUELAS', titulo: 'Administrador', desc: 'Gestiona toda la escuela.', icono: ShieldCheck },
  { id: 'ORGANIZADOR_LIGAS', titulo: 'Organizador de ligas', desc: 'Crea y gestiona competiciones.', icono: Trophy },
  { id: 'TUTOR', titulo: 'Madre/padre/tutor', desc: 'Sigue a sus hijos en las ligas.', icono: Users },
  { id: 'JUGADOR', titulo: 'Jugador', desc: 'Accede a su propia ficha.', icono: Baby },
]
const visibles = computed(() => (props.rolFijo ? roles.filter((r) => r.id === props.rolFijo) : roles))
const rol = ref<Rol>(props.rolFijo ?? 'ENTRENADOR')
const emails = ref('')
const jugadorId = ref('')
const jugadores = ref<JugadorLite[]>([])
const necesitaPersona = computed(() => rol.value === 'JUGADOR')
onMounted(async () => { if (!props.rolFijo) jugadores.value = await org.jugadores(props.orgId).catch(() => []) })

async function enviar() {
  const lista = [...new Set(emails.value.split(/[\s,;]+/).map((e) => e.trim()).filter(Boolean))]
  if (!lista.length || lista.some((e) => !/^\S+@\S+\.\S+$/.test(e))) return ui.avisar('Introduce correos válidos.', 'error')
  if (necesitaPersona.value && !jugadorId.value) return ui.avisar('Elige a qué jugador corresponde la invitación.', 'error')
  await ejecutar(async () => {
    for (const e of lista) await org.invitar(props.orgId, e, rol.value, necesitaPersona.value ? jugadorId.value : null)
    ui.ok(lista.length > 1 ? `${lista.length} invitaciones enviadas` : 'Invitación enviada')
    emit('hecho'); emit('cerrar')
  })
}
</script>
<template>
  <AppModal titulo="Invitar" @cerrar="emit('cerrar')">
    <div v-if="visibles.length > 1" class="col gap-s">
      <label v-for="r in visibles" :key="r.id" class="card row" :style="{ padding: '12px 14px', cursor: 'pointer', borderColor: rol === r.id ? 'var(--lima)' : undefined, background: rol === r.id ? 'var(--lima-suave)' : undefined }">
        <input v-model="rol" type="radio" :value="r.id" style="display: none" />
        <span class="avatar"><component :is="r.icono" :size="19" /></span><div class="grow"><div class="strong">{{ r.titulo }}</div><div class="small sub">{{ r.desc }}</div></div>
      </label>
    </div>
    <div v-if="necesitaPersona" class="field"><label>Jugador</label><select v-model="jugadorId" class="select"><option value="" disabled>Elige…</option><option v-for="j in jugadores" :key="j.id" :value="j.id">{{ j.nombre }} {{ j.apellidos }}</option></select></div>
    <div class="field"><label>Correo(s) electrónico(s)</label><textarea v-model="emails" class="textarea" style="min-height: 86px" placeholder="uno@correo.com, otro@correo.com" /><span class="hint">Recibirán un enlace para crear su cuenta. Puedes pegar varios separados por comas o saltos de línea.</span></div>
    <template #pie><button class="btn ghost" @click="emit('cerrar')">Cancelar</button><button class="btn" :disabled="ocupado" @click="enviar">Enviar invitación</button></template>
  </AppModal>
</template>
