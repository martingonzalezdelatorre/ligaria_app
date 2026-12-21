// Modelos de lectura (reflejan las respuestas de la API .NET, claves en camelCase).

export type Rol = 'ADMINISTRADOR' | 'ORGANIZADOR_LIGAS' | 'ADMIN_ESCUELAS' | 'ENTRENADOR' | 'TUTOR' | 'JUGADOR'
export type OrgTipo = 'ESCUELA' | 'AYUNTAMIENTO' | 'GRUPO_AMIGOS'

export interface Pertenencia {
  organizacionId: string | null
  organizacion: string | null
  rol: Rol
  organizacionTipo?: OrgTipo | null
  coorganizador?: boolean
}

export interface Marcador { juegos: number; sets: number; superTiebreak: boolean }
export interface Puntuacion { victoria: number; empate: number; derrota: number }

export type EstadoLiga = 'borrador' | 'publicada' | 'en_curso' | 'finalizada' | 'cancelada'
export type Formato = 'LIGA' | 'ELIMINATORIA' | 'MIXTO'

export interface Liga {
  id: string
  nombre: string
  estado: EstadoLiga
  deporte?: string | null
  organizacionId?: string | null
  deporteId?: string | null
  tipo?: string | null
  fechaInicio?: string | null
  fechaFin?: string | null
  visibilidad?: 'PUBLICA' | 'PRIVADA'
  puntosVictoria?: number
  puntosEmpate?: number
  puntosDerrota?: number
  formato?: Formato
  desempate?: string | null
  juegosPorSet?: number | null
  setsPorPartido?: number | null
  superTiebreak?: boolean
  categoriaEquipo?: string | null
}

export interface LigaAbierta {
  competicionId: string
  nombre: string
  deporteId: string
  deporte: string
  organizadora: string
  visibilidad?: string
  categoriaEquipo?: string | null
}

export interface InvitacionLiga { competicionId: string; organizacionId: string; escuela: string; ciudad?: string | null; estado: string }
export interface MiInvitacion { competicionId: string; organizacionId: string; nombre: string; deporte: string; organizadora: string }
export interface EscuelaInvitable { organizacionId: string; nombre: string; ciudad?: string | null }

export interface CategoriaLiga {
  categoriaId: string
  competicionId: string
  nombre: string
  genero?: string | null
  edadMin?: number | null
  edadMax?: number | null
  nivel?: string | null
}

export interface OrganizadorLiga { usuarioId?: string | null; email: string; nombre?: string | null; pendiente?: boolean }

export interface Inscripcion {
  inscripcionId: string
  competicionId: string
  equipoId: string
  equipo: string
  organizacionId: string
  escuela: string
  estado: 'pendiente' | 'aceptada' | 'rechazada' | 'retirada'
  categoria?: string | null
}

export interface Encuentro {
  encuentroId: string
  competicionId: string
  jornada: number
  estado: string
  localEquipoId: string
  local: string
  visitanteEquipoId: string
  visitante: string
  fecha?: string | null
  jornadaFecha?: string | null
  sede?: string | null
  pista?: string | null
  partidosLocal?: number | null
  partidosVisitante?: number | null
  incomparecencia?: 'local' | 'visitante' | null
  categoria?: string | null
  fase?: 'liga' | 'eliminatoria'
  grupo?: number | null
  llaves?: number | null
  llave?: number | null
}

export interface Descanso { jornada: number; equipoId: string; equipo: string; categoria?: string | null; llave?: number | null }

export interface FilaClasificacion {
  posicion: number
  equipoId: string
  equipo: string
  escuela: string
  pj: number; pg: number; pe: number; pp: number; puntos: number
  partidosF: number; partidosC: number
  setsF: number; setsC: number
  juegosF: number; juegosC: number
  categoria?: string | null
  grupo?: number | null
}

export interface PartidoDetalle {
  orden: number
  tipo: 'individual' | 'dobles'
  jugadores: { lado: 'local' | 'visitante'; jugadorId: string; nombreMostrado: string }[]
  sets: number[][]
}
export interface DetalleEncuentro { incomparecencia?: 'local' | 'visitante' | null; partidos: PartidoDetalle[] }

export interface Entreno { entrenoId: string; equipoId: string; equipo: string; fecha: string; duracionMin?: number | null; lugar?: string | null; notas?: string | null }

export interface Convocatoria {
  encuentroId: string
  equipoId: string
  equipo: string
  jugadorId: string
  nombreMostrado: string
  convocado: boolean
  asiste?: boolean | null
  esMio?: boolean
  puedeResponder?: boolean
  gestiona?: boolean
}

export interface MiEquipo { equipoId: string; equipo: string; organizacionId: string; organizacion: string; rol: string; competicionId?: string | null; competicion?: string | null }
export interface JugadorMio { equipoId: string; jugadorId: string; nombre: string }
export interface Ficha {
  jugadorId: string
  organizacionId?: string | null
  organizacion?: string | null
  nombre: string
  apellidos?: string | null
  fechaNacimiento?: string | null
  genero?: string | null
  nivel?: string | null
  manoDominante?: string | null
  relacion: 'propia' | 'tutor'
}

export interface JugadorLite { id: string; nombre: string; apellidos?: string | null; fechaNacimiento?: string | null }
export interface EquipoLite { id: string; nombre: string; deporte: string; categoria?: string | null }
export interface JugadorEquipo { jugadorId: string; nombre: string; apellidos?: string | null }
export interface UsuarioOrg { usuarioId: string; email?: string | null; nombre?: string | null; rol: Rol }
export interface OrganizacionAdmin { id: string; nombre: string; tipo: OrgTipo; ciudad?: string | null; activa: boolean; administradores?: number }

export interface TutorJugador { jugadorId: string; nombre?: string; email?: string; parentesco?: string | null; telefono?: string | null; estado?: string }
export interface Consentimiento { jugadorId: string; estado: 'pendiente' | 'otorgado' | 'retirado'; requerido: boolean; otorgadoEn?: string | null }

export interface TextoLegal { id: string; titulo: string; contenido: string; proceso: string; activo: boolean; obligatorio: boolean; version: number; aceptaciones?: number }
export interface TextoLegalVersion { version: number; titulo: string; contenido: string; creadoEn: string }
export interface TextoPendiente {
  jugadorId: string; jugadorNombre: string; textoLegalId: string; titulo: string; contenido: string
  proceso: string; obligatorio: boolean; version: number; esNuevaVersion: boolean
}

export interface Notificacion { id: string; tipo: string; titulo: string; cuerpo?: string | null; datos?: any; createdAt: string; leidaAt?: string | null }
export interface PrefNotificacion { tipo: string; app: boolean; email: boolean }

export interface DatosOrganizacion {
  nombre: string; cif?: string; ciudad?: string; direccion?: string; codigoPostal?: string
  provincia?: string; telefono?: string; emailContacto?: string; web?: string
}
export interface Perfil { nombre?: string; telefono?: string }

export interface SuscripcionOrg { organizacionId: string; organizacion: string; plan: string; estado: string; hasta?: string | null; diasRestantes?: number | null; gestiona: boolean }
export interface SuscripcionAdmin {
  organizacionId: string; nombre: string; tipo: string; ciudad?: string | null; activa: boolean; plan: string; estado: string
  pruebaHasta?: string | null; suscripcionHasta?: string | null; diasRestantes?: number | null; nota?: string | null; ultimoPago?: string | null
}
export interface ResumenSuscripciones { organizaciones: SuscripcionAdmin[]; fundadoresUsados: number; cupoFundador: number }
export interface PagoSuscripcion { id: string; fecha: string; plan: string; importe: number; periodoDesde: string; periodoHasta: string; referencia?: string | null }
