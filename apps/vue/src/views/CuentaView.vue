<script setup lang="ts">
import { computed, reactive } from 'vue'
import { useRouter } from 'vue-router'
import { Download, LogOut, Trash2, Mail, Bell } from 'lucide-vue-next'
import { auth as apiAuth, cuenta, notificaciones } from '@/api'
import { useAsync } from '@/composables/useAsync'
import { useAcciones } from '@/composables/useAcciones'
import { useAuth } from '@/stores/auth'
import { ETQ_NOTIF, ETQ_ROL, ETQ_TIPO_ORG } from '@/lib/dominio'
import PageHeader from '@/components/PageHeader.vue'
import AsyncBlock from '@/components/AsyncBlock.vue'

const a = useAuth(), router = useRouter()
const { ejecutar, ocupado, ui } = useAcciones()
const perfil = reactive({ nombre: '', telefono: '' })
const carga = useAsync(async () => { const p = await cuenta.perfil(); perfil.nombre = p.nombre ?? ''; perfil.telefono = p.telefono ?? ''; return p })
const prefs = useAsync(() => notificaciones.preferencias())
const pw = reactive({ actual: '', nueva: '', repetir: '' })
const adminOrgs = computed(() => a.pertenencias.filter((p) => p.rol === 'ADMIN_ESCUELAS' || (p.rol === 'ORGANIZADOR_LIGAS' && !p.coorganizador)).filter((p, i, l) => p.organizacionId && l.findIndex((x) => x.organizacionId === p.organizacionId) === i))
const org = reactive({ id: '', d: { nombre: '', cif: '', ciudad: '', direccion: '', codigoPostal: '', provincia: '', telefono: '', emailContacto: '', web: '' } })
async function cargarOrg() { if (org.id) Object.assign(org.d, await cuenta.organizacion(org.id)) }

const guardarPerfil = () => ejecutar(async () => { await cuenta.guardarPerfil(perfil.nombre, perfil.telefono); ui.ok('Perfil guardado') })
const guardarOrg = () => ejecutar(async () => { await cuenta.guardarOrganizacion(org.id, org.d); ui.ok('Datos de la organización guardados') })
async function cambiarPw() {
  if (pw.nueva.length < 8) return ui.avisar('La nueva contraseña debe tener al menos 8 caracteres.', 'error')
  if (pw.nueva !== pw.repetir) return ui.avisar('Las contraseñas no coinciden.', 'error')
  await ejecutar(async () => { await apiAuth.cambiarPassword(pw.actual, pw.nueva); ui.ok('Contraseña cambiada'); Object.assign(pw, { actual: '', nueva: '', repetir: '' }) })
}
async function pref(tipo: string, campo: 'app' | 'email', v: boolean) {
  const p = prefs.data.value?.find((x) => x.tipo === tipo); if (!p) return
  p[campo] = v
  await ejecutar(() => notificaciones.guardarPreferencia(tipo, p.app, p.email))
}
async function exportar() {
  await ejecutar(async () => {
    const d = await cuenta.exportar()
    const blob = new Blob([typeof d === 'string' ? d : JSON.stringify(d, null, 2)], { type: 'application/json' })
    const l = document.createElement('a'); l.href = URL.createObjectURL(blob); l.download = 'mis-datos-ligaria.json'; l.click(); URL.revokeObjectURL(l.href)
  })
}
async function eliminar() {
  if (!(await ui.confirmar('¿Eliminar tu cuenta?', { texto: 'Se borrarán tus datos de forma definitiva. Esta acción no se puede deshacer.', peligro: true, etiqueta: 'Eliminar cuenta' }))) return
  await ejecutar(async () => { await cuenta.eliminarCuenta(); router.replace({ name: 'login' }) })
}
function salir() { a.logout(); router.replace({ name: 'login' }) }
</script>
<template>
  <div class="pagina" style="padding-top: 26px">
    <PageHeader titulo="Mi cuenta" :sub="a.email ?? ''"><button class="btn ghost s" @click="salir"><LogOut :size="16" /> Cerrar sesión</button></PageHeader>
    <AsyncBlock :cargando="carga.cargando.value" :error="carga.error.value" :tiene="!!carga.data.value" @reintentar="carga.recargar">
      <div class="col gap-l">
        <div class="card col"><h3>Mis roles</h3><div class="row wrap"><span v-for="(p, i) in a.pertenencias" :key="i" class="chip gris">{{ ETQ_ROL[p.rol] }}<template v-if="p.organizacion"> · {{ p.organizacion }}</template><template v-if="p.organizacionTipo && p.organizacionTipo !== 'ESCUELA'"> ({{ ETQ_TIPO_ORG[p.organizacionTipo] }})</template></span></div></div>

        <form class="card col" @submit.prevent="guardarPerfil"><h3>Perfil</h3>
          <div class="form-grid"><div class="field"><label>Nombre completo</label><input v-model="perfil.nombre" class="input" /></div><div class="field"><label>Teléfono</label><input v-model="perfil.telefono" class="input" type="tel" /></div></div>
          <button class="btn" style="align-self: flex-start" :disabled="ocupado">Guardar perfil</button></form>

        <form v-if="adminOrgs.length" class="card col" @submit.prevent="guardarOrg"><h3>Datos de la organización</h3>
          <div class="field"><label>Organización</label><select v-model="org.id" class="select" @change="cargarOrg"><option value="" disabled>Elige…</option><option v-for="o in adminOrgs" :key="o.organizacionId!" :value="o.organizacionId!">{{ o.organizacion }}</option></select></div>
          <template v-if="org.id"><div class="form-grid">
            <div class="field"><label>Nombre</label><input v-model="org.d.nombre" class="input" /></div><div class="field"><label>CIF</label><input v-model="org.d.cif" class="input" /></div>
            <div class="field"><label>Dirección</label><input v-model="org.d.direccion" class="input" /></div><div class="field"><label>Código postal</label><input v-model="org.d.codigoPostal" class="input" /></div>
            <div class="field"><label>Ciudad</label><input v-model="org.d.ciudad" class="input" /></div><div class="field"><label>Provincia</label><input v-model="org.d.provincia" class="input" /></div>
            <div class="field"><label>Teléfono</label><input v-model="org.d.telefono" class="input" /></div><div class="field"><label>Correo de contacto</label><input v-model="org.d.emailContacto" class="input" type="email" /></div>
            <div class="field"><label>Web</label><input v-model="org.d.web" class="input" /></div></div>
            <button class="btn" style="align-self: flex-start" :disabled="ocupado">Guardar organización</button></template></form>

        <div class="card col"><h3 class="row"><Bell :size="19" /> Notificaciones</h3>
          <div v-if="prefs.data.value" class="tabla-wrap"><table class="tabla"><thead><tr><th>Aviso</th><th class="num">En la app</th><th class="num"><Mail :size="14" style="vertical-align: -2px" /> Correo</th></tr></thead>
            <tbody><tr v-for="p in prefs.data.value" :key="p.tipo"><td>{{ ETQ_NOTIF[p.tipo] ?? p.tipo }}</td>
              <td class="num"><span class="switch" style="display: inline-block"><input type="checkbox" :checked="p.app" @change="pref(p.tipo, 'app', ($event.target as HTMLInputElement).checked)" /></span></td>
              <td class="num"><span class="switch" style="display: inline-block"><input type="checkbox" :checked="p.email" @change="pref(p.tipo, 'email', ($event.target as HTMLInputElement).checked)" /></span></td></tr></tbody></table></div></div>

        <form class="card col" @submit.prevent="cambiarPw"><h3>Cambiar contraseña</h3>
          <div class="form-grid"><div class="field"><label>Contraseña actual</label><input v-model="pw.actual" class="input" type="password" autocomplete="current-password" /></div><div class="field"><label>Nueva</label><input v-model="pw.nueva" class="input" type="password" autocomplete="new-password" /></div><div class="field"><label>Repetir</label><input v-model="pw.repetir" class="input" type="password" autocomplete="new-password" /></div></div>
          <button class="btn" style="align-self: flex-start" :disabled="ocupado || !pw.actual">Cambiar contraseña</button></form>

        <div class="card col"><h3>Privacidad y datos</h3><p class="sub">Puedes descargar una copia de tus datos o eliminar tu cuenta definitivamente.</p>
          <div class="row wrap"><button class="btn outline s" @click="exportar"><Download :size="16" /> Descargar mis datos</button><button class="btn danger s" @click="eliminar"><Trash2 :size="16" /> Eliminar mi cuenta</button></div></div>
      </div>
    </AsyncBlock>
  </div>
</template>
