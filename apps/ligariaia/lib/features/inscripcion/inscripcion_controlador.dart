import 'package:flutter/foundation.dart';
import 'package:ligaria_inscripcion/ligaria_inscripcion.dart';
import 'inscripcion_repositorio.dart';

/// Pasos del formulario, en orden. `prefijos` son los campos de validación que pertenecen a cada paso.
enum PasoInscripcion {
  alumno('Alumno', ['alumno.']),
  deportivo('Datos deportivos', ['deportivos.']),
  tutores('Tutores', ['tutores']),
  autorizados('Recogida', ['autorizados']),
  salud('Salud y emergencia', ['salud.']),
  pago('Pago', ['pago.']),
  licencia('Licencia y seguro', ['licencia.']),
  consentimientos('Consentimientos', ['consentimientos.']),
  revision('Revisión y firma', <String>[]);

  const PasoInscripcion(this.titulo, this.prefijos);
  final String titulo;
  final List<String> prefijos;
  bool posee(String campo) => prefijos.any(campo.startsWith);
}

/// Temporada que empieza en septiembre: de julio en adelante es «año-año+1».
String temporadaActual(DateTime hoy) {
  final a = hoy.month >= 7 ? hoy.year : hoy.year - 1;
  return '$a-${a + 1}';
}

String textoIncidencia(String codigo) => switch (codigo) {
      'obligatorio' => 'Obligatorio',
      'formato' => 'Formato no válido',
      'condicional' => 'Obligatorio en este caso',
      'recomendable' => 'Recomendado',
      'consentimiento' => 'Necesitamos que lo aceptes para enviar la inscripción',
      'firmante_principal' => 'Marca exactamente un firmante principal',
      'num_tutores' => 'Indica 1 o 2 tutores',
      _ => 'Revisa este campo',
    };

String mensajeErrorEnvio(String? codigo) => switch (codigo) {
      'SIN_PERMISO' => 'No tienes permiso para inscribir a este alumno.',
      'INSCRIPCION_EN_BAJA' => 'La inscripción está dada de baja; contacta con la escuela.',
      'TUTOR_EXISTENTE' => 'Uno de los tutores ya está registrado en la escuela. Pide a la administración que lo enlace.',
      'TEXTO_NO_VIGENTE' => 'La escuela aún no ha publicado los textos legales. Inténtalo más tarde.',
      'CONSENTIMIENTO_OBLIGATORIO' => 'Faltan consentimientos obligatorios.',
      'VALIDACION' => 'Hay campos por corregir.',
      _ => 'No se pudo enviar la inscripción. Inténtalo de nuevo.',
    };

/// Estado y lógica del formulario multipaso. Los datos viven solo en memoria y en el servidor (borrador cifrado):
/// nunca en localStorage/sessionStorage. El borrador se guarda al cambiar de paso o al pulsar «Guardar borrador».
class InscripcionControlador extends ChangeNotifier {
  InscripcionControlador({
    required this.repo,
    required this.orgId,
    this.jugadorId,
    this.inscripcionId,
    required this.esAdministracion,
    this.emailUsuario,
    DateTime Function()? ahora,
  }) : _ahora = ahora ?? DateTime.now;

  final InscripcionRepositorio repo;
  final String orgId;
  final String? inscripcionId; // al editar una inscripción existente
  String? jugadorId;
  final bool esAdministracion;
  final String? emailUsuario;
  final DateTime Function() _ahora;

  DatosInscripcion datos = DatosInscripcion();
  ConfigFormulario config = const ConfigFormulario();
  PasoInscripcion paso = PasoInscripcion.alumno;
  bool cargando = true;
  bool? errorCarga;
  bool guardandoBorrador = false;
  bool enviando = false;
  bool enviado = false;
  bool firmaConfirmada = false;
  bool borradorRestaurado = false;
  bool editando = false;
  DateTime? borradorExpira;
  String? mensaje; // aviso para el usuario (sin datos personales)
  final Set<PasoInscripcion> _intentados = {};

  DateTime get hoy => _ahora();
  String? _temporadaGuardada; // al editar, la temporada de la inscripción existente
  String get temporada => _temporadaGuardada ?? temporadaActual(hoy);

  Future<void> iniciar() async {
    cargando = true;
    errorCarga = null;
    notifyListeners();
    try {
      config = await repo.configuracion(orgId);
      InscripcionCargada? existente;
      if (inscripcionId != null) {
        existente = await repo.cargarInscripcion(inscripcionId!);
        jugadorId = existente.datos['jugador_id'] as String?;
        datos = datosInscripcionDesdeJson(existente.datos, versiones: config.versiones);
        editando = true;
        _temporadaGuardada = existente.datos['temporada'] as String?;
      }
      final b = await repo.obtenerBorrador(orgId, jugadorId); // un borrador posterior prevalece sobre lo guardado
      if (b != null) {
        datos = datosInscripcionDesdeJson(b.datos, versiones: config.versiones);
        paso = PasoInscripcion.values[(b.paso - 1).clamp(0, PasoInscripcion.values.length - 1)];
        borradorRestaurado = true;
        borradorExpira = b.expiraEn;
      }
      _prepararTutorInicial();
    } catch (_) {
      errorCarga = true; // sin detalles técnicos ni datos
    }
    cargando = false;
    notifyListeners();
  }

  /// El primer tutor es quien rellena (salvo que lo haga la administración): queda como firmante principal.
  void _prepararTutorInicial() {
    if (datos.tutores.isNotEmpty) return;
    datos.tutores.add(TutorDatos()
      ..esFirmantePrincipal = true
      ..esUsuarioActual = !esAdministracion
      ..email = esAdministracion ? null : emailUsuario);
  }

  // ── Navegación ──
  int get indice => paso.index;
  int get total => PasoInscripcion.values.length;

  void cambio() => notifyListeners();

  Future<void> irA(PasoInscripcion p) async {
    _intentados.add(paso);
    await guardarBorrador(silencioso: true);
    paso = p;
    notifyListeners();
  }

  Future<void> siguiente() async {
    if (indice < total - 1) await irA(PasoInscripcion.values[indice + 1]);
  }

  Future<void> anterior() async {
    if (indice > 0) await irA(PasoInscripcion.values[indice - 1]);
  }

  // ── Validación ──
  ResultadoValidacion get validacion =>
      validarInscripcion(datos, hoy: hoy, config: ConfigInscripcion(exencionActiva: config.exencionActiva));

  /// Texto de error/aviso para un campo. Los errores solo se muestran tras intentar avanzar desde su paso.
  String? mensajeDe(String campo) {
    final i = validacion.incidencias.where((x) => x.campo == campo).toList();
    if (i.isEmpty) return null;
    final e = i.where((x) => x.severidad == Severidad.error);
    if (e.isNotEmpty) return _intentados.contains(paso) || paso == PasoInscripcion.revision ? textoIncidencia(e.first.codigo) : null;
    return textoIncidencia(i.first.codigo); // aviso (recomendable): siempre visible, no bloquea
  }

  bool esErrorDe(String campo) => validacion.errores.any((x) => x.campo == campo);

  List<Incidencia> erroresDe(PasoInscripcion p) => validacion.errores.where((e) => p.posee(e.campo)).toList();

  PasoInscripcion? pasoDe(String campo) {
    for (final p in PasoInscripcion.values) {
      if (p.posee(campo)) return p;
    }
    return null;
  }

  // ── Textos legales ──
  /// Consentimientos obligatorios en este caso cuyo texto la escuela aún no ha definido.
  List<TipoConsentimiento> get textosFaltantes {
    final necesarios = <TipoConsentimiento>{
      ...consentimientosObligatorios,
      if (datos.alumno.puedeIrseSolo || datos.autorizados.isNotEmpty) TipoConsentimiento.salidaRecogida,
      if (config.exencionActiva) TipoConsentimiento.exencionResponsabilidad,
    };
    return [for (final t in necesarios) if (config.texto(t) == null) t];
  }

  bool get mostrarAviso14 => mostrarAvisoMayorDe14(datos, hoy);

  Map<String, dynamic> payload() => datos.toJson(
        organizacionId: orgId,
        temporada: temporada,
        jugadorId: jugadorId,
        versiones: config.versiones,
      );

  // ── Borrador y envío ──
  Future<void> guardarBorrador({bool silencioso = false}) async {
    if (enviado || cargando) return;
    guardandoBorrador = true;
    if (!silencioso) notifyListeners();
    try {
      await repo.guardarBorrador(orgId, jugadorId, indice + 1, payload());
      if (!silencioso) mensaje = 'Borrador guardado en el servidor.';
    } catch (_) {
      mensaje = 'No se pudo guardar el borrador.';
    }
    guardandoBorrador = false;
    notifyListeners();
  }

  bool get puedeEnviar => validacion.valido && textosFaltantes.isEmpty && firmaConfirmada && !enviando;

  Future<bool> enviar() async {
    if (!puedeEnviar) return false;
    enviando = true;
    mensaje = null;
    notifyListeners();
    final r = await repo.enviar(payload());
    enviando = false;
    if (r.ok) {
      enviado = true;
      try {
        await repo.borrarBorrador(orgId, jugadorId);
      } catch (_) {/* el borrador caducará solo */}
      notifyListeners();
      return true;
    }
    mensaje = mensajeErrorEnvio(r.codigo);
    notifyListeners();
    return false;
  }
}
