import { api, ApiError, type Deporte, type Pista, type Tarifa } from '../api'
import { aplicaA } from './tarifas'

/** Tarifas con las que se puede reservar en ese deporte. */
export const reservables = (tarifas: Tarifa[], deporte: Deporte) => tarifas.filter((t) => t.disponible && aplicaA(t, deporte))

/** Precio más bajo de esas tarifas; `null` si no hay ninguna. */
export function precioDesde(tarifas: Tarifa[], deporte: Deporte) {
  const precios = reservables(tarifas, deporte).map((t) => t.precioHora)
  return precios.length ? Math.min(...precios) : null
}

/** Publica una pista. Si aún no tiene horarios le pone los de las tarifas; los que ya tenga no se tocan. */
export async function publicarPista({ id, ...datos }: Pista) {
  const guardar = () => api.guardarPista(id, { ...datos, activa: true })
  try {
    await guardar()
  } catch (e) {
    if (!(e instanceof ApiError) || e.codigo !== 'SIN_FRANJAS') throw e
    await api.aplicarTarifas([id])
    await guardar()
  }
}

const prefijos: Record<Deporte, string> = { Pádel: 'Pista', Tenis: 'Pista de tenis', Pickleball: 'Pista de pickleball' }
export const normal = (nombre: string) => nombre.trim().toLocaleLowerCase('es')

/** Los primeros `cantidad` nombres libres: «Pista 1», «Pista 2»… saltando los que ya existen. */
export function nombresLibres(deporte: Deporte, cantidad: number, usados: Set<string>) {
  const out: string[] = []
  for (let n = 1; out.length < cantidad; n++) {
    const nombre = `${prefijos[deporte]} ${n}`
    if (!usados.has(normal(nombre))) out.push(nombre)
  }
  return out
}
