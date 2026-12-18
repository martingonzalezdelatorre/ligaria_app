import { onMounted, ref, shallowRef, watch, type WatchSource } from 'vue'

/** Carga asíncrona con estado de carga/error y recarga. Si `fuente` cambia, vuelve a cargar. */
export function useAsync<T>(fn: () => Promise<T>, opts: { fuente?: WatchSource | WatchSource[]; inicial?: T; inmediato?: boolean } = {}) {
  const data = shallowRef<T | undefined>(opts.inicial)
  const cargando = ref(false)
  const error = ref<string | null>(null)
  let id = 0
  async function recargar() {
    const mi = ++id
    cargando.value = true
    error.value = null
    try {
      const r = await fn()
      if (mi === id) data.value = r
    } catch (e) {
      if (mi === id) error.value = e instanceof Error ? e.message : String(e)
    } finally {
      if (mi === id) cargando.value = false
    }
  }
  if (opts.inmediato !== false) onMounted(recargar)
  if (opts.fuente) watch(opts.fuente, recargar)
  return { data, cargando, error, recargar }
}

/** Ejecuta una acción mostrando estado "ocupado"; los errores van a un toast. */
export function useAccion(onError: (e: unknown) => void) {
  const ocupado = ref(false)
  async function ejecutar<R>(fn: () => Promise<R>): Promise<R | undefined> {
    ocupado.value = true
    try { return await fn() } catch (e) { onError(e) } finally { ocupado.value = false }
  }
  return { ocupado, ejecutar }
}
