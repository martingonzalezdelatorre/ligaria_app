import { intlLocale } from '@/i18n'
import type { Encuentro, FilaClasificacion, Marcador, Rol, OrgTipo } from '@/api/types'

export const PUNTUACION_DEFECTO = { victoria: 3, empate: 1, derrota: 0 }
export const MARCADOR_DEFECTO: Marcador = { juegos: 6, sets: 3, superTiebreak: false }
export const OPCIONES_JUEGOS = [4, 6, 9]
export const OPCIONES_SETS = [1, 3, 5]

export const DEPORTES = [
  { id: 'TENIS', nombre: 'Tenis' },
  { id: 'PADEL', nombre: 'Pádel' },
]
export const nombreDeporte = (id?: string | null) =>
  DEPORTES.find((d) => d.id === id || d.nombre === id)?.nombre ?? id ?? ''

export const CRITERIOS_DESEMPATE = [
  { id: 'ENFRENTAMIENTO', nombre: 'Enfrentamiento directo' },
  { id: 'DIF_PARTIDOS', nombre: 'Diferencia de partidos' },
  { id: 'DIF_SETS', nombre: 'Diferencia de sets' },
  { id: 'DIF_JUEGOS', nombre: 'Diferencia de juegos' },
]

export const CATEGORIAS_EQUIPO = [
  { codigo: 'BENJAMIN', nombre: 'Benjamín', min: null, max: 10 },
  { codigo: 'ALEVIN', nombre: 'Alevín', min: 11, max: 12 },
  { codigo: 'INFANTIL', nombre: 'Infantil', min: 13, max: 14 },
  { codigo: 'CADETE', nombre: 'Cadete', min: 15, max: 16 },
  { codigo: 'JUNIOR', nombre: 'Júnior', min: 17, max: 18 },
  { codigo: 'ABSOLUTO', nombre: 'Absoluto', min: null, max: null },
  { codigo: 'VETERANOS', nombre: 'Veteranos', min: 35, max: null },
] as const

export const nombreCategoriaEquipo = (codigo?: string | null) =>
  CATEGORIAS_EQUIPO.find((c) => c.codigo === codigo)?.nombre ?? ''

export function rotuloAnios(codigo: string, hoy = new Date()) {
  const c = CATEGORIAS_EQUIPO.find((x) => x.codigo === codigo)
  if (!c) return ''
  const y = hoy.getFullYear()
  const desde = c.max == null ? null : y - c.max
  const hasta = c.min == null ? null : y - c.min
  if (desde == null && hasta == null) return 'Todas las edades'
  if (desde == null) return `Nacidos en ${hasta} o antes`
  if (hasta == null) return `Nacidos en ${desde} o después`
  return `Nacidos en ${desde}–${hasta}`
}

export const edadDeportiva = (nacimiento: string | Date, hoy = new Date()) =>
  hoy.getFullYear() - new Date(nacimiento).getFullYear()

export function categoriaAdmiteJugador(codigo: string | null | undefined, nacimiento?: string | null) {
  const c = CATEGORIAS_EQUIPO.find((x) => x.codigo === codigo)
  if (!c || (c.min == null && c.max == null)) return true
  if (!nacimiento) return false
  const e = edadDeportiva(nacimiento)
  return (c.min == null || e >= c.min) && (c.max == null || e <= c.max)
}

const TRAMOS: [number, string][] = [
  [8, 'Prebenjamín'], [10, 'Benjamín'], [12, 'Alevín'], [14, 'Infantil'], [16, 'Cadete'], [18, 'Júnior'],
]
export function categoriaPorEdad(nacimiento: string | Date) {
  const e = edadDeportiva(nacimiento)
  return TRAMOS.find(([m]) => e <= m)?.[1] ?? 'Absoluta'
}

export function setValido(m: Marcador, local: number, visitante: number, numero: number) {
  const g = Math.max(local, visitante)
  const p = Math.min(local, visitante)
  if (g === p) return false
  if (m.superTiebreak && numero === m.sets) return (g === 10 && p <= 8) || (g > 10 && g - p === 2)
  const n = m.juegos
  return (g === n && p <= n - 2) || (g === n + 1 && (p === n - 1 || p === n)) || (n === 9 && g === 9 && p === 8)
}

export function partidoDecidido(m: Marcador, sets: number[][]) {
  const necesarios = Math.floor((m.sets + 1) / 2)
  let a = 0, b = 0
  for (const s of sets) {
    if (a === necesarios || b === necesarios) return false
    s[0] > s[1] ? a++ : b++
  }
  return a === necesarios || b === necesarios
}

export function nombreRonda(llaves: number | null | undefined, numero: number) {
  switch (llaves) {
    case 1: return 'Final'
    case 2: return 'Semifinales'
    case 4: return 'Cuartos de final'
    case 8: return 'Octavos de final'
    case null: case undefined: return `Ronda ${numero}`
    default: return `Ronda de ${llaves * 2}`
  }
}
export const nombreGrupo = (g: number) => `Grupo ${String.fromCharCode(64 + g)}`

export const ETQ_FORMATO: Record<string, string> = { LIGA: 'Liga (todos contra todos)', ELIMINATORIA: 'Eliminatoria', MIXTO: 'Mixto (liga + eliminatoria)' }
export const ETQ_ESTADO_LIGA: Record<string, string> = {
  borrador: 'Borrador', publicada: 'Inscripción abierta', en_curso: 'En curso', finalizada: 'Finalizada', cancelada: 'Cancelada',
}
export const ETQ_ESTADO_ENCUENTRO: Record<string, string> = {
  programado: 'Programado', en_juego: 'En juego', finalizado: 'Finalizado', aplazado: 'Aplazado',
  suspendido: 'Suspendido', no_presentado: 'No presentado',
}
export const ETQ_TIPO_COMPETICION: Record<string, string> = {
  MUNICIPAL: 'Municipal', ENTRE_ESCUELAS: 'Entre escuelas', ESCUELA: 'Interna de la escuela', AMIGOS: 'Entre amigos',
}
export const ETQ_TIPO_ORG: Record<string, string> = { ESCUELA: 'Escuela', AYUNTAMIENTO: 'Ayuntamiento', GRUPO_AMIGOS: 'Grupo de amigos' }
export const ETQ_ROL: Record<Rol, string> = {
  ADMINISTRADOR: 'Administrador', ORGANIZADOR_LIGAS: 'Organizador', ADMIN_ESCUELAS: 'Admin. de escuela',
  ENTRENADOR: 'Entrenador', TUTOR: 'Madre/padre/tutor', JUGADOR: 'Jugador',
}
export const ETQ_PROCESO: Record<string, string> = {
  ALTA_JUGADOR: 'Alta del jugador', INVITACION_TUTOR: 'Invitación de tutores', INSCRIPCION_LIGA: 'Inscripción en liga', USO_IMAGEN: 'Uso de imagen',
}
export const ETQ_NOTIF: Record<string, string> = {
  resultado_registrado: 'Resultados', competicion_en_curso: 'Calendario de ligas', inscripcion_estado: 'Inscripciones',
  partido_programacion: 'Programación de partidos', entreno: 'Entrenos', convocatoria: 'Convocatorias',
}
export const PARENTESCOS = ['Madre', 'Padre', 'Tutor legal', 'Otro familiar']

export function tiposCompeticionDe(orgTipo?: OrgTipo | string | null) {
  if (orgTipo === 'AYUNTAMIENTO') return [{ codigo: 'MUNICIPAL', etiqueta: 'Municipal' }]
  if (orgTipo === 'GRUPO_AMIGOS') return [{ codigo: 'AMIGOS', etiqueta: 'Entre amigos' }]
  return [
    { codigo: 'ENTRE_ESCUELAS', etiqueta: 'Entre escuelas' },
    { codigo: 'ESCUELA', etiqueta: 'Interna de la escuela' },
  ]
}

export const confirmado = (e: Encuentro) => e.estado === 'finalizado' || e.estado === 'no_presentado'
export const esEliminatoria = (e: Encuentro) => e.fase === 'eliminatoria'
export const tieneMarcador = (e: Encuentro) => e.partidosLocal != null && e.partidosVisitante != null
export const fechaEncuentro = (e: Encuentro) => (e.fecha ?? e.jornadaFecha) ? new Date((e.fecha ?? e.jornadaFecha)!) : null
export const etiquetaJornada = (e: Encuentro) => (esEliminatoria(e) ? nombreRonda(e.llaves, e.jornada) : `Jornada ${e.jornada}`)

export function compararPorFecha(a: Encuentro, b: Encuentro) {
  const fa = fechaEncuentro(a), fb = fechaEncuentro(b)
  if (fa && fb) { const c = fa.getTime() - fb.getTime(); if (c) return c }
  else if (fa || fb) return fa ? -1 : 1
  return a.jornada !== b.jornada ? a.jornada - b.jornada : a.local.localeCompare(b.local)
}

export function siguienteEncuentro(encs: Encuentro[], ahora = new Date()) {
  const hoy = new Date(ahora.getFullYear(), ahora.getMonth(), ahora.getDate())
  return encs
    .filter((e) => {
      if (confirmado(e) || e.estado === 'suspendido') return false
      const f = e.fecha ?? e.jornadaFecha
      return f ? new Date(f) >= hoy : e.estado !== 'aplazado'
    })
    .sort(compararPorFecha)[0]
}

export interface GrupoEncuentros {
  clave: string; titulo: string; categoria: string; fase: string; grupo?: number | null; jornada: number; encuentros: Encuentro[]
}
export function agruparEncuentros(encs: Encuentro[]): GrupoEncuentros[] {
  const varias = new Set(encs.map((e) => e.categoria ?? '')).size > 1
  const mapa = new Map<string, Encuentro[]>()
  for (const e of encs) {
    const k = `${e.categoria ?? ''}|${e.fase ?? 'liga'}|${e.grupo ?? 0}|${e.jornada}`
    mapa.set(k, [...(mapa.get(k) ?? []), e])
  }
  const lista = [...mapa.entries()].map(([clave, g]) => {
    const f = g[0]
    const elim = f.fase === 'eliminatoria'
    const partes = [
      ...(varias ? [f.categoria || 'General'] : []),
      ...(elim ? [nombreRonda(f.llaves, f.jornada)] : [...(f.grupo ? [nombreGrupo(f.grupo)] : []), `Jornada ${f.jornada}`]),
    ]
    return { clave, titulo: partes.join(' · '), categoria: f.categoria ?? '', fase: f.fase ?? 'liga', grupo: f.grupo, jornada: f.jornada, encuentros: g }
  })
  const fase = (f: string) => (f === 'liga' ? 0 : 1)
  return lista.sort((a, b) =>
    a.categoria.localeCompare(b.categoria) || fase(a.fase) - fase(b.fase) || (a.grupo ?? 0) - (b.grupo ?? 0) || a.jornada - b.jornada)
}

export function resumenLiga(encs: Encuentro[], clasif: FilaClasificacion[]) {
  const nombre = (c?: string | null) => c || ''
  const cats = [...new Set([...encs.map((e) => nombre(e.categoria)), ...clasif.map((f) => nombre(f.categoria))])].sort()
  const categorias = cats.map((cat) => {
    const suyos = encs.filter((e) => nombre(e.categoria) === cat)
    let campeon: string | null = null, sub: string | null = null
    const elim = suyos.filter(esEliminatoria)
    if (elim.length) {
      const ult = Math.max(...elim.map((e) => e.jornada))
      const fin = elim.find((e) => e.jornada === ult && e.llaves === 1 && confirmado(e))
      if (fin && tieneMarcador(fin)) {
        const gana = fin.partidosLocal! > fin.partidosVisitante!
        campeon = gana ? fin.local : fin.visitante
        sub = gana ? fin.visitante : fin.local
      }
    } else if (suyos.length && suyos.every(confirmado)) {
      const filas = clasif.filter((f) => nombre(f.categoria) === cat && f.grupo == null).sort((a, b) => a.posicion - b.posicion)
      campeon = filas[0]?.equipo ?? null
      sub = filas[1]?.equipo ?? null
    }
    return { categoria: cat, campeon, subcampeon: sub }
  })
  const jugados = encs.filter(confirmado).length
  return { jugados, total: encs.length, pendientes: encs.length - jugados, categorias }
}

export function situacionEliminatoria(encs: Encuentro[], mios: Set<string>, pasoDirecto = false) {
  const mias = encs.filter((e) => esEliminatoria(e) && (mios.has(e.localEquipoId) || mios.has(e.visitanteEquipoId))).sort((a, b) => a.jornada - b.jornada)
  if (!mias.length) return { ronda: '—', estado: pasoDirecto ? 'pase_directo' : 'sin_cuadro' }
  const e = mias[mias.length - 1]
  const ronda = etiquetaJornada(e)
  if (!confirmado(e)) return { ronda, estado: 'en_juego' }
  const l = e.partidosLocal ?? 0, v = e.partidosVisitante ?? 0
  const gane = mios.has(e.localEquipoId) ? l > v : v > l
  if (!gane) return { ronda, estado: 'eliminado' }
  return { ronda, estado: e.llaves === 1 ? 'campeon' : 'clasificado' }
}
export const ETQ_SITUACION: Record<string, string> = {
  en_juego: 'En juego', clasificado: 'Clasificado', campeon: 'Campeón', eliminado: 'Eliminado', pase_directo: 'Pase directo',
}

// ─── Fechas ───
export function fmtFecha(f?: string | Date | null, conHora = false) {
  if (!f) return '—'
  const d = new Date(f)
  const base = d.toLocaleDateString(intlLocale(), { day: 'numeric', month: 'short', year: 'numeric' }).replace(/\./g, '')
  return conHora ? `${base} · ${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}` : base
}
export const fmtDia = (f: string | Date) =>
  new Date(f).toLocaleDateString(intlLocale(), { weekday: 'long', day: 'numeric', month: 'long' })
export const aInputFecha = (f?: string | Date | null) => (f ? new Date(f).toISOString().slice(0, 10) : '')
export function aInputFechaHora(f?: string | Date | null) {
  const d = f ? new Date(f) : new Date()
  const p = (n: number) => String(n).padStart(2, '0')
  return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}T${p(d.getHours())}:${p(d.getMinutes())}`
}
export const iniciales = (s?: string | null) =>
  (s ?? '?').split(/[\s@.]+/).filter(Boolean).slice(0, 2).map((x) => x[0]!.toUpperCase()).join('') || '?'
