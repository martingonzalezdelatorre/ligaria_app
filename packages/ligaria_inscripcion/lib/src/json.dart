import 'modelo.dart';

// Formato de intercambio con el servidor (Edge Functions `guardar-inscripcion` y `borrador-inscripcion`):
// snake_case y enums en MAYÚSCULAS_CON_GUIONES, igual que la base de datos. Nunca se guarda en el
// dispositivo (ni localStorage ni sessionStorage): solo viaja por HTTPS al servidor.

String _wire(Enum e) =>
    e.name.replaceAllMapped(RegExp(r'[A-Z]'), (m) => '_${m[0]}').toUpperCase();

T? _enumDe<T extends Enum>(List<T> valores, Object? v) {
  if (v is! String) return null;
  for (final e in valores) {
    if (_wire(e) == v) return e;
  }
  return null;
}

String? _fecha(DateTime? d) => d == null
    ? null
    : '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime? _parseFecha(Object? v) => v is String ? DateTime.tryParse(v) : null;

String? _s(Object? v) => v is String ? v : null;

extension DatosInscripcionJson on DatosInscripcion {
  /// [versiones]: versión vigente del texto legal de cada consentimiento. Solo se envían los consentimientos
  /// cuyo texto existe (la escuela debe haberlo definido); el servidor rechaza versiones inexistentes.
  Map<String, dynamic> toJson({
    required String organizacionId,
    required String temporada,
    String? jugadorId,
    String? borradorId,
    Map<TipoConsentimiento, int> versiones = const {},
  }) {
    Map<String, dynamic> lista(ListaSalud l) => {
      'ninguna': l.ninguna,
      'texto': l.texto,
    };
    return {
      'organizacion_id': organizacionId,
      'temporada': temporada,
      'jugador_id': jugadorId,
      'borrador_id': borradorId,
      'alumno': {
        'nombre': alumno.nombre,
        'apellidos': alumno.apellidos,
        'fecha_nacimiento': _fecha(alumno.fechaNacimiento),
        'sexo': alumno.sexo,
        'documento_tipo': alumno.documentoTipo == null
            ? null
            : _wire(alumno.documentoTipo!),
        'documento_numero': alumno.documentoNumero,
        'nacionalidad': alumno.nacionalidad,
        'direccion': alumno.direccion,
        'codigo_postal': alumno.codigoPostal,
        'localidad': alumno.localidad,
        'custodia_compartida': alumno.custodiaCompartida,
        'puede_irse_solo': alumno.puedeIrseSolo,
      },
      'deportivos': {
        'nivel': deportivos.nivel == null ? null : _wire(deportivos.nivel!),
        'experiencia_anios': deportivos.experienciaAnios,
        'experiencia_club': deportivos.experienciaClub,
        'objetivo': deportivos.objetivo == null
            ? null
            : _wire(deportivos.objetivo!),
        'mano_dominante': deportivos.mano == null
            ? null
            : _wire(deportivos.mano!),
        'modalidad': deportivos.modalidad == null
            ? null
            : _wire(deportivos.modalidad!),
        'modalidad_otra': deportivos.modalidadOtra,
        'preferencia_texto': deportivos.preferenciaTexto,
      },
      'franjas': [
        for (final f in deportivos.franjas)
          {'dia': f.dia, 'tramo': _wire(f.tramo)},
      ],
      'tutores': [
        for (final t in tutores)
          {
            'nombre': t.nombre,
            'apellidos': t.apellidos,
            'documento_numero': t.documentoNumero,
            'relacion': t.relacion == null ? null : _wire(t.relacion!),
            'telefono_movil': t.telefonoMovil,
            'telefono_alternativo': t.telefonoAlternativo,
            'email': t.email,
            'direccion': t.direccion,
            'es_firmante_principal': t.esFirmantePrincipal,
            'es_usuario_actual': t.esUsuarioActual,
            'restricciones_recogida': alumno.custodiaCompartida
                ? t.restriccionesRecogida
                : null,
          },
      ],
      'autorizados': [
        for (final x in autorizados)
          {
            'nombre': x.nombre,
            'apellidos': x.apellidos,
            'telefono': x.telefono,
            'parentesco': x.parentesco,
            'documento_numero': x.documentoNumero,
          },
      ],
      'salud': {
        'emergencia_nombre': salud.emergenciaNombre,
        'emergencia_telefono': salud.emergenciaTelefono,
        'emergencia_parentesco': salud.emergenciaParentesco,
        'alergias': lista(salud.alergias),
        'enfermedades': lista(salud.enfermedades),
        'medicacion': salud.medicacion,
        'lesiones': salud.lesiones,
        'tiene_certificado_medico': salud.tieneCertificadoMedico,
        'certificado_fecha': _fecha(salud.certificadoFecha),
        'tarjeta_sanitaria_o_seguro': salud.tarjetaSanitariaOSeguro,
        'declaracion_aptitud': salud.declaracionAptitud,
      },
      'pago': {
        'periodicidad': pago.periodicidad == null
            ? null
            : _wire(pago.periodicidad!),
        'forma_pago': pago.formaPago == null ? null : _wire(pago.formaPago!),
        'titular_cuenta': pago.titularCuenta,
        'iban': pago.formaPago == FormaPago.domiciliacion ? pago.iban : null,
        'mandato_sepa_aceptado': pago.mandatoSepaAceptado,
        'fact_razon_social': pago.factRazonSocial,
        'fact_nif': pago.factNif,
        'fact_direccion': pago.factDireccion,
        'descuentos': [for (final d in pago.descuentos) _wire(d)],
      },
      'licencia': {
        'tramita_licencia': licencia.tramitaLicencia,
        'seguro': licencia.seguro == null ? null : _wire(licencia.seguro!),
        'aseguradora': licencia.seguro == SeguroAccidentes.propio
            ? licencia.aseguradora
            : null,
        'poliza': licencia.seguro == SeguroAccidentes.propio
            ? licencia.poliza
            : null,
      },
      'consentimientos': [
        for (final e in versiones.entries)
          {
            'tipo': _wire(e.key),
            'aceptado': consentimientos[e.key],
            'texto_version': e.value,
          },
      ],
    };
  }
}

/// Reconstruye el estado de un borrador. Un consentimiento solo se restaura si la versión del texto con la
/// que se aceptó sigue siendo la vigente en [versiones]; si el texto cambió, hay que volver a aceptarlo.
DatosInscripcion datosInscripcionDesdeJson(
  Map<String, dynamic> j, {
  Map<TipoConsentimiento, int> versiones = const {},
}) {
  Map<String, dynamic> m(Object? v) =>
      v is Map ? v.cast<String, dynamic>() : <String, dynamic>{};
  final d = DatosInscripcion();
  final a = m(j['alumno']);
  d.alumno
    ..nombre = _s(a['nombre'])
    ..apellidos = _s(a['apellidos'])
    ..fechaNacimiento = _parseFecha(a['fecha_nacimiento'])
    ..sexo = _s(a['sexo'])
    ..documentoTipo = _enumDe(DocumentoTipo.values, a['documento_tipo'])
    ..documentoNumero = _s(a['documento_numero'])
    ..nacionalidad = _s(a['nacionalidad'])
    ..direccion = _s(a['direccion'])
    ..codigoPostal = _s(a['codigo_postal'])
    ..localidad = _s(a['localidad'])
    ..custodiaCompartida = a['custodia_compartida'] == true
    ..puedeIrseSolo = a['puede_irse_solo'] == true;
  final p = m(j['deportivos']);
  d.deportivos
    ..nivel = _enumDe(Nivel.values, p['nivel'])
    ..experienciaAnios = p['experiencia_anios'] is int
        ? p['experiencia_anios'] as int
        : null
    ..experienciaClub = _s(p['experiencia_club'])
    ..objetivo = _enumDe(Objetivo.values, p['objetivo'])
    ..mano = _enumDe(Mano.values, p['mano_dominante'])
    ..modalidad = _enumDe(Modalidad.values, p['modalidad'])
    ..modalidadOtra = _s(p['modalidad_otra'])
    ..preferenciaTexto = _s(p['preferencia_texto'])
    ..franjas = [
      for (final f in (j['franjas'] as List? ?? const []))
        if (f is Map &&
            f['dia'] is int &&
            _enumDe(Tramo.values, f['tramo']) != null)
          FranjaHoraria(f['dia'] as int, _enumDe(Tramo.values, f['tramo'])!),
    ];
  d.tutores = [
    for (final t in (j['tutores'] as List? ?? const []).whereType<Map>())
      TutorDatos()
        ..nombre = _s(t['nombre'])
        ..apellidos = _s(t['apellidos'])
        ..documentoNumero = _s(t['documento_numero'])
        ..relacion = _enumDe(RelacionTutor.values, t['relacion'])
        ..telefonoMovil = _s(t['telefono_movil'])
        ..telefonoAlternativo = _s(t['telefono_alternativo'])
        ..email = _s(t['email'])
        ..direccion = _s(t['direccion'])
        ..esFirmantePrincipal = t['es_firmante_principal'] == true
        ..esUsuarioActual = t['es_usuario_actual'] == true
        ..restriccionesRecogida = _s(t['restricciones_recogida']),
  ];
  d.autorizados = [
    for (final x in (j['autorizados'] as List? ?? const []).whereType<Map>())
      AutorizadoDatos()
        ..nombre = _s(x['nombre'])
        ..apellidos = _s(x['apellidos'])
        ..telefono = _s(x['telefono'])
        ..parentesco = _s(x['parentesco'])
        ..documentoNumero = _s(x['documento_numero']),
  ];
  final s = m(j['salud']);
  ListaSalud lista(Object? v) {
    final l = m(v);
    return ListaSalud()
      ..ninguna = l['ninguna'] == true
      ..texto = _s(l['texto']);
  }

  d.salud
    ..emergenciaNombre = _s(s['emergencia_nombre'])
    ..emergenciaTelefono = _s(s['emergencia_telefono'])
    ..emergenciaParentesco = _s(s['emergencia_parentesco'])
    ..alergias = lista(s['alergias'])
    ..enfermedades = lista(s['enfermedades'])
    ..medicacion = _s(s['medicacion'])
    ..lesiones = _s(s['lesiones'])
    ..tieneCertificadoMedico = s['tiene_certificado_medico'] == true
    ..certificadoFecha = _parseFecha(s['certificado_fecha'])
    ..tarjetaSanitariaOSeguro = _s(s['tarjeta_sanitaria_o_seguro'])
    ..declaracionAptitud = s['declaracion_aptitud'] == true;
  final g = m(j['pago']);
  d.pago
    ..periodicidad = _enumDe(Periodicidad.values, g['periodicidad'])
    ..formaPago = _enumDe(FormaPago.values, g['forma_pago'])
    ..titularCuenta = _s(g['titular_cuenta'])
    ..iban = _s(g['iban'])
    ..mandatoSepaAceptado = g['mandato_sepa_aceptado'] == true
    ..factRazonSocial = _s(g['fact_razon_social'])
    ..factNif = _s(g['fact_nif'])
    ..factDireccion = _s(g['fact_direccion'])
    ..descuentos = {
      for (final x in (g['descuentos'] as List? ?? const []))
        if (_enumDe(Descuento.values, x) != null) _enumDe(Descuento.values, x)!,
    };
  final l = m(j['licencia']);
  d.licencia
    ..tramitaLicencia = l['tramita_licencia'] == true
    ..seguro = _enumDe(SeguroAccidentes.values, l['seguro'])
    ..aseguradora = _s(l['aseguradora'])
    ..poliza = _s(l['poliza']);
  for (final c
      in (j['consentimientos'] as List? ?? const []).whereType<Map>()) {
    final tipo = _enumDe(TipoConsentimiento.values, c['tipo']);
    if (tipo != null &&
        c['aceptado'] == true &&
        versiones[tipo] == c['texto_version']) {
      d.consentimientos[tipo] = true;
    }
  }
  return d;
}
