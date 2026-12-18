const env = import.meta.env
export const config = {
  apiUrl: ((env.VITE_API_URL as string | undefined) ?? 'http://localhost:5152').replace(/\/+$/, ''),
  familiasUrl: (env.VITE_FAMILIAS_URL as string | undefined) ?? 'https://escuelas.ligaria.es/familias.html',
  registroUrl: (env.VITE_REGISTRO_URL as string | undefined) ?? 'https://escuelas.ligaria.es/#registro',
  correoSoporte: 'info@ligaria.es',
}
