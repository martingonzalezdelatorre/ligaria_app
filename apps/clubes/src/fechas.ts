/** Las fechas «AAAA-MM-DD» y los minutos son siempre los de la zona horaria del club, no los del navegador. */
export function enZona(instante: string | Date, zona: string) {
  const p = Object.fromEntries(
    new Intl.DateTimeFormat('en-CA', { timeZone: zona, year: 'numeric', month: '2-digit', day: '2-digit', hour: '2-digit', minute: '2-digit', hourCycle: 'h23' })
      .formatToParts(new Date(instante))
      .map((x) => [x.type, x.value]),
  )
  return { fecha: `${p.year}-${p.month}-${p.day}`, minutos: Number(p.hour) * 60 + Number(p.minute) }
}

export function sumar(fecha: string, dias: number) {
  const d = new Date(`${fecha}T12:00:00Z`)
  d.setUTCDate(d.getUTCDate() + dias)
  return d.toISOString().slice(0, 10)
}

export const lunesDe = (fecha: string) => sumar(fecha, -((new Date(`${fecha}T12:00:00Z`).getUTCDay() + 6) % 7))

export const texto = (fecha: string, formato: Intl.DateTimeFormatOptions) =>
  new Date(`${fecha}T12:00:00Z`).toLocaleDateString('es-ES', { timeZone: 'UTC', ...formato })

export const reloj = (minutos: number) => `${String(Math.floor(minutos / 60)).padStart(2, '0')}:${String(minutos % 60).padStart(2, '0')}`
