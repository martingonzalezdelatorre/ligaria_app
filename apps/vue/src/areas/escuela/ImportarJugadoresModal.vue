<script setup lang="ts">
import { computed, ref } from 'vue'
import { FileUp, Download, CheckCircle2, AlertTriangle } from 'lucide-vue-next'
import { org } from '@/api'
import type { JugadorLite } from '@/api/types'
import { edadDeportiva } from '@/lib/dominio'
import { leerJugadores, MODELO_IMPORTACION, MOTIVOS, type FilaImport } from '@/lib/importar'
import { useUi } from '@/stores/ui'
import AppModal from '@/components/AppModal.vue'

const props = defineProps<{ orgId: string; existentes: JugadorLite[] }>()
const emit = defineEmits<{ cerrar: []; hecho: [] }>()
const ui = useUi()
const fase = ref<'entrada' | 'revision' | 'curso' | 'fin'>('entrada')
const texto = ref('')
const filas = ref<FilaImport[]>([])
const validas = computed(() => filas.value.filter((f) => !f.motivo))
const invalidas = computed(() => filas.value.filter((f) => f.motivo))
const hechas = ref(0)
const fallos = ref<{ f: FilaImport; msg: string }[]>([])
const creados = ref(0)
const correosOk = ref<boolean | null>(null)

async function archivo(e: Event) {
  const f = (e.target as HTMLInputElement).files?.[0]
  if (!f) return
  const buf = await f.arrayBuffer()
  try { texto.value = new TextDecoder('utf-8', { fatal: true }).decode(buf) } catch { texto.value = new TextDecoder('windows-1252').decode(buf) }
  revisar()
}
function revisar() {
  filas.value = leerJugadores(texto.value, props.existentes)
  if (!filas.value.length) return ui.avisar('No se encontraron filas en el texto.', 'error')
  fase.value = 'revision'
}
function descargarModelo() {
  const a = document.createElement('a'); a.href = URL.createObjectURL(new Blob(['﻿' + MODELO_IMPORTACION], { type: 'text/csv' })); a.download = 'modelo-jugadores.csv'; a.click(); URL.revokeObjectURL(a.href)
}
async function importar() {
  fase.value = 'curso'; hechas.value = 0; creados.value = 0; fallos.value = []
  const correos = new Set<string>()
  for (const f of validas.value) {
    try {
      if (f.correo && edadDeportiva(f.fecha!) < 18) {
        await org.crearJugadorConTutores(props.orgId, f.nombre, f.apellidos, f.fecha!, [{ nombre: f.tutor || f.correo, parentesco: f.parentesco, email: f.correo, telefono: f.telefono }])
        correos.add(f.correo)
      } else await org.crearJugador(props.orgId, f.nombre, f.apellidos, f.fecha!)
      creados.value++
    } catch (e) { fallos.value.push({ f, msg: (e as Error).message }) }
    hechas.value++
  }
  if (correos.size) {
    const l = [...correos]; let ok = true
    for (let i = 0; i < l.length; i += 10) { try { await org.invitacionesFamilia(props.orgId, l.slice(i, i + 10)) } catch { ok = false } }
    correosOk.value = ok
  }
  fase.value = 'fin'
  if (creados.value) emit('hecho')
}
</script>

<template>
  <AppModal titulo="Importar jugadores" ancho @cerrar="emit('cerrar')">
    <template v-if="fase === 'entrada'">
      <p class="sub">Pega las filas desde Excel o carga un archivo CSV. Columnas: nombre, apellidos, fecha de nacimiento y, opcionalmente, tutor y correo del tutor.</p>
      <textarea v-model="texto" class="textarea" style="min-height: 180px; font-family: ui-monospace, monospace; font-size: 13px" :placeholder="MODELO_IMPORTACION" />
      <div class="row wrap">
        <label class="btn outline s"><FileUp :size="16" /> Cargar archivo<input type="file" accept=".csv,.tsv,.txt" style="display: none" @change="archivo" /></label>
        <button class="btn text s" @click="descargarModelo"><Download :size="16" /> Descargar modelo</button>
      </div>
    </template>
    <template v-else-if="fase === 'revision'">
      <div class="row wrap"><span class="chip menta">{{ validas.length }} válidas</span><span v-if="invalidas.length" class="chip rojo">{{ invalidas.length }} con errores (se omitirán)</span></div>
      <div class="card flat" style="max-height: 340px; overflow: auto"><table class="tabla"><thead><tr><th>#</th><th>Jugador</th><th>Nacimiento</th><th>Tutor</th><th>Estado</th></tr></thead>
        <tbody><tr v-for="f in filas" :key="f.linea"><td>{{ f.linea }}</td><td>{{ f.nombre }} {{ f.apellidos }}</td><td>{{ f.fecha ?? '—' }}</td><td>{{ f.correo || '—' }}</td>
          <td><span v-if="f.motivo" class="chip rojo">{{ MOTIVOS[f.motivo] }}</span><span v-else class="chip menta">OK</span></td></tr></tbody></table></div>
    </template>
    <template v-else-if="fase === 'curso'">
      <div class="estado"><div class="spinner" /><p>Importando {{ hechas }} de {{ validas.length }}…</p></div>
    </template>
    <template v-else>
      <div class="info row"><CheckCircle2 :size="22" /><div><strong>{{ creados }} jugadores creados</strong><div v-if="correosOk === true" class="small sub">Se han enviado las invitaciones a las familias.</div><div v-else-if="correosOk === false" class="small" style="color: var(--naranja)">No se pudieron enviar algunos correos a las familias.</div></div></div>
      <div v-if="fallos.length" class="avisos col"><strong class="row"><AlertTriangle :size="18" /> {{ fallos.length }} no se pudieron crear</strong><div v-for="x in fallos" :key="x.f.linea" class="small">Fila {{ x.f.linea }} · {{ x.f.nombre }} {{ x.f.apellidos }}: {{ x.msg }}</div></div>
    </template>
    <template #pie>
      <template v-if="fase === 'entrada'"><button class="btn ghost" @click="emit('cerrar')">Cancelar</button><button class="btn" :disabled="!texto.trim()" @click="revisar">Revisar</button></template>
      <template v-else-if="fase === 'revision'"><button class="btn ghost" @click="fase = 'entrada'">Atrás</button><button class="btn" :disabled="!validas.length" @click="importar">Importar {{ validas.length }} jugadores</button></template>
      <template v-else-if="fase === 'fin'"><button class="btn" @click="emit('cerrar')">Terminar</button></template>
    </template>
  </AppModal>
</template>
