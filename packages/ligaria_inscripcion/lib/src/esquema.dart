import 'edad.dart';
import 'modelo.dart';
import 'validadores.dart';

/// `error` bloquea el envío; `aviso` (campos recomendables) no.
enum Severidad { error, aviso }

/// Una incidencia de validación. Solo lleva el campo y un código: NUNCA el valor introducido
/// (los mensajes y logs no pueden contener datos personales ni de salud).
class Incidencia {
  final String campo;
  final String
  codigo; // obligatorio | formato | condicional | recomendable | firmante_principal | num_tutores | consentimiento
  final Severidad severidad;
  const Incidencia(this.campo, this.codigo, this.severidad);

  @override
  String toString() => '$campo:$codigo';
}

class ResultadoValidacion {
  final List<Incidencia> incidencias;
  ResultadoValidacion(this.incidencias);
  List<Incidencia> get errores =>
      incidencias.where((i) => i.severidad == Severidad.error).toList();
  List<Incidencia> get avisos =>
      incidencias.where((i) => i.severidad == Severidad.aviso).toList();
  bool get valido => errores.isEmpty;
  bool tiene(String campo, String codigo) =>
      incidencias.any((i) => i.campo == campo && i.codigo == codigo);
}

bool _vacio(String? s) => (s ?? '').trim().isEmpty;

/// Valida la inscripción completa. `hoy` y `config` se inyectan (sin relojes ni estado global).
ResultadoValidacion validarInscripcion(
  DatosInscripcion d, {
  required DateTime hoy,
  ConfigInscripcion config = const ConfigInscripcion(),
}) {
  final out = <Incidencia>[];
  void err(String campo, String codigo) =>
      out.add(Incidencia(campo, codigo, Severidad.error));
  void aviso(String campo) =>
      out.add(Incidencia(campo, 'recomendable', Severidad.aviso));
  void oblig(String campo, String? v) {
    if (_vacio(v)) err(campo, 'obligatorio');
  }

  // Obligatorio si [cond], recomendable (aviso) si no.
  void obligSi(
    bool cond,
    String campo,
    bool vacio, {
    String codigo = 'condicional',
  }) {
    if (vacio) cond ? err(campo, codigo) : aviso(campo);
  }

  final a = d.alumno;
  final lic = d.licencia.tramitaLicencia;

  // ── Alumno ──
  oblig('alumno.nombre', a.nombre);
  oblig('alumno.apellidos', a.apellidos);
  if (a.fechaNacimiento == null) {
    err('alumno.fechaNacimiento', 'obligatorio');
  } else if (a.fechaNacimiento!.isAfter(hoy)) {
    err('alumno.fechaNacimiento', 'formato');
  }
  obligSi(
    lic,
    'alumno.documento',
    a.documentoTipo == null || _vacio(a.documentoNumero),
  );
  if (a.documentoTipo != null && !_vacio(a.documentoNumero)) {
    final ok = switch (a.documentoTipo!) {
      DocumentoTipo.dni =>
        RegExp(r'^\d').hasMatch(a.documentoNumero!.trim()) &&
            validarDniNie(a.documentoNumero!),
      DocumentoTipo.nie =>
        RegExp(r'^[XYZxyz]').hasMatch(a.documentoNumero!.trim()) &&
            validarDniNie(a.documentoNumero!),
      DocumentoTipo.pasaporte => validarPasaporte(a.documentoNumero!),
    };
    if (!ok) err('alumno.documento', 'formato');
  }
  if (lic && _vacio(a.nacionalidad)) {
    err('alumno.nacionalidad', 'condicional'); // opcional salvo licencia
  }
  obligSi(lic, 'alumno.direccion', _vacio(a.direccion));
  obligSi(lic, 'alumno.codigoPostal', _vacio(a.codigoPostal));
  obligSi(lic, 'alumno.localidad', _vacio(a.localidad));
  if (!_vacio(a.codigoPostal) && !validarCodigoPostal(a.codigoPostal!)) {
    err('alumno.codigoPostal', 'formato');
  }

  // ── Deportivos ──
  final p = d.deportivos;
  if (p.nivel == null) err('deportivos.nivel', 'obligatorio');
  if (p.experienciaAnios == null || _vacio(p.experienciaClub)) {
    aviso('deportivos.experienciaPrevia');
  }
  if (p.franjas.isEmpty) err('deportivos.franjas', 'obligatorio');
  if (p.modalidad == null) {
    err('deportivos.modalidad', 'obligatorio');
  } else if (p.modalidad == Modalidad.otra && _vacio(p.modalidadOtra)) {
    err('deportivos.modalidadOtra', 'condicional');
  }

  // ── Tutores ──
  if (d.tutores.isEmpty || d.tutores.length > 2) err('tutores', 'num_tutores');
  if (d.tutores.length == 1) aviso('tutores[1]'); // segundo tutor: recomendable
  if (d.tutores.where((t) => t.esFirmantePrincipal).length != 1) {
    err('tutores', 'firmante_principal');
  }
  final seFactura = d.pago.hayDatosFacturacion;
  for (var i = 0; i < d.tutores.length; i++) {
    final t = d.tutores[i];
    final c = 'tutores[$i]';
    oblig('$c.nombre', t.nombre);
    oblig('$c.apellidos', t.apellidos);
    if (_vacio(t.documentoNumero)) {
      err('$c.documentoNumero', 'obligatorio');
    } else if (!validarDocumento(t.documentoNumero!)) {
      err('$c.documentoNumero', 'formato');
    }
    if (t.relacion == null) err('$c.relacion', 'obligatorio');
    if (_vacio(t.telefonoMovil)) {
      err('$c.telefonoMovil', 'obligatorio');
    } else if (!validarTelefono(t.telefonoMovil!, soloMovil: true)) {
      err('$c.telefonoMovil', 'formato');
    }
    if (_vacio(t.telefonoAlternativo)) {
      aviso('$c.telefonoAlternativo');
    } else if (!validarTelefono(t.telefonoAlternativo!)) {
      err('$c.telefonoAlternativo', 'formato');
    }
    if (_vacio(t.email)) {
      err('$c.email', 'obligatorio');
    } else if (!validarEmail(t.email!)) {
      err('$c.email', 'formato');
    }
    if (seFactura && _vacio(t.direccion)) err('$c.direccion', 'condicional');
    // Las restricciones de recogida solo existen con custodia compartida.
    if (!_vacio(t.restriccionesRecogida) && !a.custodiaCompartida) {
      err('$c.restriccionesRecogida', 'condicional');
    }
  }

  // ── Personas autorizadas ──
  for (var i = 0; i < d.autorizados.length; i++) {
    final x = d.autorizados[i];
    final c = 'autorizados[$i]';
    oblig('$c.nombre', x.nombre);
    oblig('$c.apellidos', x.apellidos);
    oblig('$c.parentesco', x.parentesco);
    if (_vacio(x.telefono)) {
      err('$c.telefono', 'obligatorio');
    } else if (!validarTelefono(x.telefono!)) {
      err('$c.telefono', 'formato');
    }
    if (!_vacio(x.documentoNumero) && !validarDocumento(x.documentoNumero!)) {
      err('$c.documentoNumero', 'formato');
    }
  }

  // ── Salud y emergencia ──
  final s = d.salud;
  oblig('salud.emergenciaNombre', s.emergenciaNombre);
  oblig('salud.emergenciaParentesco', s.emergenciaParentesco);
  if (_vacio(s.emergenciaTelefono)) {
    err('salud.emergenciaTelefono', 'obligatorio');
  } else if (!validarTelefono(s.emergenciaTelefono!)) {
    err('salud.emergenciaTelefono', 'formato');
  }
  void lista(String campo, ListaSalud l) {
    if (l.ninguna && !_vacio(l.texto)) {
      err(
        campo,
        'condicional',
      ); // «ninguna» y descripción a la vez: incoherente
    } else if (!l.ninguna && _vacio(l.texto)) {
      err(campo, 'obligatorio');
    }
  }

  lista('salud.alergias', s.alergias);
  lista('salud.enfermedades', s.enfermedades);
  if (_vacio(s.medicacion)) aviso('salud.medicacion');
  if (_vacio(s.lesiones)) aviso('salud.lesiones');
  if (!s.tieneCertificadoMedico || s.certificadoFecha == null) {
    aviso('salud.certificadoMedico');
  }
  if (_vacio(s.tarjetaSanitariaOSeguro)) aviso('salud.tarjetaSanitariaOSeguro');
  if (!s.declaracionAptitud) aviso('salud.declaracionAptitud');

  // ── Pago ──
  final g = d.pago;
  if (g.periodicidad == null) err('pago.periodicidad', 'obligatorio');
  if (g.formaPago == null) {
    err('pago.formaPago', 'obligatorio');
  } else if (g.formaPago == FormaPago.domiciliacion) {
    oblig('pago.titularCuenta', g.titularCuenta);
    if (_vacio(g.iban)) {
      err('pago.iban', 'obligatorio');
    } else if (!validarIban(g.iban!)) {
      err('pago.iban', 'formato');
    }
    if (!g.mandatoSepaAceptado) err('pago.mandatoSepa', 'obligatorio');
  }

  // ── Licencia y seguro ──
  if (d.licencia.seguro == null) err('licencia.seguro', 'obligatorio');
  if (d.licencia.seguro == SeguroAccidentes.propio) {
    if (_vacio(d.licencia.aseguradora)) {
      err('licencia.aseguradora', 'condicional');
    }
    if (_vacio(d.licencia.poliza)) err('licencia.poliza', 'condicional');
  }

  // ── Consentimientos ──
  final c = d.consentimientos;
  for (final t in consentimientosObligatorios) {
    if (!c[t]) err('consentimientos.${t.name}', 'consentimiento');
  }
  if ((a.puedeIrseSolo || d.autorizados.isNotEmpty) &&
      !c[TipoConsentimiento.salidaRecogida]) {
    err('consentimientos.salidaRecogida', 'consentimiento');
  }
  if (config.exencionActiva && !c[TipoConsentimiento.exencionResponsabilidad]) {
    err('consentimientos.exencionResponsabilidad', 'consentimiento');
  }
  if (!c[TipoConsentimiento.atencionMedicaUrgencia]) {
    aviso('consentimientos.atencionMedicaUrgencia');
  }

  return ResultadoValidacion(out);
}

/// ¿Debe mostrarse el aviso informativo para mayores de 14 años? (El texto es un placeholder versionado.)
bool mostrarAvisoMayorDe14(DatosInscripcion d, DateTime hoy) =>
    d.alumno.fechaNacimiento != null &&
    requiereAvisoMayorDe14(d.alumno.fechaNacimiento!, hoy);
