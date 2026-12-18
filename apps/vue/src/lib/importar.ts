import type { JugadorLite } from '@/api/types'

export type Motivo = 'sinNombre' | 'fechaInvalida' | 'correoInvalido' | 'repetida' | 'existe'
export const MOTIVOS: Record<Motivo, string> = {
  sinNombre: 'Falta el nombre',
  fechaInvalida: 'Fecha de nacimiento no válida',
  correoInvalido: 'Correo del tutor no válido',
  repetida: 'Repetida en el archivo',
  existe: 'Ya existe en la escuela',
}
export interface FilaImport {
  linea: number; nombre: string; apellidos: string; fecha: string | null
  tutor: string; correo: string; parentesco: string; telefono: string; motivo?: Motivo
}
export const MODELO_IMPORTACION =
  'Nombre;Apellidos;Fecha de nacimiento;Tutor;Correo del tutor\nAna;López Ruiz;05/03/2015;María Ruiz;maria@ejemplo.com'

const norm = (s: string) => s.toLowerCase().normalize('NFD').replace(/[̀-ͯ]/g, '').replace(/[^a-z0-9]/g, '')
type Col = 'nombre' | 'apellidos' | 'fecha' | 'tutor' | 'correo' | 'parentesco' | 'telefono'
const SIN: Record<string, Col> = {
  nombre: 'nombre', name: 'nombre', nombrejugador: 'nombre', jugador: 'nombre', alumno: 'nombre',
  apellidos: 'apellidos', apellido: 'apellidos', surname: 'apellidos', lastname: 'apellidos',
  fechadenacimiento: 'fecha', fechanacimiento: 'fecha', nacimiento: 'fecha', fnacimiento: 'fecha', fecha: 'fecha', birthdate: 'fecha',
  tutor: 'tutor', nombretutor: 'tutor', nombredeltutor: 'tutor', padremadre: 'tutor', padreomadre: 'tutor', responsable: 'tutor', familiar: 'tutor',
  correo: 'correo', correotutor: 'correo', correodeltutor: 'correo', correoelectronico: 'correo', email: 'correo', emailtutor: 'correo', emaildeltutor: 'correo', mail: 'correo',
  parentesco: 'parentesco', telefono: 'telefono', telefonotutor: 'telefono', tel: 'telefono', movil: 'telefono',
}
const ORDEN: Col[] = ['nombre', 'apellidos', 'fecha', 'tutor', 'correo', 'parentesco', 'telefono']

/** Texto de Excel (tabuladores) o CSV (`;` o `,`) → filas de celdas; respeta comillas dobles. */
export function tablaDeTexto(texto: string): string[][] {
  let t = texto.replace(/\r\n?/g, '\n')
  if (t.startsWith('﻿')) t = t.slice(1)
  const primera = t.split('\n').find((l) => l.trim()) ?? ''
  const tabs = (primera.match(/\t/g) ?? []).length, pc = (primera.match(/;/g) ?? []).length, co = (primera.match(/,/g) ?? []).length
  const sep = tabs > 0 ? '\t' : pc >= co && pc > 0 ? ';' : ','
  const filas: string[][] = []
  let fila: string[] = [], celda = '', comillas = false
  const cerrarCelda = () => { fila.push(celda.trim()); celda = '' }
  const cerrarFila = () => { cerrarCelda(); if (fila.some((c) => c)) filas.push(fila); fila = [] }
  for (let i = 0; i < t.length; i++) {
    const c = t[i]
    if (comillas) {
      if (c === '"') { if (t[i + 1] === '"') { celda += '"'; i++ } else comillas = false } else celda += c
    } else if (c === '"' && !celda) comillas = true
    else if (c === sep) cerrarCelda()
    else if (c === '\n') cerrarFila()
    else celda += c
  }
  if (celda || fila.length) cerrarFila()
  return filas
}

function fechaValida(a: number, m: number, d: number) {
  const f = new Date(a, m - 1, d)
  return f.getFullYear() === a && f.getMonth() === m - 1 && f.getDate() === d ? f : null
}
/** dd/mm/aaaa, dd-mm-aaaa, dd.mm.aaaa, aaaa-mm-dd o serie de Excel → 'aaaa-mm-dd'. */
export function fechaFlexible(texto: string, hoy = new Date()): string | null {
  const t = texto.trim()
  if (!t) return null
  let f: Date | null = null
  let m = t.match(/^(\d{1,2})[/\-.](\d{1,2})[/\-.](\d{4})$/)
  if (m) f = fechaValida(+m[3], +m[2], +m[1])
  else if ((m = t.match(/^(\d{4})[/\-.](\d{1,2})[/\-.](\d{1,2})$/))) f = fechaValida(+m[1], +m[2], +m[3])
  else if (/^\d{5}$/.test(t)) { const n = +t; if (n >= 10000 && n <= 80000) { const d = new Date(Date.UTC(1899, 11, 30) + n * 86400000); f = new Date(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate()) } }
  if (!f) return null
  if (f > new Date(hoy.getFullYear(), hoy.getMonth(), hoy.getDate()) || f.getFullYear() < 1920) return null
  const p = (n: number) => String(n).padStart(2, '0')
  return `${f.getFullYear()}-${p(f.getMonth() + 1)}-${p(f.getDate())}`
}

export function parentescoCanonico(t: string) {
  const n = norm(t)
  if (!n) return ''
  if (n.startsWith('madre') || n === 'mama') return 'Madre'
  if (n.startsWith('padre') || n === 'papa') return 'Padre'
  if (n.startsWith('tutor')) return 'Tutor legal'
  if (n.startsWith('otro')) return 'Otro familiar'
  return t.trim()
}
const clave = (n: string, a: string, f: string | null) => `${norm(n)}|${norm(a)}|${f ?? ''}`

export function leerJugadores(texto: string, existentes: JugadorLite[] = []): FilaImport[] {
  const filas = tablaDeTexto(texto)
  if (!filas.length) return []
  const cab = filas[0].map((c) => SIN[norm(c)])
  const hayCab = cab.includes('nombre') && cab.filter(Boolean).length >= 2
  const columnas: (Col | undefined)[] = hayCab ? cab : ORDEN
  const datos = hayCab ? filas.slice(1) : filas
  const offset = hayCab ? 2 : 1
  const vistos = new Set(existentes.map((e) => clave(e.nombre, e.apellidos ?? '', e.fechaNacimiento ? e.fechaNacimiento.slice(0, 10) : null)))
  const out: FilaImport[] = []
  datos.forEach((f, n) => {
    const v = (c: Col) => { const i = columnas.indexOf(c); return i >= 0 && i < f.length ? f[i].trim() : '' }
    const nombre = v('nombre'), apellidos = v('apellidos'), fecha = fechaFlexible(v('fecha')), correo = v('correo').toLowerCase()
    let motivo: Motivo | undefined
    if (!nombre) motivo = 'sinNombre'
    else if (!fecha) motivo = 'fechaInvalida'
    else if (correo && !/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(correo)) motivo = 'correoInvalido'
    else {
      const k = clave(nombre, apellidos, fecha)
      if (vistos.has(k)) motivo = out.some((x) => !x.motivo && clave(x.nombre, x.apellidos, x.fecha) === k) ? 'repetida' : 'existe'
      else vistos.add(k)
    }
    out.push({ linea: n + offset, nombre, apellidos, fecha, tutor: v('tutor'), correo, parentesco: parentescoCanonico(v('parentesco')) || 'Tutor legal', telefono: v('telefono'), motivo })
  })
  return out
}
