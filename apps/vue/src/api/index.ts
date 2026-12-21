import { http, sesion } from './client'
import type * as T from './types'

const q = encodeURIComponent
const iso = (d?: string | Date | null) => (d ? (typeof d === 'string' ? d.slice(0, 10) : d.toISOString().slice(0, 10)) : null)

export const auth = {
  login: async (email: string, password: string) => {
    const r = await http.post('/api/auth/login', { email: email.trim(), password })
    sesion.fijar(r.accessToken)
  },
  solicitarReset: (email: string) => http.post('/api/auth/solicitar-reset', { email: email.trim() }),
  cambiarPassword: (passwordActual: string, passwordNueva: string) =>
    http.post('/api/auth/cambiar-password', { passwordActual, passwordNueva }),
  restablecer: (email: string, token: string, passwordNueva: string) =>
    http.post('/api/auth/restablecer-password', { email, token, passwordNueva }),
  me: async (): Promise<T.Pertenencia[]> => (await http.get('/api/auth/me')).pertenencias ?? [],
  logout: () => sesion.fijar(null),
}

export const cuenta = {
  perfil: () => http.get<T.Perfil>('/api/mi-perfil'),
  guardarPerfil: (nombre: string, telefono: string) => http.put('/api/mi-perfil', { nombre: nombre.trim(), telefono: telefono.trim() }),
  organizacion: (id: string) => http.get<T.DatosOrganizacion>(`/api/organizaciones/${id}`),
  guardarOrganizacion: (id: string, d: T.DatosOrganizacion) => http.put(`/api/organizaciones/${id}`, d),
  exportar: (jugador?: string) => http.get('/api/mis-datos', { jugador }),
  eliminarCuenta: async () => { await http.del('/api/mi-cuenta'); sesion.fijar(null) },
  consentimientos: (organizacion?: string) => http.get<T.Consentimiento[]>('/api/consentimientos', { organizacion }),
  darConsentimiento: (jugadorId: string) => http.put(`/api/jugadores/${jugadorId}/consentimiento`),
  retirarConsentimiento: (jugadorId: string) => http.del(`/api/jugadores/${jugadorId}/consentimiento`),
}

export const ligas = {
  mis: () => http.get<T.Liga[]>('/api/ligas'),
  deOrg: (org: string) => http.get<T.Liga[]>('/api/ligas', { organizacion: org }),
  abiertas: () => http.get<T.LigaAbierta[]>('/api/ligas/abiertas'),
  crear: (org: string, b: Record<string, unknown>) => http.post(`/api/organizaciones/${org}/ligas`, b),
  editar: (id: string, nombre: string, fechaInicio?: string | null, fechaFin?: string | null) =>
    http.put(`/api/ligas/${id}`, { nombre, fechaInicio: iso(fechaInicio), fechaFin: iso(fechaFin) }),
  publicar: (id: string) => http.post(`/api/ligas/${id}/publicar`),
  finalizar: (id: string) => http.post(`/api/ligas/${id}/finalizar`),
  reabrir: (id: string) => http.post(`/api/ligas/${id}/reabrir`),
  categoriaEquipo: (id: string, categoria: string) => http.put(`/api/ligas/${id}/categoria-equipo`, { categoria }),
  marcador: (id: string, m: T.Marcador) => http.put(`/api/ligas/${id}/marcador`, m),
  puntuacion: (id: string, p: T.Puntuacion) => http.put(`/api/ligas/${id}/puntuacion`, p),
  desempate: (id: string, criterios: string[]) => http.put(`/api/ligas/${id}/desempate`, { criterios }),
  categorias: (id: string) => http.get<T.CategoriaLiga[]>(`/api/ligas/${id}/categorias`),
  crearCategoria: (id: string, b: { nombre: string; genero?: string | null; edadMin?: number | null; edadMax?: number | null; nivel?: string | null }) =>
    http.post(`/api/ligas/${id}/categorias`, b),
  eliminarCategoria: (categoriaId: string) => http.del(`/api/categorias/${categoriaId}`),

  inscripciones: (id: string) => http.get<T.Inscripcion[]>(`/api/ligas/${id}/inscripciones`),
  inscripcionesEscuela: (org: string) => http.get<T.Inscripcion[]>(`/api/organizaciones/${org}/inscripciones`),
  inscribir: (id: string, equipoId: string, categoriaId?: string | null) =>
    http.post(`/api/ligas/${id}/inscripciones`, { equipoId, categoriaId: categoriaId ?? null }),
  resolverInscripcion: (id: string, aceptar: boolean) => http.post(`/api/inscripciones/${id}/resolver`, { aceptar }),

  escuelasInvitables: () => http.get<T.EscuelaInvitable[]>('/api/escuelas-invitables'),
  invitaciones: (id: string) => http.get<T.InvitacionLiga[]>(`/api/ligas/${id}/invitaciones`),
  invitarEscuela: (id: string, organizacionId: string) => http.post(`/api/ligas/${id}/invitaciones`, { organizacionId }),
  retirarInvitacion: (id: string, escuelaId: string) => http.del(`/api/ligas/${id}/invitaciones/${escuelaId}`),
  misInvitaciones: () => http.get<T.MiInvitacion[]>('/api/invitaciones-liga'),
  responderInvitacion: (id: string, escuelaId: string, aceptar: boolean) =>
    http.post(`/api/ligas/${id}/invitaciones/${escuelaId}/responder`, { aceptar }),

  organizadores: (id: string) => http.get<T.OrganizadorLiga[]>(`/api/ligas/${id}/organizadores`),
  asignarOrganizador: (id: string, email: string) => http.post<string>(`/api/ligas/${id}/organizadores`, { email: email.trim() }),
  quitarInvitacionOrganizador: (id: string, email: string) => http.del(`/api/ligas/${id}/organizadores/invitacion?email=${q(email.trim())}`),
  quitarOrganizador: (id: string, usuarioId: string) => http.del(`/api/ligas/${id}/organizadores/${usuarioId}`),

  encuentros: (id: string) => http.get<T.Encuentro[]>(`/api/ligas/${id}/encuentros`),
  descansos: (id: string) => http.get<T.Descanso[]>(`/api/ligas/${id}/descansos`),
  pasanDirecto: (id: string) => http.get<T.Descanso[]>(`/api/ligas/${id}/pasan-directo`),
  clasificacion: (id: string) => http.get<T.FilaClasificacion[]>(`/api/ligas/${id}/clasificacion`),
  generarCalendario: (id: string, b: { inicio?: string | null; diasEntreJornadas: number; vueltas: number; grupos?: number | null; individuales: number; dobles: number }) =>
    http.post<number>(`/api/ligas/${id}/calendario`, { ...b, inicio: iso(b.inicio) }),
  generarEliminatoria: (id: string, b: { inicio?: string | null; individuales: number; dobles: number }) =>
    http.post<number>(`/api/ligas/${id}/eliminatoria`, { ...b, inicio: iso(b.inicio) }),
  generarPlayoff: (id: string, b: { clasifican: number; inicio?: string | null; individuales: number; dobles: number }) =>
    http.post<number>(`/api/ligas/${id}/playoff`, { ...b, inicio: iso(b.inicio) }),
}

export const encuentros = {
  detalle: (id: string) => http.get<T.DetalleEncuentro>(`/api/encuentros/${id}`),
  resultado: (id: string, b: unknown) => http.put(`/api/encuentros/${id}/resultado`, b),
  programar: (id: string, fechaHora: Date | null, sede: string | null, pista: string | null) =>
    http.put(`/api/encuentros/${id}/programacion`, { fechaHora: fechaHora?.toISOString() ?? null, sede, pista }),
  estado: (id: string, estado: string) => http.put(`/api/encuentros/${id}/estado`, { estado }),
  convocatorias: (encuentro?: string) => http.get<T.Convocatoria[]>('/api/convocatorias', { encuentro }),
  responderConvocatoria: (id: string, jugadorId: string, asiste: boolean) =>
    http.put(`/api/encuentros/${id}/convocatoria/respuesta`, { jugadorId, asiste }),
  convocar: (id: string, equipoId: string, jugadores: string[]) =>
    http.put(`/api/encuentros/${id}/convocatoria`, { equipoId, jugadores }),
}

export const entrenos = {
  mis: () => http.get<T.Entreno[]>('/api/entrenos'),
  crear: (b: { equipoId: string; fechaHora: Date; duracionMin?: number | null; lugar?: string | null; notas?: string | null }) =>
    http.post('/api/entrenos', { ...b, fechaHora: b.fechaHora.toISOString() }),
  editar: (id: string, b: { equipoId: string; fechaHora: Date; duracionMin?: number | null; lugar?: string | null; notas?: string | null }) =>
    http.put(`/api/entrenos/${id}`, { ...b, fechaHora: b.fechaHora.toISOString() }),
  eliminar: (id: string) => http.del(`/api/entrenos/${id}`),
}

export const familia = {
  misEquipos: () => http.get<T.MiEquipo[]>('/api/mis-equipos'),
  misFichas: () => http.get<T.Ficha[]>('/api/mis-fichas'),
  misJugadoresEquipo: () => http.get<T.JugadorMio[]>('/api/mis-jugadores-equipo'),
  anadirHijo: (org: string, nombre: string, apellidos: string, fechaNacimiento: string, parentesco: string) =>
    http.post(`/api/organizaciones/${org}/hijos`, { nombre, apellidos, fechaNacimiento: iso(fechaNacimiento), parentesco }),
  editarHijo: (id: string, nombre: string, apellidos: string, fechaNacimiento: string) =>
    http.put(`/api/hijos/${id}`, { nombre, apellidos, fechaNacimiento: iso(fechaNacimiento), parentesco: null }),
  borrarHijo: (id: string) => http.del(`/api/hijos/${id}`),
}

export const org = {
  jugadores: (o: string) => http.get<T.JugadorLite[]>(`/api/organizaciones/${o}/jugadores`),
  crearJugador: (o: string, nombre: string, apellidos: string, fechaNacimiento: string) =>
    http.post(`/api/organizaciones/${o}/jugadores`, { nombre, apellidos, fechaNacimiento: iso(fechaNacimiento) }),
  crearJugadorConTutores: (o: string, nombre: string, apellidos: string, fechaNacimiento: string, tutores: unknown[]) =>
    http.post(`/api/organizaciones/${o}/jugadores-con-tutores`, { nombre, apellidos, fechaNacimiento: iso(fechaNacimiento), tutores }),
  equipos: (o: string) => http.get<T.EquipoLite[]>(`/api/organizaciones/${o}/equipos`),
  crearEquipo: (o: string, nombre: string, deporte: string, categoria?: string | null) =>
    http.post(`/api/organizaciones/${o}/equipos`, { nombre, deporte, categoria: categoria ?? null }),
  usuarios: (o: string) => http.get<T.UsuarioOrg[]>(`/api/organizaciones/${o}/usuarios`),
  invitar: (o: string, email: string, rol: T.Rol, jugadorId?: string | null) =>
    http.post(`/api/organizaciones/${o}/invitaciones`, { email, rol, jugadorId: jugadorId ?? null }),
  invitacionesFamilia: (o: string, emails: string[]) => http.post(`/api/organizaciones/${o}/invitaciones-familia`, { emails }),
  tieneInscripciones: async (o: string) => (await http.get(`/api/organizaciones/${o}/inscripciones/existen`)) === true,
  organizadores: (o: string) => http.get<T.UsuarioOrg[]>(`/api/organizaciones/${o}/organizadores`),
  tutoresDe: (jugadores: string[]) => (jugadores.length ? http.post<T.TutorJugador[]>('/api/tutores/consulta', { jugadores }) : Promise.resolve([])),
  anadirTutor: (jugadorId: string, t: unknown) => http.post(`/api/jugadores/${jugadorId}/tutores`, t),
}

export const equipos = {
  actualizar: (id: string, nombre: string, categoria?: string | null) => http.put(`/api/equipos/${id}`, { nombre, categoria: categoria ?? null }),
  eliminar: (id: string) => http.del(`/api/equipos/${id}`),
  jugadores: (id: string) => http.get<T.JugadorEquipo[]>(`/api/equipos/${id}/jugadores`),
  anadirJugador: (id: string, jugadorId: string) => http.post(`/api/equipos/${id}/jugadores`, { jugadorId }),
  quitarJugador: (id: string, jugadorId: string) => http.del(`/api/equipos/${id}/jugadores/${jugadorId}`),
  entrenadores: (id: string) => http.get<T.UsuarioOrg[]>(`/api/equipos/${id}/entrenadores`),
  asignarEntrenador: (id: string, usuarioId: string) => http.post(`/api/equipos/${id}/entrenadores`, { usuarioId }),
  quitarEntrenador: (id: string, usuarioId: string) => http.del(`/api/equipos/${id}/entrenadores/${usuarioId}`),
}

export const admin = {
  organizaciones: () => http.get<T.OrganizacionAdmin[]>('/api/admin/organizaciones'),
  crearOrganizacion: (nombre: string, tipo: string, ciudad?: string | null) => http.post('/api/admin/organizaciones', { nombre, tipo, ciudad: ciudad || null }),
}

/** Suscripción: estado de mis organizaciones y, para el administrador de la plataforma, planes y pagos. */
export const suscripciones = {
  mias: () => http.get<T.SuscripcionOrg[]>('/api/suscripcion/mia'),
  resumen: () => http.get<T.ResumenSuscripciones>('/api/admin/suscripciones'),
  pagos: (org: string) => http.get<T.PagoSuscripcion[]>(`/api/admin/organizaciones/${org}/pagos`),
  cambiar: (org: string, b: { plan: string; pruebaHasta?: string | null; suscripcionHasta?: string | null; nota?: string | null }) =>
    http.put(`/api/admin/organizaciones/${org}/suscripcion`, b),
  registrarPago: (org: string, b: { plan: string; importe?: number | null; referencia?: string | null; meses?: number | null }) =>
    http.post(`/api/admin/organizaciones/${org}/pagos`, b),
}

export const textos = {
  listar: (o: string) => http.get<T.TextoLegal[]>(`/api/organizaciones/${o}/textos-legales`),
  guardar: (o: string, id: string | null, b: Omit<T.TextoLegal, 'id' | 'version' | 'aceptaciones'>) =>
    id ? http.put(`/api/textos-legales/${id}`, b) : http.post(`/api/organizaciones/${o}/textos-legales`, b),
  activo: (id: string, activo: boolean) => http.put(`/api/textos-legales/${id}/activo`, { activo }),
  eliminar: (id: string) => http.del(`/api/textos-legales/${id}`),
  versiones: (id: string) => http.get<T.TextoLegalVersion[]>(`/api/textos-legales/${id}/versiones`),
  pendientes: (jugador?: string, proceso?: string) => http.get<T.TextoPendiente[]>('/api/textos-legales/pendientes', { jugador, proceso }),
  aceptar: (jugadorId: string, textoId: string, version: number) => http.put(`/api/jugadores/${jugadorId}/textos-legales/${textoId}`, { version }),
}

export const notificaciones = {
  listar: (limite = 50) => http.get<T.Notificacion[]>('/api/notificaciones', { limite }),
  leida: (id: string) => http.put(`/api/notificaciones/${id}/leida`),
  todasLeidas: () => http.put('/api/notificaciones/leidas'),
  preferencias: () => http.get<T.PrefNotificacion[]>('/api/notificaciones/preferencias'),
  guardarPreferencia: (tipo: string, app: boolean, email: boolean) =>
    http.put(`/api/notificaciones/preferencias/${q(tipo)}`, { app, email }),
}
