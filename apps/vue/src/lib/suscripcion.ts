import type { SuscripcionAdmin, SuscripcionOrg } from '@/api/types'

/** Avisar a los responsables cuando queden estos días o menos. */
export const DIAS_AVISO = 14

export const ETQ_PLAN: Record<string, string> = { EXENTO: 'Exento', PRUEBA: 'Prueba', MENSUAL: 'Mensual', ANUAL: 'Anual', FUNDADOR: 'Club fundador' }
export const ETQ_ESTADO_SUSC: Record<string, string> = { EXENTA: 'Sin límite', PRUEBA: 'En prueba', ACTIVA: 'Activa', CADUCADA: 'Caducada' }

export interface Aviso { texto: string; urgente: boolean; caducada: boolean }

/**
 * El aviso más importante para el usuario: primero una suscripción caducada (solo lectura, lo ve todo el mundo);
 * si no, la que antes termina entre las que gestiona (prueba o suscripción de pago a punto de vencer).
 */
export function elegirAviso(lista: SuscripcionOrg[]): Aviso | null {
  const caducadas = lista.filter((s) => s.estado === 'CADUCADA')
  if (caducadas.length) {
    const s = caducadas.find((c) => c.gestiona) ?? caducadas[0]
    return {
      caducada: true, urgente: true,
      texto: s.gestiona
        ? `La suscripción de ${s.organizacion} ha caducado: solo puedes consultar. Escribe a hola@ligaria.es para renovarla.`
        : `${s.organizacion} no tiene la suscripción activa: de momento solo puedes consultar.`,
    }
  }
  const proximas = lista
    .filter((s) => s.gestiona && (s.estado === 'PRUEBA' || s.estado === 'ACTIVA') && s.diasRestantes != null && s.diasRestantes <= DIAS_AVISO)
    .sort((a, b) => a.diasRestantes! - b.diasRestantes!)
  const s = proximas[0]
  if (!s) return null
  const d = s.diasRestantes!
  const urgente = d <= 3
  if (s.plan === 'PRUEBA') {
    const cuando = d === 0 ? 'termina hoy' : d === 1 ? 'queda 1 día' : `quedan ${d} días`
    return { caducada: false, urgente, texto: `Prueba gratuita de ${s.organizacion}: ${cuando}. Escribe a hola@ligaria.es para contratar.` }
  }
  const cuando = d === 0 ? 'hoy' : d === 1 ? 'en 1 día' : `en ${d} días`
  return { caducada: false, urgente, texto: `La suscripción de ${s.organizacion} vence ${cuando}.` }
}

export const fechaCorta = (iso?: string | null) => (iso ? new Date(iso).toLocaleDateString('es-ES') : '')

/** Texto corto para la lista de organizaciones: «Prueba · hasta 21/01/2027». */
export function resumenSuscripcion(s: SuscripcionAdmin): string {
  const hasta = s.plan === 'PRUEBA' ? s.pruebaHasta : s.suscripcionHasta
  const resto = s.estado === 'CADUCADA' ? 'caducada' : s.plan === 'EXENTO' ? 'sin límite' : hasta ? `hasta ${fechaCorta(hasta)}` : ''
  return `${ETQ_PLAN[s.plan] ?? s.plan} · ${resto}`.trim()
}
