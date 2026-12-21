import { ref, watch } from 'vue'
import { api, type Club, type Deporte, type Pista } from '../api'
import { enZona } from '../fechas'

/** Datos del club que comparten la barra lateral y las pantallas, para no pedirlos en cada una. */
export const club = ref<Club | null>(null)
export const pistas = ref<Pista[] | null>(null)

export async function cargarClub(forzar = false) {
  if (club.value && !forzar) return club.value
  club.value = await api.miClub()
  return club.value
}
export async function cargarPistas() {
  pistas.value = await api.pistas()
  return pistas.value
}

export const zonaClub = () => club.value?.zonaHoraria ?? 'Europe/Madrid'
export const hoyClub = () => enZona(new Date(), zonaClub()).fecha

/** Avisos breves («Reserva creada»). */
export interface Aviso { id: number; texto: string; tipo: 'ok' | 'error' }
export const avisos = ref<Aviso[]>([])
let n = 0
export function avisar(texto: string, tipo: 'ok' | 'error' = 'ok') {
  const id = ++n
  avisos.value = [...avisos.value, { id, texto, tipo }]
  setTimeout(() => (avisos.value = avisos.value.filter((a) => a.id !== id)), tipo === 'error' ? 6000 : 3500)
}

/** Acciones globales: el botón «Nueva reserva», la tecla N y el buscador la piden desde cualquier pantalla. */
export const nuevaReserva = ref<{ pistaId?: string; fecha?: string } | null>(null)
export const paletaAbierta = ref(false)
/** Sube cuando algo cambia desde un diálogo global (p. ej. una reserva nueva): las pantallas abiertas se recargan. */
export const cambios = ref(0)

/** Nombres de clientes ya conocidos, para autocompletar al apuntar una reserva. */
export const clientes = ref<string[]>([])
let clientesCargados = false
export async function cargarClientes() {
  if (clientesCargados) return
  clientesCargados = true
  try {
    const hoy = new Date()
    const desde = new Date(hoy.getTime() - 120 * 86400_000).toISOString()
    const hasta = new Date(hoy.getTime() + 60 * 86400_000).toISOString()
    const lista = await api.reservas(desde, hasta)
    const cuenta = new Map<string, number>()
    for (const r of lista) if (r.cliente) cuenta.set(r.cliente, (cuenta.get(r.cliente) ?? 0) + 1)
    clientes.value = [...cuenta.entries()].sort((a, b) => b[1] - a[1]).map(([nombre]) => nombre)
  } catch {
    clientesCargados = false
  }
}
export function recordarCliente(nombre: string) {
  clientes.value = [nombre, ...clientes.value.filter((c) => c !== nombre)]
}

/** Disciplina elegida en los selectores de Pistas y Reservas (null = todas); se recuerda al cambiar de pantalla. */
export const filtroDeporte = ref<Deporte | null>((localStorage.getItem('filtroDeporte') as Deporte | null) || null)
watch(filtroDeporte, (d) => (d ? localStorage.setItem('filtroDeporte', d) : localStorage.removeItem('filtroDeporte')))
