<script setup lang="ts">
import { computed } from 'vue'
import { Users, Trophy, CalendarDays, ClipboardList, GraduationCap, ShieldCheck } from 'lucide-vue-next'
import { useAuth } from '@/stores/auth'
import PageHeader from '@/components/PageHeader.vue'
const auth = useAuth()
const bloques = [
  { rol: 'ADMIN_ESCUELAS', icono: GraduationCap, t: 'Si administras una escuela', pasos: ['Da de alta a tus jugadores y vincula a sus madres, padres o tutores.', 'Crea equipos, añade jugadores y asigna un entrenador.', 'Inscribe tus equipos en las ligas abiertas.', 'Configura los textos legales que deben firmar las familias.'] },
  { rol: 'ORGANIZADOR_LIGAS', icono: Trophy, t: 'Si organizas ligas', pasos: ['Crea la liga: formato, reglas de marcador y puntuación.', 'Abre la inscripción y acepta los equipos.', 'Genera el calendario automáticamente.', 'Registra resultados y finaliza la liga.'] },
  { rol: 'ENTRENADOR', icono: ClipboardList, t: 'Si entrenas un equipo', pasos: ['Consulta tu próxima jornada y convoca a tus jugadores.', 'Registra el resultado al terminar cada partido.', 'Programa los entrenos del equipo.'] },
  { rol: 'TUTOR', icono: Users, t: 'Si eres madre, padre o tutor', pasos: ['Consulta el calendario y la clasificación de la liga de tus hijos.', 'Responde a las convocatorias de cada partido.', 'Firma los documentos que te pida la escuela.'] },
  { rol: 'JUGADOR', icono: CalendarDays, t: 'Si eres jugador', pasos: ['Mira tus próximos partidos y entrenos en el calendario.', 'Confirma tu asistencia a las convocatorias.'] },
]
const mios = computed(() => new Set(auth.pertenencias.map((p) => p.rol)))
const orden = computed(() => [...bloques].sort((a, b) => Number(mios.value.has(b.rol as any)) - Number(mios.value.has(a.rol as any))))
</script>
<template>
  <div class="pagina" style="padding-top: 26px">
    <PageHeader titulo="Tutorial" sub="Una guía rápida según tu papel en Ligaria." />
    <div class="grid c2">
      <div v-for="b in orden" :key="b.rol" class="card col" :style="{ borderColor: mios.has(b.rol as any) ? 'rgba(37, 99, 235, .45)' : undefined }">
        <div class="row"><span class="avatar"><component :is="b.icono" :size="20" /></span><h3 class="grow">{{ b.t }}</h3><span v-if="mios.has(b.rol as any)" class="chip"><ShieldCheck :size="12" /> Tu rol</span></div>
        <ol class="col gap-s" style="margin: 0; padding-left: 20px"><li v-for="p in b.pasos" :key="p" class="sub">{{ p }}</li></ol>
      </div>
    </div>
  </div>
</template>
