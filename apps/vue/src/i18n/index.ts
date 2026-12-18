import { ref } from 'vue'

export const IDIOMAS = [
  { id: 'es', nombre: 'Español', intl: 'es-ES' },
  { id: 'en', nombre: 'English', intl: 'en-GB' },
  { id: 'ca', nombre: 'Català', intl: 'ca-ES' },
  { id: 'eu', nombre: 'Euskara', intl: 'eu-ES' },
  { id: 'fr', nombre: 'Français', intl: 'fr-FR' },
  { id: 'gl', nombre: 'Galego', intl: 'gl-ES' },
] as const
export type Idioma = (typeof IDIOMAS)[number]['id']

const CLAVE = 'ligaria_idioma'
function inicial(): Idioma {
  const g = localStorage.getItem(CLAVE)
  if (IDIOMAS.some((i) => i.id === g)) return g as Idioma
  const n = navigator.language.slice(0, 2)
  return (IDIOMAS.find((i) => i.id === n)?.id ?? 'es') as Idioma
}
export const idioma = ref<Idioma>(inicial())
export const intlLocale = () => IDIOMAS.find((i) => i.id === idioma.value)!.intl

const cargadores: Record<string, () => Promise<{ default: Record<string, string> }>> = {
  en: () => import('./locales/en.json'),
  ca: () => import('./locales/ca.json'),
  eu: () => import('./locales/eu.json'),
  fr: () => import('./locales/fr.json'),
  gl: () => import('./locales/gl.json'),
}

let exactas = new Map<string, string>()
let patrones: { re: RegExp; nombres: string[]; destino: string }[] = []
const norm = (s: string) => s.replace(/\s+/g, ' ').trim()

async function cargarTabla(id: Idioma) {
  exactas = new Map(); patrones = []
  if (id === 'es') return
  const [{ default: flutter }, { default: extra }, { default: extra2 }] = await Promise.all([
    cargadores[id](),
    import('./extra.json') as Promise<{ default: Record<string, Record<string, string>> }>,
    import('./extra-importar.json') as Promise<{ default: Record<string, Record<string, string>> }>,
  ])
  const todo: Record<string, string> = { ...flutter }
  for (const [es, t] of [...Object.entries(extra), ...Object.entries(extra2)]) if (t[id]) todo[es] = t[id]
  for (const [es, tr] of Object.entries(todo)) {
    if (/\{\w+\}/.test(es)) {
      const nombres: string[] = []
      const re = norm(es).replace(/[.*+?^$()|[\]\\]/g, '\\$&').replace(/\{(\w+)\}/g, (_, n) => { nombres.push(n); return '(.+?)' })
      patrones.push({ re: new RegExp(`^${re}$`), nombres, destino: tr })
    } else exactas.set(norm(es), tr)
  }
  patrones.sort((a, b) => b.re.source.length - a.re.source.length)
}

/** Traduce un texto en español (clave) al idioma activo; sin traducción devuelve el original. */
export function traducir(es: string): string {
  if (idioma.value === 'es') return es
  const m = es.match(/^(\s*)([\s\S]*?)(\s*)$/)!
  const nucleo = norm(m[2])
  if (!nucleo) return es
  const e = exactas.get(nucleo)
  if (e) return m[1] + e + m[3]
  for (const p of patrones) {
    const r = nucleo.match(p.re)
    if (r) {
      const caps = p.nombres.map((_, i) => traducirInterno(r[i + 1]))
      // Si un mismo marcador se repite («{0}/{0}») cada aparición es un valor distinto: se asignan por orden.
      if (new Set(p.nombres).size < p.nombres.length) { let k = 0; return m[1] + p.destino.replace(/\{(\w+)\}/g, () => caps[k++] ?? '') + m[3] }
      const vals: Record<string, string> = {}
      p.nombres.forEach((n, i) => (vals[n] = caps[i]))
      return m[1] + p.destino.replace(/\{(\w+)\}/g, (_, n) => vals[n] ?? '') + m[3]
    }
  }
  return es
}
const traducirInterno = (s: string) => exactas.get(norm(s)) ?? s
export const t = traducir

// ─── Traductor del DOM ───
const TEXTO = new WeakMap<Node, { orig: string; trad: string }>()
const ATTRS = ['placeholder', 'title', 'aria-label']
const ATTR_REC = new WeakMap<Element, Record<string, { orig: string; trad: string }>>()
const IGNORAR = new Set(['SCRIPT', 'STYLE', 'TEXTAREA', 'CODE'])

function texto(n: Node) {
  const v = n.nodeValue ?? ''
  const rec = TEXTO.get(n)
  const fuente = rec && v === rec.trad ? rec.orig : v
  const trad = traducir(fuente)
  if (trad !== v) n.nodeValue = trad
  TEXTO.set(n, { orig: fuente, trad })
}
function atributos(el: Element) {
  let reg = ATTR_REC.get(el)
  for (const a of ATTRS) {
    const v = el.getAttribute(a)
    if (v == null) continue
    const rec = reg?.[a]
    const fuente = rec && v === rec.trad ? rec.orig : v
    const trad = traducir(fuente)
    if (trad !== v) el.setAttribute(a, trad)
    if (!reg) { reg = {}; ATTR_REC.set(el, reg) }
    reg[a] = { orig: fuente, trad }
  }
}
function recorrer(raiz: Node) {
  if (raiz.nodeType === Node.TEXT_NODE) { if (!IGNORAR.has(raiz.parentElement?.tagName ?? '')) texto(raiz); return }
  if (raiz.nodeType !== Node.ELEMENT_NODE) return
  const el = raiz as Element
  if (IGNORAR.has(el.tagName)) return
  atributos(el)
  const w = document.createTreeWalker(el, NodeFilter.SHOW_TEXT | NodeFilter.SHOW_ELEMENT)
  for (let n = w.nextNode(); n; n = w.nextNode()) {
    if (n.nodeType === Node.TEXT_NODE) { if (!IGNORAR.has(n.parentElement?.tagName ?? '')) texto(n) } else if (!IGNORAR.has((n as Element).tagName)) atributos(n as Element)
  }
}

let observador: MutationObserver | null = null
export async function cambiarIdioma(id: Idioma) {
  localStorage.setItem(CLAVE, id)
  await cargarTabla(id)
  idioma.value = id
  document.documentElement.lang = id
  recorrer(document.body)
  document.title = 'Ligaria IA'
}
export async function iniciarI18n() {
  await cargarTabla(idioma.value)
  document.documentElement.lang = idioma.value
  observador = new MutationObserver((ms) => {
    if (idioma.value === 'es') return
    for (const m of ms) {
      if (m.type === 'childList') m.addedNodes.forEach(recorrer)
      else if (m.type === 'characterData') texto(m.target)
      else if (m.type === 'attributes' && m.target.nodeType === Node.ELEMENT_NODE) atributos(m.target as Element)
    }
  })
  observador.observe(document.body, { childList: true, subtree: true, characterData: true, attributes: true, attributeFilter: ATTRS })
  if (idioma.value !== 'es') recorrer(document.body)
}
