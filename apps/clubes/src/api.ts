const API = (import.meta.env.VITE_API_URL ?? 'http://localhost:5153').replace(/\/$/, '')
const CLAVE = 'ligaria_clubes_token'

export class ApiError extends Error {
  constructor(public status: number, message: string, public codigo?: string) {
    super(message)
  }
}

function caducado(jwt: string) {
  try {
    const exp = JSON.parse(atob(jwt.split('.')[1].replace(/-/g, '+').replace(/_/g, '/'))).exp
    return typeof exp !== 'number' || Date.now() / 1000 >= exp
  } catch {
    return true
  }
}

export const sesion = {
  get token() {
    const t = localStorage.getItem(CLAVE)
    return t && !caducado(t) ? t : null
  },
  fijar(t: string | null) {
    if (t) localStorage.setItem(CLAVE, t)
    else localStorage.removeItem(CLAVE)
  },
}

/** Se llama cuando la API rechaza la sesión, para volver al acceso. */
export const alPerderSesion = { fn: () => {} }

async function enviar<T>(metodo: string, ruta: string, cuerpo?: unknown): Promise<T> {
  const headers: Record<string, string> = { Accept: 'application/json' }
  if (cuerpo !== undefined) headers['Content-Type'] = 'application/json'
  const token = sesion.token
  if (token) headers.Authorization = `Bearer ${token}`
  let r: Response
  try {
    r = await fetch(API + ruta, {
      method: metodo,
      headers,
      body: cuerpo === undefined ? undefined : JSON.stringify(cuerpo),
      signal: AbortSignal.timeout(30000),
    })
  } catch {
    throw new ApiError(0, 'No se pudo conectar con el servidor.', 'CONEXION')
  }
  if (r.status === 401 && token) {
    sesion.fijar(null)
    alPerderSesion.fn()
  }
  if (r.ok) {
    const texto = await r.text()
    return (texto ? JSON.parse(texto) : null) as T
  }
  let mensaje = `Error ${r.status}`
  let codigo: string | undefined
  try {
    const j = await r.json()
    mensaje = String(j.title ?? j.detail ?? mensaje)
    codigo = (j.type ?? j.codigo)?.toString()
  } catch { /* sin cuerpo */ }
  throw new ApiError(r.status, mensaje, codigo)
}

export interface Club {
  id: string
  nombre: string
  descripcion: string | null
  ciudad: string | null
  direccion: string | null
  latitud: number | null
  longitud: number | null
  telefono: string | null
  zonaHoraria: string
}

export type Deporte = 'Tenis' | 'Pádel' | 'Pickleball'
export const deportes: Deporte[] = ['Pádel', 'Tenis', 'Pickleball']

export interface Pista {
  id: string
  nombre: string
  deporte: Deporte
  cubierta: boolean
  duracionMin: 60 | 90
  precioHora: number
  latitud: number | null
  longitud: number | null
  activa: boolean
}
export type DatosPista = Omit<Pista, 'id'>

/** Horas «HH:mm» en la zona del club; `hasta` admite «24:00». `diaSemana`: 1 = lunes. */
export interface Franja {
  diaSemana: number
  desde: string
  hasta: string
  precioHora: number
  disponible: boolean
}

/** Plantilla de precio del club. `dias`: 1 = lunes … 7 = domingo. */
export interface Tarifa {
  id?: string
  nombre: string
  dias: number[]
  desde: string
  hasta: string
  precioHora: number
  disponible: boolean
  /** Deporte al que aplica; `null` = todos. */
  deporte?: Deporte | null
}

export interface Excepcion {
  id: string
  fecha: string
  desde: string
  hasta: string
  disponible: boolean
  precioHora: number | null
  motivo: string | null
}

export interface Turno {
  inicio: string
  fin: string
  precio: number
  estado: 'LIBRE' | 'RESERVADA' | 'NO_DISPONIBLE' | 'PASADA'
}

export interface Reserva {
  id: string
  pistaId: string
  pista: string
  inicio: string
  fin: string
  precio: number
  origen: 'APP' | 'CLUB'
  cliente: string | null
}

const pista = (id: string) => `/api/mi-club/pistas/${id}`

export const api = {
  registrar: (email: string, password: string, nombreClub: string) =>
    enviar<null>('POST', '/api/auth/registro', { email, password, nombreClub }),
  entrar: async (email: string, password: string) => {
    const r = await enviar<{ accessToken: string }>('POST', '/api/auth/login', { email, password })
    sesion.fijar(r.accessToken)
  },
  miClub: () => enviar<Club>('GET', '/api/mi-club'),
  guardarClub: (club: Club) => enviar<Club>('PUT', '/api/mi-club', club),
  pistas: () => enviar<Pista[]>('GET', '/api/mi-club/pistas'),
  crearPista: (p: DatosPista) => enviar<{ id: string }>('POST', '/api/mi-club/pistas', p),
  guardarPista: (id: string, p: DatosPista) => enviar<null>('PUT', pista(id), p),
  borrarPista: (id: string) => enviar<null>('DELETE', pista(id)),
  franjas: (id: string) => enviar<Franja[]>('GET', `${pista(id)}/franjas`),
  guardarFranjas: (id: string, f: Franja[]) => enviar<null>('PUT', `${pista(id)}/franjas`, f),
  tarifas: () => enviar<Tarifa[]>('GET', '/api/mi-club/tarifas'),
  guardarTarifas: (tarifas: Tarifa[]) => enviar<Tarifa[]>('PUT', '/api/mi-club/tarifas', { tarifas }),
  /** Pone las tarifas en las pistas indicadas (todas si no se indica ninguna). Devuelve cuántas se actualizaron. */
  aplicarTarifas: (pistas?: string[]) => enviar<{ pistas: number }>('POST', '/api/mi-club/tarifas/aplicar', { pistas: pistas ?? null }),
  excepciones: (id: string) => enviar<Excepcion[]>('GET', `${pista(id)}/excepciones`),
  crearExcepcion: (id: string, e: Omit<Excepcion, 'id'>) => enviar<{ id: string }>('POST', `${pista(id)}/excepciones`, e),
  turnos: (id: string, fecha: string, dias: number) => enviar<Turno[]>('GET', `/api/store/pistas/${id}/disponibilidad?fecha=${fecha}&dias=${dias}`),
  reservas: (desde: string, hasta: string) => enviar<Reserva[]>('GET', `/api/mi-club/reservas?desde=${desde}&hasta=${hasta}`),
  reservar: (pistaId: string, inicio: string, nombreCliente: string) => enviar<{ id: string }>('POST', '/api/mi-club/reservas', { pistaId, inicio, nombreCliente }),
  cancelarReserva: (id: string) => enviar<null>('DELETE', `/api/mi-club/reservas/${id}`),
  borrarExcepcion: (id: string, excepcion: string) => enviar<null>('DELETE', `${pista(id)}/excepciones/${excepcion}`),
}
