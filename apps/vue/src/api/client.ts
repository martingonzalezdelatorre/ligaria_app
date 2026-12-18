import { config } from '@/config'

export class ApiError extends Error {
  constructor(public status: number, message: string, public codigo?: string) {
    super(message)
  }
}

const CLAVE = 'ligaria_token'

function decodificar(jwt: string): Record<string, any> | null {
  try {
    const p = jwt.split('.')[1].replace(/-/g, '+').replace(/_/g, '/')
    const json = decodeURIComponent(
      atob(p).split('').map((c) => '%' + c.charCodeAt(0).toString(16).padStart(2, '0')).join(''),
    )
    return JSON.parse(json)
  } catch {
    return null
  }
}
function caducado(jwt: string) {
  const exp = decodificar(jwt)?.exp
  return typeof exp !== 'number' || Date.now() / 1000 >= exp
}

type Oyente = () => void
let token: string | null = null
const oyentes = new Set<Oyente>()
{
  const t = localStorage.getItem(CLAVE)
  token = t && !caducado(t) ? t : null
}

export const sesion = {
  get token() { return token },
  get hay() { return !!token && !caducado(token) },
  get usuarioId(): string | null { return token ? decodificar(token)?.sub ?? null : null },
  get email(): string | null { return token ? decodificar(token)?.email ?? null : null },
  fijar(t: string | null) {
    token = t
    if (t) localStorage.setItem(CLAVE, t)
    else localStorage.removeItem(CLAVE)
    oyentes.forEach((o) => o())
  },
  alCambiar(fn: Oyente) { oyentes.add(fn); return () => oyentes.delete(fn) },
}

type Query = Record<string, string | number | boolean | null | undefined>

async function enviar<T = any>(metodo: string, ruta: string, cuerpo?: unknown, query?: Query): Promise<T> {
  const url = new URL(config.apiUrl + ruta)
  if (query) for (const [k, v] of Object.entries(query)) if (v != null) url.searchParams.set(k, String(v))
  const headers: Record<string, string> = { Accept: 'application/json' }
  if (cuerpo !== undefined) headers['Content-Type'] = 'application/json'
  if (token) headers.Authorization = `Bearer ${token}`
  let r: Response
  try {
    r = await fetch(url, {
      method: metodo,
      headers,
      body: cuerpo === undefined ? undefined : JSON.stringify(cuerpo),
      signal: AbortSignal.timeout(30000),
    })
  } catch {
    throw new ApiError(0, 'No se pudo conectar con el servidor.', 'CONEXION')
  }
  if (r.status === 401 && token) sesion.fijar(null)
  if (r.ok) {
    const texto = await r.text()
    if (!texto) return null as T
    try { return JSON.parse(texto) } catch { return texto as T }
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

export const http = {
  get: <T = any>(ruta: string, query?: Query) => enviar<T>('GET', ruta, undefined, query),
  post: <T = any>(ruta: string, cuerpo?: unknown) => enviar<T>('POST', ruta, cuerpo ?? {}),
  put: <T = any>(ruta: string, cuerpo?: unknown) => enviar<T>('PUT', ruta, cuerpo ?? {}),
  del: <T = any>(ruta: string) => enviar<T>('DELETE', ruta),
}
