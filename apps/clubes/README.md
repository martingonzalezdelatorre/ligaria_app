# Ligaria Clubes

Web en Vue 3 para que los clubes publiquen sus pistas. Usa la API de Ligaria Friends (`backend/friends`), la misma que la app.

```bash
npm install
npm run dev     # http://localhost:5175
npm run build   # comprobación de tipos y build
```

La URL de la API se cambia con `VITE_API_URL` (por defecto `http://localhost:5153`).
En producción hay que añadir el origen de la web a `Cors:Origins` en la API.
