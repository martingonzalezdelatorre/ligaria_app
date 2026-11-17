import 'package:flutter_test/flutter_test.dart';
import 'package:ligaria_inscripcion/ligaria_inscripcion.dart';

final hoy = DateTime(2026, 9, 1);

TutorDatos _tutor({bool principal = false}) => TutorDatos()
  ..nombre = 'Tutor'
  ..apellidos = 'Ficticio'
  ..documentoNumero = '12345678Z'
  ..relacion = RelacionTutor.madre
  ..telefonoMovil = '600000001'
  ..telefonoAlternativo = '910000000'
  ..email = 'tutor@ejemplo.test'
  ..esFirmantePrincipal = principal;

/// Inscripción completa y válida, sin ningún aviso, con datos ficticios.
DatosInscripcion valida() {
  final d = DatosInscripcion();
  d.alumno
    ..nombre = 'Alumno'
    ..apellidos = 'Ficticio'
    ..fechaNacimiento = DateTime(2015, 6, 15)
    ..documentoTipo = DocumentoTipo.dni
    ..documentoNumero = '12345678Z'
    ..direccion = 'Calle Ficticia 1'
    ..codigoPostal = '28001'
    ..localidad = 'Ciudad';
  d.deportivos
    ..nivel = Nivel.iniciacion
    ..experienciaAnios = 1
    ..experienciaClub = 'Club ficticio'
    ..modalidad = Modalidad.colectiva
    ..franjas = [const FranjaHoraria(2, Tramo.tarde)];
  d.tutores = [
    _tutor(principal: true),
    _tutor()..documentoNumero = 'X1234567L',
  ];
  d.salud
    ..emergenciaNombre = 'Contacto'
    ..emergenciaTelefono = '600000002'
    ..emergenciaParentesco = 'Abuela'
    ..alergias.ninguna = true
    ..enfermedades.ninguna = true
    ..medicacion = 'ninguna'
    ..lesiones = 'ninguna'
    ..tieneCertificadoMedico = true
    ..certificadoFecha = DateTime(2026, 8, 1)
    ..tarjetaSanitariaOSeguro = 'S-0001'
    ..declaracionAptitud = true;
  d.pago
    ..periodicidad = Periodicidad.mensual
    ..formaPago = FormaPago.transferencia;
  d.licencia.seguro = SeguroAccidentes.incluidoPorEscuela;
  for (final t in TipoConsentimiento.values) {
    d.consentimientos[t] = true;
  }
  return d;
}

ResultadoValidacion v(
  DatosInscripcion d, {
  ConfigInscripcion config = const ConfigInscripcion(),
}) => validarInscripcion(d, hoy: hoy, config: config);

void main() {
  pruebasJson();
  test('una inscripción completa es válida y sin avisos', () {
    final r = v(valida());
    expect(r.errores, isEmpty);
    expect(r.avisos, isEmpty);
  });

  group('obligatorios', () {
    test('inscripción vacía: bloquea', () {
      final r = v(DatosInscripcion());
      expect(r.valido, isFalse);
      for (final campo in [
        'alumno.nombre',
        'alumno.apellidos',
        'alumno.fechaNacimiento',
        'deportivos.nivel',
        'deportivos.franjas',
        'deportivos.modalidad',
        'salud.emergenciaNombre',
        'salud.emergenciaTelefono',
        'salud.emergenciaParentesco',
        'salud.alergias',
        'salud.enfermedades',
        'pago.periodicidad',
        'pago.formaPago',
        'licencia.seguro',
      ]) {
        expect(r.tiene(campo, 'obligatorio'), isTrue, reason: campo);
      }
      expect(r.tiene('tutores', 'num_tutores'), isTrue);
    });
    test('cada campo obligatorio del tutor', () {
      for (final f in [
        'nombre',
        'apellidos',
        'documentoNumero',
        'relacion',
        'telefonoMovil',
        'email',
      ]) {
        final d = valida();
        final t = d.tutores[0];
        switch (f) {
          case 'nombre':
            t.nombre = ' ';
          case 'apellidos':
            t.apellidos = null;
          case 'documentoNumero':
            t.documentoNumero = '';
          case 'relacion':
            t.relacion = null;
          case 'telefonoMovil':
            t.telefonoMovil = null;
          case 'email':
            t.email = '';
        }
        expect(v(d).tiene('tutores[0].$f', 'obligatorio'), isTrue, reason: f);
      }
    });
    test(
      'alergias y enfermedades: «ninguna» explícito o descripción, no ambas ni ninguna',
      () {
        final d = valida()..salud.alergias.ninguna = false;
        expect(v(d).tiene('salud.alergias', 'obligatorio'), isTrue);
        d.salud.alergias.texto = 'Frutos secos';
        expect(v(d).errores, isEmpty);
        d.salud.alergias.ninguna = true;
        expect(v(d).tiene('salud.alergias', 'condicional'), isTrue);
      },
    );
    test(
      'personas autorizadas: nombre, apellidos, teléfono y parentesco obligatorios',
      () {
        final d = valida()
          ..autorizados = [AutorizadoDatos()]
          ..consentimientos[TipoConsentimiento.salidaRecogida] = true;
        final r = v(d);
        for (final f in ['nombre', 'apellidos', 'telefono', 'parentesco']) {
          expect(
            r.tiene('autorizados[0].$f', 'obligatorio'),
            isTrue,
            reason: f,
          );
        }
      },
    );
  });

  group('recomendables: avisan pero no bloquean', () {
    test('vacíos solo generan avisos', () {
      final d = valida();
      d.tutores = [_tutor(principal: true)..telefonoAlternativo = null];
      d.deportivos
        ..experienciaAnios = null
        ..experienciaClub = null;
      d.salud
        ..medicacion = null
        ..lesiones = null
        ..tieneCertificadoMedico = false
        ..tarjetaSanitariaOSeguro = null
        ..declaracionAptitud = false;
      d.alumno
        ..documentoTipo = null
        ..documentoNumero = null
        ..direccion = null
        ..codigoPostal = null
        ..localidad = null;
      d.consentimientos[TipoConsentimiento.atencionMedicaUrgencia] = false;
      final r = v(d);
      expect(r.valido, isTrue);
      expect(r.avisos, isNotEmpty);
      for (final c in [
        'tutores[1]',
        'tutores[0].telefonoAlternativo',
        'salud.declaracionAptitud',
        'alumno.documento',
        'consentimientos.atencionMedicaUrgencia',
        'deportivos.experienciaPrevia',
      ]) {
        expect(r.tiene(c, 'recomendable'), isTrue, reason: c);
      }
    });
  });

  group('condicionales', () {
    test(
      'licencia federativa exige documento, nacionalidad y dirección (fecha de nacimiento ya es obligatoria)',
      () {
        final d = valida()
          ..licencia.tramitaLicencia = true
          ..alumno.documentoTipo = null
          ..alumno.documentoNumero = null
          ..alumno.nacionalidad = null
          ..alumno.direccion = null;
        final r = v(d);
        for (final c in [
          'alumno.documento',
          'alumno.nacionalidad',
          'alumno.direccion',
        ]) {
          expect(r.tiene(c, 'condicional'), isTrue, reason: c);
        }
        d.alumno
          ..documentoTipo = DocumentoTipo.dni
          ..documentoNumero = '12345678Z'
          ..nacionalidad = 'Española'
          ..direccion = 'Calle Ficticia 1';
        expect(v(d).errores, isEmpty);
      },
    );
    test('domiciliación exige titular, IBAN válido y mandato', () {
      final d = valida()..pago.formaPago = FormaPago.domiciliacion;
      var r = v(d);
      expect(r.tiene('pago.titularCuenta', 'obligatorio'), isTrue);
      expect(r.tiene('pago.iban', 'obligatorio'), isTrue);
      expect(r.tiene('pago.mandatoSepa', 'obligatorio'), isTrue);
      d.pago
        ..titularCuenta = 'Titular Ficticio'
        ..iban = 'ES92 2100 0418 4502 0005 1332'
        ..mandatoSepaAceptado = true;
      expect(v(d).tiene('pago.iban', 'formato'), isTrue);
      d.pago.iban = 'ES91 2100 0418 4502 0005 1332';
      r = v(d);
      expect(r.errores, isEmpty);
    });
    test('sin domiciliación no se exige IBAN', () {
      expect(v(valida()..pago.formaPago = FormaPago.tarjeta).errores, isEmpty);
    });
    test('seguro propio exige aseguradora y póliza', () {
      final d = valida()..licencia.seguro = SeguroAccidentes.propio;
      final r = v(d);
      expect(r.tiene('licencia.aseguradora', 'condicional'), isTrue);
      expect(r.tiene('licencia.poliza', 'condicional'), isTrue);
      d.licencia
        ..aseguradora = 'Aseguradora X'
        ..poliza = 'P-0001';
      expect(v(d).errores, isEmpty);
    });
    test(
      'custodia compartida: restricciones de recogida solo con custodia compartida',
      () {
        final d = valida();
        d.tutores[0].restriccionesRecogida = 'Texto ficticio';
        expect(
          v(d).tiene('tutores[0].restriccionesRecogida', 'condicional'),
          isTrue,
        );
        d.alumno.custodiaCompartida = true;
        expect(v(d).errores, isEmpty);
      },
    );
    test('modalidad «otra» exige texto', () {
      final d = valida()..deportivos.modalidad = Modalidad.otra;
      expect(v(d).tiene('deportivos.modalidadOtra', 'condicional'), isTrue);
      d.deportivos.modalidadOtra = 'Pádel';
      expect(v(d).errores, isEmpty);
    });
    test('dirección del tutor obligatoria si se factura', () {
      final d = valida()..pago.factRazonSocial = 'Empresa ficticia';
      expect(v(d).tiene('tutores[0].direccion', 'condicional'), isTrue);
    });
  });

  group('formatos', () {
    test('DNI con letra incorrecta, teléfono, email y CP', () {
      final d = valida();
      d.alumno
        ..documentoNumero = '12345678A'
        ..codigoPostal = '2800';
      d.tutores[0]
        ..documentoNumero = '12345678A'
        ..telefonoMovil = '123'
        ..telefonoAlternativo = '12'
        ..email = 'no-es-email';
      final r = v(d);
      for (final c in [
        'alumno.documento',
        'alumno.codigoPostal',
        'tutores[0].documentoNumero',
        'tutores[0].telefonoMovil',
        'tutores[0].telefonoAlternativo',
        'tutores[0].email',
      ]) {
        expect(r.tiene(c, 'formato'), isTrue, reason: c);
      }
    });
    test('el teléfono móvil del tutor no admite fijos', () {
      final d = valida()..tutores[0].telefonoMovil = '910000000';
      expect(v(d).tiene('tutores[0].telefonoMovil', 'formato'), isTrue);
    });
    test('fecha de nacimiento futura', () {
      final d = valida()..alumno.fechaNacimiento = DateTime(2030, 1, 1);
      expect(v(d).tiene('alumno.fechaNacimiento', 'formato'), isTrue);
    });
  });

  group('tutores', () {
    test('exactamente un firmante principal', () {
      final d = valida();
      d.tutores[1].esFirmantePrincipal = true;
      expect(v(d).tiene('tutores', 'firmante_principal'), isTrue);
      d.tutores[0].esFirmantePrincipal = false;
      d.tutores[1].esFirmantePrincipal = false;
      expect(v(d).tiene('tutores', 'firmante_principal'), isTrue);
      d.tutores[1].esFirmantePrincipal = true;
      expect(v(d).errores, isEmpty);
    });
    test(
      'el segundo tutor es opcional (solo aviso); 0 o 3 tutores bloquean',
      () {
        final d = valida()..tutores = [_tutor(principal: true)];
        final r = v(d);
        expect(r.valido, isTrue);
        expect(r.tiene('tutores[1]', 'recomendable'), isTrue);
        d.tutores = [];
        expect(v(d).tiene('tutores', 'num_tutores'), isTrue);
        d.tutores = [_tutor(principal: true), _tutor(), _tutor()];
        expect(v(d).tiene('tutores', 'num_tutores'), isTrue);
      },
    );
  });

  group('consentimientos', () {
    test('ninguna casilla viene premarcada', () {
      final c = ConsentimientosEstado.vacio();
      for (final t in TipoConsentimiento.values) {
        expect(c[t], isFalse, reason: t.name);
      }
      expect(
        DatosInscripcion().consentimientos[TipoConsentimiento.tratamientoDatos],
        isFalse,
      );
    });
    test('no se puede enviar sin los obligatorios', () {
      for (final t in consentimientosObligatorios) {
        final d = valida()..consentimientos[t] = false;
        expect(
          v(d).tiene('consentimientos.${t.name}', 'consentimiento'),
          isTrue,
          reason: t.name,
        );
        expect(v(d).valido, isFalse);
      }
    });
    test('los opcionales (imagen, comerciales) no bloquean', () {
      final d = valida();
      for (final t in [
        TipoConsentimiento.imagenWeb,
        TipoConsentimiento.imagenRedes,
        TipoConsentimiento.imagenCarteleria,
        TipoConsentimiento.comunicacionesComerciales,
      ]) {
        d.consentimientos[t] = false;
      }
      expect(v(d).errores, isEmpty);
    });
    test(
      'salida/recogida es obligatorio si el alumno se va solo o hay autorizados',
      () {
        var d = valida()
          ..alumno.puedeIrseSolo = true
          ..consentimientos[TipoConsentimiento.salidaRecogida] = false;
        expect(
          v(d).tiene('consentimientos.salidaRecogida', 'consentimiento'),
          isTrue,
        );
        d = valida()
          ..autorizados = [
            AutorizadoDatos()
              ..nombre = 'Autorizado'
              ..apellidos = 'Ficticio'
              ..telefono = '600000003'
              ..parentesco = 'Tío',
          ]
          ..consentimientos[TipoConsentimiento.salidaRecogida] = false;
        expect(
          v(d).tiene('consentimientos.salidaRecogida', 'consentimiento'),
          isTrue,
        );
        expect(
          v(
            valida()
              ..consentimientos[TipoConsentimiento.salidaRecogida] = false,
          ).errores,
          isEmpty,
        );
      },
    );
    test(
      'exención de responsabilidad: obligatoria solo si la escuela la activa',
      () {
        final d = valida()
          ..consentimientos[TipoConsentimiento.exencionResponsabilidad] = false;
        expect(v(d).errores, isEmpty);
        expect(
          v(
            d,
            config: const ConfigInscripcion(exencionActiva: true),
          ).tiene('consentimientos.exencionResponsabilidad', 'consentimiento'),
          isTrue,
        );
      },
    );
  });

  group('edad y aviso', () {
    test('aviso informativo para ≥14 años, justo en el cumpleaños', () {
      final d = valida()..alumno.fechaNacimiento = DateTime(2012, 9, 1);
      expect(mostrarAvisoMayorDe14(d, DateTime(2026, 8, 31)), isFalse);
      expect(mostrarAvisoMayorDe14(d, DateTime(2026, 9, 1)), isTrue);
      expect(mostrarAvisoMayorDe14(DatosInscripcion(), hoy), isFalse);
    });
  });

  test('las incidencias no contienen valores introducidos', () {
    final d = valida()
      ..tutores[0].email = 'secreto@ejemplo.test'
      ..tutores[0].documentoNumero = '12345678A';
    for (final i in v(d).incidencias) {
      expect(i.toString(), isNot(contains('secreto')));
      expect(i.toString(), isNot(contains('12345678')));
    }
  });
}

void pruebasJson() {
  group('JSON (formato de intercambio)', () {
    final versiones = {for (final t in TipoConsentimiento.values) t: 1};

    test('ida y vuelta conserva los datos y valida igual', () {
      final d = valida()
        ..pago.formaPago = FormaPago.domiciliacion
        ..pago.titularCuenta = 'Titular Ficticio'
        ..pago.iban = 'ES91 2100 0418 4502 0005 1332'
        ..pago.mandatoSepaAceptado = true
        ..pago.descuentos = {Descuento.familiaNumerosa}
        ..deportivos.mano = Mano.zurdo
        ..alumno.custodiaCompartida = true;
      d.tutores[0].restriccionesRecogida = 'Texto ficticio';
      final j = d.toJson(
        organizacionId: 'o',
        temporada: '2026-2027',
        versiones: versiones,
      );
      final r = datosInscripcionDesdeJson(j, versiones: versiones);
      expect(
        r.toJson(
          organizacionId: 'o',
          temporada: '2026-2027',
          versiones: versiones,
        ),
        j,
      );
      expect(validarInscripcion(r, hoy: hoy).errores, isEmpty);
      expect(j['pago']['forma_pago'], 'DOMICILIACION');
      expect(j['pago']['descuentos'], ['FAMILIA_NUMEROSA']);
      expect(j['deportivos']['mano_dominante'], 'ZURDO');
      expect(j['alumno']['fecha_nacimiento'], '2015-06-15');
    });

    test(
      'el IBAN solo viaja con domiciliación y el seguro propio solo con seguro propio',
      () {
        final d = valida()
          ..pago.iban = 'ES91 2100 0418 4502 0005 1332'
          ..licencia.aseguradora = 'X'
          ..licencia.poliza = 'P';
        final j = d.toJson(
          organizacionId: 'o',
          temporada: 't',
          versiones: versiones,
        );
        expect(j['pago']['iban'], isNull);
        expect(j['licencia']['aseguradora'], isNull);
      },
    );

    test(
      'un consentimiento solo se restaura si su texto sigue en la misma versión',
      () {
        final d = valida();
        final j = d.toJson(
          organizacionId: 'o',
          temporada: 't',
          versiones: versiones,
        );
        final igual = datosInscripcionDesdeJson(j, versiones: versiones);
        expect(
          igual.consentimientos[TipoConsentimiento.tratamientoDatos],
          isTrue,
        );
        final cambiado = datosInscripcionDesdeJson(
          j,
          versiones: {...versiones, TipoConsentimiento.tratamientoDatos: 2},
        );
        expect(
          cambiado.consentimientos[TipoConsentimiento.tratamientoDatos],
          isFalse,
        );
        expect(cambiado.consentimientos[TipoConsentimiento.datosSalud], isTrue);
      },
    );

    test(
      'solo se envían consentimientos con texto definido y fromJson tolera datos incompletos',
      () {
        final j = valida().toJson(
          organizacionId: 'o',
          temporada: 't',
          versiones: {TipoConsentimiento.tratamientoDatos: 1},
        );
        expect((j['consentimientos'] as List).length, 1);
        final vacio = datosInscripcionDesdeJson(<String, dynamic>{});
        expect(vacio.tutores, isEmpty);
        expect(vacio.consentimientos[TipoConsentimiento.datosSalud], isFalse);
      },
    );
  });
}
