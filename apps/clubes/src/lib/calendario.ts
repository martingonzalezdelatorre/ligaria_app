import { api, type Pista, type Reserva, type Turno } from '../api'
import { enZona, sumar } from '../fechas'
import type { Bloque } from '../tipos'

export interface ReservaConFecha { r: Reserva; ini: { fecha: string; minutos: number }; fin: { fecha: string; minutos: number } }

/** Reservas entre dos fechas locales. Un día de margen a cada lado cubre la diferencia con UTC; luego se filtra por fecha local. */
export async function reservasEntre(desde: string, dias: number, zona: string): Promise<ReservaConFecha[]> {
  const lista = await api.reservas(`${sumar(desde, -1)}T00:00:00Z`, `${sumar(desde, dias + 1)}T00:00:00Z`)
  return lista.map((r) => ({ r, ini: enZona(r.inicio, zona), fin: enZona(r.fin, zona) }))
}

/** Turnos libres/cerrados/pasados más las reservas de ese día, como bloques ordenados por hora. */
export function bloquesDe(p: Pista, turnos: Turno[], reservas: ReservaConFecha[], dia: string, zona: string): Bloque[] {
  return [
    ...turnos
      .filter((x) => x.estado !== 'RESERVADA' && enZona(x.inicio, zona).fecha === dia)
      .map((x) => {
        const desde = enZona(x.inicio, zona).minutos
        return { pista: p, fecha: dia, desde, hasta: desde + (Date.parse(x.fin) - Date.parse(x.inicio)) / 60000, turno: x } as Bloque
      }),
    ...reservas
      .filter((x) => x.r.pistaId === p.id && x.ini.fecha === dia)
      .map((x) => ({ pista: p, fecha: dia, desde: x.ini.minutos, hasta: x.fin.minutos || 1440, reserva: x.r }) as Bloque),
  ].sort((a, b) => a.desde - b.desde)
}

export interface DiaCargado {
  filas: { pista: Pista; bloques: Bloque[]; turnos: Turno[] }[]
  reservas: ReservaConFecha[]
}

/** Un día completo de todas las pistas publicadas (y de las no publicadas que tengan reservas ese día). */
export async function cargarDia(pistas: Pista[], fecha: string, zona: string): Promise<DiaCargado> {
  const reservas = (await reservasEntre(fecha, 1, zona)).filter((x) => x.ini.fecha === fecha)
  const visibles = pistas.filter((p) => p.activa || reservas.some((x) => x.r.pistaId === p.id))
  const turnos = await Promise.all(visibles.map((p) => (p.activa ? api.turnos(p.id, fecha, 1) : Promise.resolve([] as Turno[]))))
  return { reservas, filas: visibles.map((pista, i) => ({ pista, turnos: turnos[i], bloques: bloquesDe(pista, turnos[i], reservas, fecha, zona) })) }
}

/** Ocupación: turnos reservados entre todos los que se podían reservar (los cerrados no cuentan). */
export function ocupacion(filas: DiaCargado['filas']) {
  let reservados = 0, total = 0
  for (const f of filas) for (const t of f.turnos) if (t.estado !== 'NO_DISPONIBLE') { total++; if (t.estado === 'RESERVADA') reservados++ }
  return { reservados, total, porcentaje: total ? Math.round((reservados / total) * 100) : 0 }
}
