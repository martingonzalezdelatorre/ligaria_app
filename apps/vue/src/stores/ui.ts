import { defineStore } from 'pinia'
import { ref } from 'vue'

export interface Toast { id: number; texto: string; tipo: 'ok' | 'error' | 'info' }

export const useUi = defineStore('ui', () => {
  const toasts = ref<Toast[]>([])
  let n = 0
  function avisar(texto: string, tipo: Toast['tipo'] = 'info') {
    const id = ++n
    toasts.value.push({ id, texto, tipo })
    setTimeout(() => (toasts.value = toasts.value.filter((t) => t.id !== id)), 4200)
  }
  const ok = (t: string) => avisar(t, 'ok')
  const error = (e: unknown) => avisar(e instanceof Error ? e.message : String(e), 'error')

  // confirmación
  const confirmacion = ref<{ titulo: string; texto?: string; peligro?: boolean; etiqueta?: string; resolver: (v: boolean) => void } | null>(null)
  function confirmar(titulo: string, opts: { texto?: string; peligro?: boolean; etiqueta?: string } = {}) {
    return new Promise<boolean>((resolver) => (confirmacion.value = { titulo, ...opts, resolver }))
  }
  function responder(v: boolean) {
    confirmacion.value?.resolver(v)
    confirmacion.value = null
  }
  return { toasts, avisar, ok, error, confirmacion, confirmar, responder }
})
