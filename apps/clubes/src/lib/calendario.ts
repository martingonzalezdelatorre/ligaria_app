import { api, type Excepcion, type Pista, type Reserva, type Turno } from '../api'
import { enZona, reloj, sumar } from '../fechas'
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

/** Pone en los tramos cerrados el motivo que apuntó el club. Solo consulta las pistas que tienen alguno; si falla, se quedan en «Cerrado». */
export async function ponerMotivos(bloques: Bloque[]) {
  const cerrados = bloques.filter((b) => b.turno?.estado === 'NO_DISPONIBLE')
  await Promise.all(
    [...new Set(cerrados.map((b) => b.pista.id))].map(async (id) => {
      const lista = await api.excepciones(id).catch(() => [] as Excepcion[])
      for (const b of cerrados.filter((x) => x.pista.id === id))
        b.motivo = lista.find((x) => !x.disponible && x.motivo && x.fecha === b.fecha && x.desde < reloj(b.hasta) && x.hasta > reloj(b.desde))?.motivo ?? undefined
    }),
  )
}

/** Reservas, ingresos, huecos y ocupación (en minutos: las pistas pueden tener turnos de distinta duración). */
export function resumir(bloques: Bloque[]) {
  let reservas = 0, app = 0, ingresos = 0, libres = 0, ocupados = 0, abiertos = 0
  for (const b of bloques) {
    const min = b.hasta - b.desde
    if (b.reserva) { reservas++; ingresos += b.reserva.precio; ocupados += min; abiertos += min; if (b.reserva.origen === 'APP') app++ }
    else if (b.turno && b.turno.estado !== 'NO_DISPONIBLE') { abiertos += min; if (b.turno.estado === 'LIBRE') libres++ }
  }
  return { reservas, app, ingresos, libres, ocupacion: abiertos ? Math.round((ocupados / abiertos) * 100) : 0 }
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
