import type { Franja } from './api'

/** La semana como 7 días de 48 medias horas: así no puede haber franjas solapadas. */
export type Celda = { precio: number; disponible: boolean } | null
export type Semana = Celda[][]

export const dias = ['Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo']
export const hora = (media: number) => `${String(Math.floor(media / 2)).padStart(2, '0')}:${media % 2 ? '30' : '00'}`
export const medias = Array.from({ length: 49 }, (_, i) => hora(i))
const indice = (h: string) => Number(h.slice(0, 2)) * 2 + (h.slice(3) === '30' ? 1 : 0)

export const semanaVacia = (): Semana => Array.from({ length: 7 }, () => Array<Celda>(48).fill(null))

export function deFranjas(franjas: Franja[]): Semana {
  const s = semanaVacia()
  for (const f of franjas) pintar(s, [f.diaSemana - 1], f.desde, f.hasta, { precio: f.precioHora, disponible: f.disponible })
  return s
}

/** Pone la misma celda (o la borra, con `null`) en el tramo [desde, hasta) de los días indicados. */
export function pintar(s: Semana, enDias: number[], desde: string, hasta: string, celda: Celda) {
  for (const d of enDias) for (let i = indice(desde); i < indice(hasta); i++) s[d][i] = celda && { ...celda }
}

/** Junta las medias horas seguidas con el mismo precio y estado. */
export function aFranjas(s: Semana): Franja[] {
  const franjas: Franja[] = []
  s.forEach((celdas, d) => {
    let ini = 0
    for (let i = 1; i <= 48; i++) {
      const a = celdas[ini]
      const b = i < 48 ? celdas[i] : null
      if (a && b && a.precio === b.precio && a.disponible === b.disponible) continue
      if (a) franjas.push({ diaSemana: d + 1, desde: hora(ini), hasta: hora(i), precioHora: a.precio, disponible: a.disponible })
      ini = i
    }
  })
  return franjas
}

/** Minutos de una franja que no llegan a formar un turno. */
export const sobrante = (f: Franja, duracion: number) => ((indice(f.hasta) - indice(f.desde)) * 30) % duracion
