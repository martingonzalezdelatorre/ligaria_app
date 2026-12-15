// Registro de madres, padres y tutores: /familias.html
// El alta (POST api/auth/registro) solo prospera si la escuela ha invitado antes a ese correo.
// Al entrar en la app, el tutor añade a sus hijos.
const C = window.LIGARIA || {};
C.apiUrl = (C.apiUrl || '').replace(/\/+$/, '');
document.getElementById('y').textContent = new Date().getFullYear();
document.getElementById('app').href = C.appUrl || '/';
const f = document.getElementById('form'), msg = f.querySelector('.msg'), btn = f.querySelector('button');

// El correo de invitación trae el email ya escrito (?email=…): debe ser el mismo con el que se registre.
// También trae el token personal que demuestra que la invitación llegó a ese buzón: se guarda en memoria y se
// borra de la barra de direcciones (historial, capturas).
const params = new URLSearchParams(location.search);
const correoInvitado = (params.get('email') || '').trim();
const invitacionToken = (params.get('token') || '').trim();
if (correoInvitado) f.email.value = correoInvitado;
if (params.has('token')) history.replaceState(null, '', location.pathname);

// Versión vigente de los términos: el servidor guarda cuándo se aceptó.
const TERMINOS_VERSION = '2026-12-14';
// Mensaje único a propósito: no revelar si un correo tiene invitación o ya tiene cuenta.
const ERROR_ALTA = 'No se puede crear la cuenta. Usa el mismo correo al que te escribió tu escuela o pídele una invitación nueva.';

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
      body: JSON.stringify({ email: d.email.trim(), password: d.password, nombre: d.nombre.trim(), terminosVersion: TERMINOS_VERSION, invitacionToken: invitacionToken || null }),
    });
    if (!r.ok) { console.error('Alta fallida', r.status, await r.json().catch(() => ({}))); msg.textContent = ERROR_ALTA; return; }
    f.reset();
    msg.textContent = '¡Cuenta creada! Te llevamos a la app para que entres y añadas a tus hijos…';
    setTimeout(() => { location.href = C.appUrl || '/'; }, 1500);
  } catch { msg.textContent = 'Error de conexión. Inténtalo de nuevo.'; }
  finally { btn.disabled = false; }
});
