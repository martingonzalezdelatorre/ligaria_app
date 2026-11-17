// Validación de la inscripción en servidor. Replica packages/ligaria_inscripcion (esquema.dart): mismas reglas
// y mismos códigos. Las incidencias llevan solo campo y código, NUNCA el valor introducido.
import {
  validarCodigoPostal, validarDniNie, validarDocumento, validarEmail, validarIban, validarPasaporte, validarTelefono,
} from "./formatos.ts";

export type Incidencia = { campo: string; codigo: string; severidad: "error" | "aviso" };
// deno-lint-ignore no-explicit-any
type Rec = Record<string, any>;

const vacio = (s: unknown) => typeof s !== "string" || s.trim() === "";
const NIVELES = ["INICIACION", "INTERMEDIO", "AVANZADO", "COMPETICION"];
const MODALIDADES = ["COLECTIVA", "INDIVIDUAL", "MINITENIS", "OTRA"];
const OBLIGATORIOS = ["TRATAMIENTO_DATOS", "DATOS_SALUD", "REGLAMENTO_CONDICIONES"];

export function validarPayload(p: Rec, hoy: Date, config: { exencionActiva: boolean }): Incidencia[] {
  const out: Incidencia[] = [];
  const err = (campo: string, codigo: string) => out.push({ campo, codigo, severidad: "error" });
  const aviso = (campo: string) => out.push({ campo, codigo: "recomendable", severidad: "aviso" });
  const oblig = (campo: string, v: unknown) => vacio(v) && err(campo, "obligatorio");

  const a: Rec = p.alumno ?? {};
  const d: Rec = p.deportivos ?? {};
  const lic = p.licencia?.tramita_licencia === true;
  const tutores: Rec[] = Array.isArray(p.tutores) ? p.tutores : [];
  const autorizados: Rec[] = Array.isArray(p.autorizados) ? p.autorizados : [];
  const s: Rec = p.salud ?? {};
  const g: Rec = p.pago ?? {};

  // Alumno
  oblig("alumno.nombre", a.nombre);
  oblig("alumno.apellidos", a.apellidos);
  const nac = vacio(a.fecha_nacimiento) ? null : new Date(`${a.fecha_nacimiento}T00:00:00Z`);
  if (!nac) err("alumno.fechaNacimiento", "obligatorio");
  else if (isNaN(nac.getTime()) || nac > hoy) err("alumno.fechaNacimiento", "formato");
  const sinDoc = vacio(a.documento_tipo) || vacio(a.documento_numero);
  if (sinDoc) lic ? err("alumno.documento", "condicional") : aviso("alumno.documento");
  else {
    const ok = a.documento_tipo === "DNI"
      ? /^\d/.test(a.documento_numero.trim()) && validarDniNie(a.documento_numero)
      : a.documento_tipo === "NIE"
      ? /^[XYZxyz]/.test(a.documento_numero.trim()) && validarDniNie(a.documento_numero)
      : a.documento_tipo === "PASAPORTE" && validarPasaporte(a.documento_numero);
    if (!ok) err("alumno.documento", "formato");
  }
  if (lic && vacio(a.nacionalidad)) err("alumno.nacionalidad", "condicional");
  for (const [k, c] of [["direccion", "alumno.direccion"], ["codigo_postal", "alumno.codigoPostal"], ["localidad", "alumno.localidad"]]) {
    if (vacio(a[k])) lic ? err(c, "condicional") : aviso(c);
  }
  if (!vacio(a.codigo_postal) && !validarCodigoPostal(a.codigo_postal)) err("alumno.codigoPostal", "formato");

  // Deportivos
  if (!NIVELES.includes(d.nivel)) err("deportivos.nivel", "obligatorio");
  if (d.experiencia_anios == null || vacio(d.experiencia_club)) aviso("deportivos.experienciaPrevia");
  if (!Array.isArray(p.franjas) || p.franjas.length === 0) err("deportivos.franjas", "obligatorio");
  if (!MODALIDADES.includes(d.modalidad)) err("deportivos.modalidad", "obligatorio");
  else if (d.modalidad === "OTRA" && vacio(d.modalidad_otra)) err("deportivos.modalidadOtra", "condicional");

  // Tutores
  if (tutores.length < 1 || tutores.length > 2) err("tutores", "num_tutores");
  if (tutores.length === 1) aviso("tutores[1]");
  if (tutores.filter((t) => t.es_firmante_principal === true).length !== 1) err("tutores", "firmante_principal");
  const seFactura = [g.fact_razon_social, g.fact_nif, g.fact_direccion].some((x) => !vacio(x));
  tutores.forEach((t, i) => {
    const c = `tutores[${i}]`;
    oblig(`${c}.nombre`, t.nombre);
    oblig(`${c}.apellidos`, t.apellidos);
    if (vacio(t.documento_numero)) err(`${c}.documentoNumero`, "obligatorio");
    else if (!validarDocumento(t.documento_numero)) err(`${c}.documentoNumero`, "formato");
    if (vacio(t.relacion)) err(`${c}.relacion`, "obligatorio");
    if (vacio(t.telefono_movil)) err(`${c}.telefonoMovil`, "obligatorio");
    else if (!validarTelefono(t.telefono_movil, true)) err(`${c}.telefonoMovil`, "formato");
    if (vacio(t.telefono_alternativo)) aviso(`${c}.telefonoAlternativo`);
    else if (!validarTelefono(t.telefono_alternativo)) err(`${c}.telefonoAlternativo`, "formato");
    if (vacio(t.email)) err(`${c}.email`, "obligatorio");
    else if (!validarEmail(t.email)) err(`${c}.email`, "formato");
    if (seFactura && vacio(t.direccion)) err(`${c}.direccion`, "condicional");
    if (!vacio(t.restricciones_recogida) && a.custodia_compartida !== true) err(`${c}.restriccionesRecogida`, "condicional");
  });

  // Personas autorizadas
  autorizados.forEach((x, i) => {
    const c = `autorizados[${i}]`;
    oblig(`${c}.nombre`, x.nombre);
    oblig(`${c}.apellidos`, x.apellidos);
    oblig(`${c}.parentesco`, x.parentesco);
    if (vacio(x.telefono)) err(`${c}.telefono`, "obligatorio");
    else if (!validarTelefono(x.telefono)) err(`${c}.telefono`, "formato");
    if (!vacio(x.documento_numero) && !validarDocumento(x.documento_numero)) err(`${c}.documentoNumero`, "formato");
  });

  // Salud y emergencia
  oblig("salud.emergenciaNombre", s.emergencia_nombre);
  oblig("salud.emergenciaParentesco", s.emergencia_parentesco);
  if (vacio(s.emergencia_telefono)) err("salud.emergenciaTelefono", "obligatorio");
  else if (!validarTelefono(s.emergencia_telefono)) err("salud.emergenciaTelefono", "formato");
  for (const k of ["alergias", "enfermedades"]) {
    const l: Rec = s[k] ?? {};
    if (l.ninguna === true && !vacio(l.texto)) err(`salud.${k}`, "condicional");
    else if (l.ninguna !== true && vacio(l.texto)) err(`salud.${k}`, "obligatorio");
  }
  if (vacio(s.medicacion)) aviso("salud.medicacion");
  if (vacio(s.lesiones)) aviso("salud.lesiones");
  if (s.tiene_certificado_medico !== true || vacio(s.certificado_fecha)) aviso("salud.certificadoMedico");
  if (vacio(s.tarjeta_sanitaria_o_seguro)) aviso("salud.tarjetaSanitariaOSeguro");
  if (s.declaracion_aptitud !== true) aviso("salud.declaracionAptitud");

  // Pago
  if (vacio(g.periodicidad)) err("pago.periodicidad", "obligatorio");
  if (vacio(g.forma_pago)) err("pago.formaPago", "obligatorio");
  else if (g.forma_pago === "DOMICILIACION") {
    oblig("pago.titularCuenta", g.titular_cuenta);
    if (vacio(g.iban)) err("pago.iban", "obligatorio");
    else if (!validarIban(g.iban)) err("pago.iban", "formato");
    if (g.mandato_sepa_aceptado !== true) err("pago.mandatoSepa", "obligatorio");
  }

  // Licencia y seguro
  const l: Rec = p.licencia ?? {};
  if (vacio(l.seguro)) err("licencia.seguro", "obligatorio");
  if (l.seguro === "PROPIO") {
    if (vacio(l.aseguradora)) err("licencia.aseguradora", "condicional");
    if (vacio(l.poliza)) err("licencia.poliza", "condicional");
  }

  // Consentimientos
  const aceptados = new Set<string>(
    (Array.isArray(p.consentimientos) ? p.consentimientos : []).filter((c: Rec) => c.aceptado === true).map((c: Rec) => c.tipo),
  );
  for (const t of OBLIGATORIOS) if (!aceptados.has(t)) err(`consentimientos.${t}`, "consentimiento");
  if ((a.puede_irse_solo === true || autorizados.length > 0) && !aceptados.has("SALIDA_RECOGIDA")) {
    err("consentimientos.SALIDA_RECOGIDA", "consentimiento");
  }
  if (config.exencionActiva && !aceptados.has("EXENCION_RESPONSABILIDAD")) err("consentimientos.EXENCION_RESPONSABILIDAD", "consentimiento");
  if (!aceptados.has("ATENCION_MEDICA_URGENCIA")) aviso("consentimientos.ATENCION_MEDICA_URGENCIA");

  // La edad no decide quién firma: firma siempre el tutor (el aviso de ≥14 años es solo informativo, de la interfaz).
  return out;
}

export const soloErrores = (i: Incidencia[]) => i.filter((x) => x.severidad === "error");
