import type { Deporte, Tarifa } from '../api'

export const letras = ['L', 'M', 'X', 'J', 'V', 'S', 'D']
export const nombresDia = ['Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo']
export type TarifaNueva = Omit<Tarifa, 'id'>

/** Plantillas habituales: con un clic la tarifa nace con sus días y horas puestos. */
export const plantillas: { texto: string; ayuda: string; t: TarifaNueva }[] = [
  { texto: 'Mañana entre semana', ayuda: 'Lunes a viernes, 09:00–17:00', t: { nombre: 'Mañana', dias: [1, 2, 3, 4, 5], desde: '09:00', hasta: '17:00', precioHora: 16, disponible: true, deporte: null } },
  { texto: 'Tarde entre semana', ayuda: 'Lunes a viernes, 17:00–23:00', t: { nombre: 'Tarde', dias: [1, 2, 3, 4, 5], desde: '17:00', hasta: '23:00', precioHora: 24, disponible: true, deporte: null } },
  { texto: 'Fin de semana', ayuda: 'Sábado y domingo, 09:00–23:00', t: { nombre: 'Fin de semana', dias: [6, 7], desde: '09:00', hasta: '23:00', precioHora: 28, disponible: true, deporte: null } },
]

export const aMin = (h: string) => Number(h.slice(0, 2)) * 60 + Number(h.slice(3, 5))
export const deMin = (m: number) => `${String(Math.floor(m / 60)).padStart(2, '0')}:${String(m % 60).padStart(2, '0')}`

export function resumenDias(dias: number[]) {
  const d = [...dias].sort()
  if (d.length === 7) return 'Todos los días'
  if (d.join() === '1,2,3,4,5') return 'Lunes a viernes'
  if (d.join() === '6,7') return 'Sábado y domingo'
  return d.map((x) => nombresDia[x - 1].slice(0, 3)).join(', ') || 'Sin días'
}

/** Una tarifa nueva que no se pisa con las que ya hay: busca el hueco libre más grande entre las 09:00 y las 23:00. */
export function tarifaNueva(todas: Tarifa[], deporte: Deporte | null = null): TarifaNueva {
  // Solo cuentan las de su mismo deporte: las de «todos» ceden ante una específica.
  const existentes = todas.filter((o) => (o.deporte ?? null) === deporte)
  const precio = existentes.length ? existentes[existentes.length - 1].precioHora : 20
  const grupos = [[1, 2, 3, 4, 5], [6, 7], [1, 2, 3, 4, 5, 6, 7], ...[1, 2, 3, 4, 5, 6, 7].map((d) => [d])]
  let mejor: { dias: number[]; desde: number; hasta: number } | null = null
  for (const dias of grupos) {
    const ocupados = existentes.filter((t) => t.dias.some((d) => dias.includes(d))).map((t) => [aMin(t.desde), aMin(t.hasta)]).sort((a, b) => a[0] - b[0])
    let cursor = 540
    const huecos: [number, number][] = []
    for (const [d, h] of ocupados) {
      if (d > cursor) huecos.push([cursor, Math.min(d, 1380)])
      cursor = Math.max(cursor, h)
    }
    if (cursor < 1380) huecos.push([cursor, 1380])
    for (const [d, h] of huecos) if (h - d >= 60 && (!mejor || h - d > mejor.hasta - mejor.desde)) mejor = { dias, desde: d, hasta: h }
    if (mejor && mejor.hasta - mejor.desde >= 180) break
  }
  return mejor
    ? { nombre: '', dias: [...mejor.dias], desde: deMin(mejor.desde), hasta: deMin(mejor.hasta), precioHora: precio, disponible: true, deporte }
    : { nombre: '', dias: [1, 2, 3, 4, 5], desde: '09:00', hasta: '23:00', precioHora: precio, disponible: true, deporte }
}

/** ¿La tarifa vale para ese deporte? Las de «todos» valen para cualquiera. */
export const aplicaA = (t: Pick<Tarifa, 'deporte'>, deporte: Deporte) => !t.deporte || t.deporte === deporte

/** Tarifas que comparten día y hora con `t` y compiten por el mismo deporte. Una de un deporte puede convivir con una de «todos»: manda la del deporte. */
export function quePisan(t: TarifaNueva, resto: Tarifa[]) {
  return resto.filter((o) => (t.deporte ?? null) === (o.deporte ?? null) && o.dias.some((d) => t.dias.includes(d)) && t.desde < o.hasta && o.desde < t.hasta)
}
