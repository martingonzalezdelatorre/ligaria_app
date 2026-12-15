// Formulario «Solicitar presentación» de las páginas por segmento.
// Envía la solicitud a la API (POST api/publico/solicitudes-presentacion); solo la lee el administrador de la plataforma.
const C = window.LIGARIA || {};
C.apiUrl = (C.apiUrl || '').replace(/\/+$/, '');
const y = document.getElementById('y'); if (y) y.textContent = new Date().getFullYear();

const f = document.getElementById('form-presentacion');
if (f) {
  const msg = f.querySelector('.msg'), btn = f.querySelector('button[type=submit]');
  const ERROR = 'No hemos podido enviar la solicitud. Inténtalo de nuevo o escríbenos a info@ligaria.es.';
  const set = (t, err) => { msg.textContent = t; msg.classList.toggle('err', !!err); };

  f.addEventListener('submit', async (e) => {
    e.preventDefault();
    if (!f.checkValidity()) { f.reportValidity(); return; }
    if (!C.apiUrl) { set('Formulario no configurado todavía.', true); return; }
    const d = Object.fromEntries(new FormData(f));
    if (d.web) return; // honeypot anti-bots
    btn.disabled = true; set('Enviando…');
    try {
      const r = await fetch(`${C.apiUrl}/api/publico/solicitudes-presentacion`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          segmento: f.dataset.segmento,
          nombre: d.nombre.trim(),
          email: d.email.trim(),
          consentimiento: !!d.ok,
          entidad: (d.entidad || '').trim() || null,
          telefono: (d.telefono || '').trim() || null,
          mensaje: (d.mensaje || '').trim() || null,
          origen: location.pathname,
        }),
      });
      if (!r.ok) { console.error('Solicitud fallida', r.status, await r.text().catch(() => '')); set(ERROR, true); return; }
      f.reset();
      set('¡Gracias! Hemos recibido tu solicitud y te contactaremos para concertar la presentación.');
    } catch { set('Error de conexión. Inténtalo de nuevo.', true); }
    finally { btn.disabled = false; }
  });
}
