// Exportaciones del lado del cliente: calendario .ics (iCalendar) y tablas CSV (abren bien en Excel).

export interface EventoIcs {
  uid: string
  inicio: Date
  /** Duración en minutos (por defecto 60). */
  duracionMin?: number
  titulo: string
  lugar?: string | null
  descripcion?: string | null
}

const dos = (n: number) => String(n).padStart(2, '0')
const utc = (d: Date) => `${d.getUTCFullYear()}${dos(d.getUTCMonth() + 1)}${dos(d.getUTCDate())}T${dos(d.getUTCHours())}${dos(d.getUTCMinutes())}${dos(d.getUTCSeconds())}Z`

/** Escapa un valor de texto según RFC 5545. */
const esc = (s: string) => s.replace(/\\/g, '\\\\').replace(/;/g, '\\;').replace(/,/g, '\\,').replace(/\r?\n/g, '\\n')

/** Pliega líneas a 75 octetos (RFC 5545 §3.1). */
function plegar(linea: string): string {
  const enc = new TextEncoder()
  if (enc.encode(linea).length <= 75) return linea
  const partes: string[] = []
  let actual = ''
  let bytes = 0
  for (const ch of linea) {
    const b = enc.encode(ch).length
    if (bytes + b > (partes.length ? 74 : 75)) { partes.push(actual); actual = ''; bytes = 0 }
    actual += ch; bytes += b
  }
  partes.push(actual)
  return partes.join('\r\n ')
}

export function generarIcs(eventos: EventoIcs[], nombre = 'Ligaria IA', ahora = new Date()): string {
  const l = ['BEGIN:VCALENDAR', 'VERSION:2.0', 'PRODID:-//Ligaria IA//Calendario//ES', 'CALSCALE:GREGORIAN', 'METHOD:PUBLISH', `X-WR-CALNAME:${esc(nombre)}`]
  for (const e of eventos) {
    const fin = new Date(e.inicio.getTime() + (e.duracionMin ?? 60) * 60000)
    l.push('BEGIN:VEVENT', `UID:${e.uid}@ligaria`, `DTSTAMP:${utc(ahora)}`, `DTSTART:${utc(e.inicio)}`, `DTEND:${utc(fin)}`, `SUMMARY:${esc(e.titulo)}`)
    if (e.lugar) l.push(`LOCATION:${esc(e.lugar)}`)
    if (e.descripcion) l.push(`DESCRIPTION:${esc(e.descripcion)}`)
    l.push('END:VEVENT')
  }
  l.push('END:VCALENDAR')
  return l.map(plegar).join('\r\n') + '\r\n'
}

type Celda = string | number | null | undefined

/** CSV con separador «;» (Excel en español) y BOM UTF-8. Neutraliza fórmulas (=, +, -, @). */
export function generarCsv(cabecera: string[], filas: Celda[][]): string {
  const celda = (v: Celda) => {
    let s = v == null ? '' : String(v)
    if (typeof v === 'string' && /^[=+\-@\t\r]/.test(s)) s = `'${s}`
    return /[";\r\n]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s
  }
  return '\ufeff' + [cabecera, ...filas].map((f) => f.map(celda).join(';')).join('\r\n') + '\r\n'
}

export function descargar(nombre: string, contenido: string, mime: string) {
  const url = URL.createObjectURL(new Blob([contenido], { type: `${mime};charset=utf-8` }))
  const a = document.createElement('a')
  a.href = url; a.download = nombre
  document.body.appendChild(a); a.click(); a.remove()
  setTimeout(() => URL.revokeObjectURL(url), 1000)
}

export const descargarIcs = (nombre: string, eventos: EventoIcs[], calendario?: string) => descargar(`${nombre}.ics`, generarIcs(eventos, calendario), 'text/calendar')
export const descargarCsv = (nombre: string, cabecera: string[], filas: Celda[][]) => descargar(`${nombre}.csv`, generarCsv(cabecera, filas), 'text/csv')
