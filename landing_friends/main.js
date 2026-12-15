const C = window.FRIENDS || {};
C.apiUrl = (C.apiUrl || '').replace(/\/+$/, '');
document.getElementById('y').textContent = new Date().getFullYear();
const f = document.getElementById('form'), msg = f.querySelector('.msg'), btn = f.querySelector('button');

// Mensaje único a propósito: no revelar si un correo ya existe.
const ERROR_ALTA = 'No se puede crear la cuenta. Inténtalo de nuevo o escríbenos a ' + (C.contactEmail || 'soporte') + '.';

f.addEventListener('submit', async (e) => {
  e.preventDefault();
  if (!f.checkValidity()) { f.reportValidity(); return; }
  if (!C.apiUrl) { msg.textContent = 'Registro no configurado todavía.'; return; }
  const d = Object.fromEntries(new FormData(f));
  if (d.web) return; // honeypot anti-bots
  btn.disabled = true; msg.textContent = 'Creando tu cuenta…';
  try {
    const r = await fetch(`${C.apiUrl}/api/auth/registro`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: d.email.trim(), password: d.password, nombre: d.nombre.trim() }),
    });
    if (!r.ok) { console.error('Alta fallida', r.status, await r.json().catch(() => ({}))); msg.textContent = ERROR_ALTA; return; }
    f.reset();
    msg.textContent = '¡Cuenta creada! Te llevamos a la app para que entres con tu correo y contraseña…';
    setTimeout(() => { location.href = C.appUrl || '/'; }, 1500);
  } catch { msg.textContent = 'Error de conexión. Inténtalo de nuevo.'; }
  finally { btn.disabled = false; }
});
