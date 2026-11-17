// Validadores de formato (mismas reglas que packages/ligaria_inscripcion/lib/src/validadores.dart).
// Sin APIs de Deno: se prueban con node --test. Devuelven true si el valor es válido y nunca registran el valor.

const LETRAS_DNI = "TRWAGMYFPDXBNJZSQVHLCKE";
const compacto = (s: string) => s.replace(/[\s.\-]/g, "").toUpperCase();

export function validarDniNie(valor: string): boolean {
  const v = compacto(valor);
  const dni = /^(\d{8})([A-Z])$/.exec(v);
  if (dni) return LETRAS_DNI[parseInt(dni[1], 10) % 23] === dni[2];
  const nie = /^([XYZ])(\d{7})([A-Z])$/.exec(v);
  if (nie) return LETRAS_DNI[parseInt(`${"XYZ".indexOf(nie[1])}${nie[2]}`, 10) % 23] === nie[3];
  return false;
}

export const validarPasaporte = (valor: string) => /^[A-Z0-9]{6,9}$/.test(compacto(valor));

/** Documento sin tipo declarado: con forma de DNI/NIE exige letra correcta; si no, se acepta como pasaporte. */
export function validarDocumento(valor: string): boolean {
  const v = compacto(valor);
  return /^(\d{8}[A-Z]|[XYZ]\d{7}[A-Z])$/.test(v) ? validarDniNie(v) : validarPasaporte(v);
}

export function validarTelefono(valor: string, soloMovil = false): boolean {
  let v = valor.replace(/[\s.\-()]/g, "");
  if (v.startsWith("+34")) v = v.slice(3);
  else if (v.startsWith("0034")) v = v.slice(4);
  return (soloMovil ? /^[67]\d{8}$/ : /^[6-9]\d{8}$/).test(v);
}

export const validarEmail = (valor: string) =>
  /^[A-Za-z0-9._%+\-]+@[A-Za-z0-9\-]+(\.[A-Za-z0-9\-]+)*\.[A-Za-z]{2,}$/.test(valor.trim());

export const validarCodigoPostal = (valor: string) => /^\d{5}$/.test(valor.trim());

export function validarIban(valor: string): boolean {
  const v = compacto(valor);
  if (!/^[A-Z]{2}\d{2}[A-Z0-9]{11,30}$/.test(v)) return false;
  if (v.startsWith("ES") && v.length !== 24) return false;
  const r = v.slice(4) + v.slice(0, 4);
  let resto = 0;
  for (const ch of r) {
    const c = ch.charCodeAt(0);
    const n = c >= 65 ? c - 55 : c - 48;
    resto = (n >= 10 ? resto * 100 + n : resto * 10 + n) % 97;
  }
  return resto === 1;
}

/** Edad cumplida en `ref` (el día del cumpleaños ya cuenta el año). */
export function edadEn(nac: Date, ref: Date): number {
  let e = ref.getUTCFullYear() - nac.getUTCFullYear();
  const antes = ref.getUTCMonth() < nac.getUTCMonth() ||
    (ref.getUTCMonth() === nac.getUTCMonth() && ref.getUTCDate() < nac.getUTCDate());
  if (antes) e--;
  return e;
}
