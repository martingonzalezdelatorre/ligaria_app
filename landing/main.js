const C = window.LIGARIA || {};
C.apiUrl = (C.apiUrl || '').replace(/\/+$/, '');
document.getElementById('y').textContent = new Date().getFullYear();
const f = document.getElementById('form'), msg = f.querySelector('.msg'), btn = f.querySelector('button');

// Enlace del correo de invitación (entrenador, jugador, organizador…): /?email=…&token=…#registro.
// El token demuestra que la invitación llegó a ese buzón; se guarda en memoria y se borra de la barra de direcciones.
const params = new URLSearchParams(location.search);
const invitacionToken = (params.get('token') || '').trim();
if (params.has('token')) {
  f.email.value = (params.get('email') || '').trim();
  const p = f.querySelector('[name=perfil]'); p.value = 'invitado';
  history.replaceState(null, '', location.pathname + location.hash);
}

// Versión vigente de los términos y del contrato de encargo: el servidor guarda cuándo se aceptó.
const TERMINOS_VERSION = '2026-12-14';
// Mensaje único a propósito: no revelar si un correo o una escuela ya existen.
const ERROR_ALTA = 'No se puede crear la cuenta, contacte con el departamento técnico en tecnico@ligaria.es';

f.addEventListener('submit', async (e) => {
  e.preventDefault();
  if (!f.checkValidity()) { f.reportValidity(); return; }
  if (!C.apiUrl) { msg.textContent = 'Registro no configurado todavía.'; return; }
  const d = Object.fromEntries(new FormData(f));
  const invitado = d.perfil === 'invitado';
  if (['escuela', 'ayuntamiento'].includes(d.perfil) && !(d.escuela || '').trim()) {
    msg.textContent = 'Indica el nombre de tu escuela o ayuntamiento.'; return;
  }
  btn.disabled = true; msg.textContent = 'Creando tu cuenta…';
  try {
    const r = await fetch(`${C.apiUrl}/api/auth/registro`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        email: d.email.trim(), password: d.password, nombre: d.nombre.trim(),
        // Invitados (familias, entrenadores, jugadores): sin perfil; el alta solo prospera si hay una invitación para ese correo.
        ...(invitado ? {} : { perfil: d.perfil, entidad: (d.escuela || '').trim() }),
        terminosVersion: TERMINOS_VERSION,
        invitacionToken: invitacionToken || null,
      }),
    });
    if (!r.ok) {
      // Detalle solo en la consola del navegador (F12); al usuario se le muestra el mensaje genérico.
      console.error('Alta fallida', r.status, await r.json().catch(() => ({})));
      msg.textContent = ERROR_ALTA;
      return;
    }
    f.reset();
    msg.textContent = '¡Cuenta creada! Te llevamos a la app para que entres con tu correo y contraseña…';
    setTimeout(() => { location.href = C.appUrl; }, 1500);
  } catch { msg.textContent = 'Error de conexión. Inténtalo de nuevo.'; }
  finally { btn.disabled = false; }
});

// «Invitado»: no tiene escuela propia que nombrar.
const sel = f.querySelector('[name=perfil]');
sel.addEventListener('change', () => {
  const inv = sel.value === 'invitado';
  document.getElementById('lescuela').hidden = inv;
  document.getElementById('ayudaInvitado').hidden = !inv;
});
if (invitacionToken) sel.dispatchEvent(new Event('change')); // llegó por invitación: ya sabemos que es «Invitado»
