// Modelo de la inscripción (estado del formulario). Clases mutables a propósito: son el estado de un
// formulario en edición. Solo contiene los campos aprobados (minimización).

enum DocumentoTipo { dni, nie, pasaporte }

enum Nivel { iniciacion, intermedio, avanzado, competicion }

enum Objetivo { ocio, mejora, competicion }

enum Mano { diestro, zurdo, ambidiestro }

enum Modalidad { colectiva, individual, minitenis, otra }

enum Tramo { manana, mediodia, tarde }

enum RelacionTutor { padre, madre, tutor }

enum Periodicidad { mensual, trimestral, anual }

enum FormaPago { domiciliacion, tarjeta, transferencia, efectivo }

enum Descuento { hermanos, familiaNumerosa, socio }

enum SeguroAccidentes { incluidoPorEscuela, propio }

enum TipoConsentimiento {
  tratamientoDatos,
  datosSalud,
  reglamentoCondiciones,
  imagenWeb,
  imagenRedes,
  imagenCarteleria,
  atencionMedicaUrgencia,
  salidaRecogida,
  comunicacionesComerciales,
  exencionResponsabilidad,
}

/// Obligatorios siempre (bloquean el envío).
const consentimientosObligatorios = {
  TipoConsentimiento.tratamientoDatos,
  TipoConsentimiento.datosSalud,
  TipoConsentimiento.reglamentoCondiciones,
};

class AlumnoDatos {
  String? nombre;
  String? apellidos;
  DateTime? fechaNacimiento;
  String? sexo; // 'M' | 'F' | 'X'
  DocumentoTipo? documentoTipo;
  String? documentoNumero;
  String? nacionalidad;
  String? direccion;
  String? codigoPostal;
  String? localidad;
  bool custodiaCompartida = false;
  bool puedeIrseSolo = false;
  AlumnoDatos();
}

class FranjaHoraria {
  final int dia; // 1 (lunes) … 7 (domingo)
  final Tramo tramo;
  const FranjaHoraria(this.dia, this.tramo);
}

class DeportivosDatos {
  Nivel? nivel;
  int? experienciaAnios;
  String? experienciaClub;
  Objetivo? objetivo;
  Mano? mano;
  Modalidad? modalidad;
  String? modalidadOtra;
  List<FranjaHoraria> franjas = [];
  String? preferenciaTexto;
  DeportivosDatos();
}

class TutorDatos {
  String? nombre;
  String? apellidos;
  String? documentoNumero;
  RelacionTutor? relacion;
  String? telefonoMovil;
  String? telefonoAlternativo;
  String? email;
  String? direccion;
  bool esFirmantePrincipal = false;
  bool esUsuarioActual =
      false; // el tutor que está rellenando el formulario (su cuenta queda enlazada al alumno)
  String? restriccionesRecogida;
  TutorDatos();
}

class AutorizadoDatos {
  String? nombre;
  String? apellidos;
  String? telefono;
  String? parentesco;
  String? documentoNumero; // opcional
  AutorizadoDatos();
}

/// Alergias / enfermedades: o se declara «ninguna» explícitamente, o se describe.
class ListaSalud {
  bool ninguna = false;
  String? texto;
  ListaSalud();
}

class SaludDatos {
  String? emergenciaNombre;
  String? emergenciaTelefono;
  String? emergenciaParentesco;
  ListaSalud alergias = ListaSalud();
  ListaSalud enfermedades = ListaSalud();
  String? medicacion;
  String? lesiones;
  bool tieneCertificadoMedico = false;
  DateTime? certificadoFecha;
  String? tarjetaSanitariaOSeguro;
  bool declaracionAptitud = false;
  SaludDatos();
}

class PagoDatos {
  Periodicidad? periodicidad;
  FormaPago? formaPago;
  String? titularCuenta;
  String? iban;
  bool mandatoSepaAceptado = false;
  String? factRazonSocial;
  String? factNif;
  String? factDireccion;
  Set<Descuento> descuentos = {};
  PagoDatos();

  bool get hayDatosFacturacion => [
    factRazonSocial,
    factNif,
    factDireccion,
  ].any((s) => (s ?? '').trim().isNotEmpty);
}

class LicenciaSeguroDatos {
  bool tramitaLicencia = false;
  SeguroAccidentes? seguro;
  String? aseguradora;
  String? poliza;
  LicenciaSeguroDatos();
}

/// Casillas de consentimiento. NUNCA premarcadas: el estado inicial es «no aceptado» para todas.
class ConsentimientosEstado {
  final Map<TipoConsentimiento, bool> aceptados;
  ConsentimientosEstado.vacio()
    : aceptados = {for (final t in TipoConsentimiento.values) t: false};
  bool operator [](TipoConsentimiento t) => aceptados[t] ?? false;
  void operator []=(TipoConsentimiento t, bool v) => aceptados[t] = v;
}

/// Configuración de la escuela que afecta a la validación.
class ConfigInscripcion {
  final bool exencionActiva;
  const ConfigInscripcion({this.exencionActiva = false});
}

class DatosInscripcion {
  AlumnoDatos alumno = AlumnoDatos();
  DeportivosDatos deportivos = DeportivosDatos();
  List<TutorDatos> tutores = [];
  List<AutorizadoDatos> autorizados = [];
  SaludDatos salud = SaludDatos();
  PagoDatos pago = PagoDatos();
  LicenciaSeguroDatos licencia = LicenciaSeguroDatos();
  ConsentimientosEstado consentimientos = ConsentimientosEstado.vacio();
  DatosInscripcion();
}
