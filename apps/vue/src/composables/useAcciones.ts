import { useAccion } from './useAsync'
import { useUi } from '@/stores/ui'

/** Atajo: acción con toasts de error automáticos. */
export function useAcciones() {
  const ui = useUi()
  const { ocupado, ejecutar } = useAccion((e) => ui.error(e))
  return { ocupado, ejecutar, ui }
}
