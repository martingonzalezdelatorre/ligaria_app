import type { Pista, Reserva, Turno } from './api'

/** Un tramo del calendario: o un turno que se puede reservar, bloquear… o una reserva ya hecha. Horas en minutos del día del club. */
export interface Bloque {
  pista: Pista
  fecha: string
  desde: number
  hasta: number
  turno?: Turno
  reserva?: Reserva
  /** Por qué está cerrado, si el club lo apuntó. */
  motivo?: string
}

export type Estado = 'libre' | 'app' | 'club' | 'cerrado' | 'pasado'
export const estadoDe = (b: Bloque): Estado =>
  b.reserva ? (b.reserva.origen === 'APP' ? 'app' : 'club') : b.turno!.estado === 'LIBRE' ? 'libre' : b.turno!.estado === 'PASADA' ? 'pasado' : 'cerrado'

export const tonoDeporte = (d: string) => (d === 'Tenis' ? 'arcilla' : d === 'Pickleball' ? 'laguna' : 'pitch')
