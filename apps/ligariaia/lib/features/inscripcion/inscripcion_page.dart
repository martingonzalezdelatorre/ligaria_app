import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ligaria_inscripcion/ligaria_inscripcion.dart';
import '../../core/auth.dart';
import 'campos.dart';
import 'inscripcion_controlador.dart';
import 'inscripcion_repositorio.dart';

const _dias = ['Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo'];

/// Formulario multipaso de inscripción de un menor. Un paso por bloque, con validación y borrador en servidor.
class InscripcionPage extends ConsumerStatefulWidget {
  const InscripcionPage({super.key, required this.orgId, this.jugadorId, this.inscripcionId});
  final String orgId;
  final String? jugadorId, inscripcionId;
  @override
  ConsumerState<InscripcionPage> createState() => _InscripcionPageState();
}

class _InscripcionPageState extends ConsumerState<InscripcionPage> {
  late final InscripcionControlador c;

  @override
  void initState() {
    super.initState();
    final perts = ref.read(pertenenciasProvider).value ?? const <Pertenencia>[];
    final admin = perts.any((p) => p.rol == Rol.superadmin || (p.rol == Rol.adminEscuela && p.escuelaId == widget.orgId));
    c = InscripcionControlador(
      repo: ref.read(inscripcionRepositorioProvider),
      orgId: widget.orgId,
      jugadorId: widget.jugadorId,
      inscripcionId: widget.inscripcionId,
      esAdministracion: admin,
      emailUsuario: ref.read(authRepositoryProvider).email,
    )..iniciar();
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: c,
        builder: (context, _) {
          return Scaffold(
            appBar: AppBar(
              title: Text('${c.editando ? 'Editar inscripción' : 'Inscripción'} · temporada ${c.temporada}'),
              actions: [
                if (!c.cargando && !c.enviado)
                  TextButton.icon(
                    key: const Key('guardar-borrador'),
                    onPressed: c.guardandoBorrador ? null : () => c.guardarBorrador(),
                    icon: const Icon(Icons.save_outlined),
                    label: const Text('Guardar borrador'),
                  ),
              ],
            ),
            body: _cuerpo(context),
          );
        },
      );

  Widget _cuerpo(BuildContext context) {
    if (c.cargando) return const Center(child: CircularProgressIndicator());
    if (c.errorCarga == true) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('No se pudo cargar el formulario.'),
          TextButton(onPressed: c.iniciar, child: const Text('Reintentar')),
        ]),
      );
    }
    if (c.enviado) return _exito(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Column(children: [
          LinearProgressIndicator(value: (c.indice + 1) / c.total),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text('Paso ${c.indice + 1} de ${c.total} · ${c.paso.titulo}', style: Theme.of(context).textTheme.titleMedium),
            ),
          ),
          if (c.borradorRestaurado && c.indice == 0 || c.mensaje != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text(c.mensaje ?? 'Hemos recuperado tu borrador guardado.', key: const Key('aviso')),
            ),
          Expanded(
            child: ListView(
              key: ValueKey(c.paso),
              padding: const EdgeInsets.all(16),
              children: _pasoWidgets(context),
            ),
          ),
          _pie(),
        ]),
      ),
    );
  }

  Widget _pie() => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Row(children: [
            if (c.indice > 0) OutlinedButton(key: const Key('anterior'), onPressed: c.anterior, child: const Text('Anterior')),
            const Spacer(),
            if (c.paso != PasoInscripcion.revision)
              FilledButton(key: const Key('siguiente'), onPressed: c.siguiente, child: const Text('Siguiente'))
            else
              FilledButton(
                key: const Key('enviar'),
                onPressed: c.puedeEnviar ? c.enviar : null,
                child: c.enviando ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Firmar y enviar'),
              ),
          ]),
        ),
      );

  Widget _exito(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.check_circle_outline, size: 56),
            const SizedBox(height: 12),
            Text('Inscripción enviada', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            const Text('La escuela la revisará y la activará. Puedes volver al inicio.', textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(key: const Key('volver'), onPressed: () => context.go('/'), child: const Text('Volver al inicio')),
          ]),
        ),
      );

  List<Widget> _pasoWidgets(BuildContext context) => switch (c.paso) {
        PasoInscripcion.alumno => _alumno(),
        PasoInscripcion.deportivo => _deportivo(),
        PasoInscripcion.tutores => _tutores(),
        PasoInscripcion.autorizados => _autorizados(),
        PasoInscripcion.salud => _salud(),
        PasoInscripcion.pago => _pago(),
        PasoInscripcion.licencia => _licencia(),
        PasoInscripcion.consentimientos => _consentimientos(),
        PasoInscripcion.revision => _revision(context),
      };

  // ── Información de primera capa (texto versionado definido por la escuela; si falta, placeholder visible) ──
  Widget _primeraCapa() {
    final t = c.config.infoPrimeraCapa;
    return Card(
      key: const Key('primera-capa'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Información sobre protección de datos', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 4),
          Text(t?.contenido ??
              '[INFORMACIÓN DE PRIMERA CAPA PENDIENTE: responsable, finalidad, base legal, derechos y plazo de conservación. '
                  'La escuela debe publicar este texto para su revisión por un DPO o abogado.]'),
        ]),
      ),
    );
  }

  // ── 1. Alumno ──
  List<Widget> _alumno() {
    final a = c.datos.alumno;
    return [
      _primeraCapa(),
      const SizedBox(height: 12),
      CampoTexto(c: c, campo: 'alumno.nombre', etiqueta: 'Nombre', valor: a.nombre, alCambiar: (v) => a.nombre = v),
      CampoTexto(c: c, campo: 'alumno.apellidos', etiqueta: 'Apellidos', valor: a.apellidos, alCambiar: (v) => a.apellidos = v),
      CampoFecha(c: c, campo: 'alumno.fechaNacimiento', etiqueta: 'Fecha de nacimiento', valor: a.fechaNacimiento, alCambiar: (v) => a.fechaNacimiento = v),
      if (c.mostrarAviso14)
        Card(
          key: const Key('aviso-14'),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(c.config.aviso14?.contenido ??
                '[AVISO PARA MAYORES DE 14 AÑOS PENDIENTE: texto informativo definido por la escuela y revisado por un DPO o abogado. '
                    'Los consentimientos los sigue firmando el tutor.]'),
          ),
        ),
      CampoSelect<String>(
          c: c, campo: 'alumno.sexo', etiqueta: 'Sexo (opcional)', valor: a.sexo, opciones: const {'M': 'Masculino', 'F': 'Femenino', 'X': 'Otro'},
          alCambiar: (v) => a.sexo = v),
      CampoSelect<DocumentoTipo>(
          c: c, campo: 'alumno.documento', etiqueta: 'Tipo de documento', valor: a.documentoTipo,
          opciones: const {DocumentoTipo.dni: 'DNI', DocumentoTipo.nie: 'NIE', DocumentoTipo.pasaporte: 'Pasaporte'},
          alCambiar: (v) => a.documentoTipo = v),
      CampoTexto(c: c, campo: 'alumno.documentoNumero', etiqueta: 'Número de documento', valor: a.documentoNumero, alCambiar: (v) => a.documentoNumero = v),
      CampoTexto(c: c, campo: 'alumno.nacionalidad', etiqueta: 'Nacionalidad (obligatoria si se tramita licencia)', valor: a.nacionalidad, alCambiar: (v) => a.nacionalidad = v),
      CampoTexto(c: c, campo: 'alumno.direccion', etiqueta: 'Dirección', valor: a.direccion, alCambiar: (v) => a.direccion = v),
      CampoTexto(c: c, campo: 'alumno.codigoPostal', etiqueta: 'Código postal', valor: a.codigoPostal, teclado: TextInputType.number, alCambiar: (v) => a.codigoPostal = v),
      CampoTexto(c: c, campo: 'alumno.localidad', etiqueta: 'Localidad', valor: a.localidad, alCambiar: (v) => a.localidad = v),
      CampoCasilla(c: c, campo: 'alumno.custodiaCompartida', titulo: 'Custodia compartida', valor: a.custodiaCompartida, alCambiar: (v) => a.custodiaCompartida = v),
      CampoCasilla(
          c: c, campo: 'alumno.puedeIrseSolo', titulo: 'Puede irse solo al terminar', subtitulo: 'Requiere el consentimiento de salida y recogida.',
          valor: a.puedeIrseSolo, alCambiar: (v) => a.puedeIrseSolo = v),
    ];
  }

  // ── 2. Deportivo ──
  List<Widget> _deportivo() {
    final d = c.datos.deportivos;
    bool marcada(int dia, Tramo t) => d.franjas.any((f) => f.dia == dia && f.tramo == t);
    return [
      CampoSelect<Nivel>(
          c: c, campo: 'deportivos.nivel', etiqueta: 'Nivel', valor: d.nivel,
          opciones: const {Nivel.iniciacion: 'Iniciación', Nivel.intermedio: 'Intermedio', Nivel.avanzado: 'Avanzado', Nivel.competicion: 'Competición'},
          alCambiar: (v) => d.nivel = v),
      CampoTexto(
          c: c, campo: 'deportivos.experienciaPrevia', etiqueta: 'Años de experiencia previa', valor: d.experienciaAnios?.toString(),
          teclado: TextInputType.number, alCambiar: (v) => d.experienciaAnios = int.tryParse(v ?? '')),
      CampoTexto(c: c, campo: 'deportivos.experienciaClub', etiqueta: 'Club o escuela anterior', valor: d.experienciaClub, alCambiar: (v) => d.experienciaClub = v),
      CampoSelect<Objetivo>(
          c: c, campo: 'deportivos.objetivo', etiqueta: 'Objetivo (opcional)', valor: d.objetivo,
          opciones: const {Objetivo.ocio: 'Ocio', Objetivo.mejora: 'Mejora', Objetivo.competicion: 'Competición'}, alCambiar: (v) => d.objetivo = v),
      CampoSelect<Mano>(
          c: c, campo: 'deportivos.mano', etiqueta: 'Mano dominante (opcional)', valor: d.mano,
          opciones: const {Mano.diestro: 'Diestro', Mano.zurdo: 'Zurdo', Mano.ambidiestro: 'Ambidiestro'}, alCambiar: (v) => d.mano = v),
      CampoSelect<Modalidad>(
          c: c, campo: 'deportivos.modalidad', etiqueta: 'Modalidad', valor: d.modalidad,
          opciones: const {
            Modalidad.colectiva: 'Colectiva', Modalidad.individual: 'Individual', Modalidad.minitenis: 'Minitenis', Modalidad.otra: 'Otra',
          },
          alCambiar: (v) => d.modalidad = v),
      if (d.modalidad == Modalidad.otra)
        CampoTexto(c: c, campo: 'deportivos.modalidadOtra', etiqueta: 'Indica la modalidad', valor: d.modalidadOtra, alCambiar: (v) => d.modalidadOtra = v),
      const Seccion('Preferencia de días y horarios', nota: 'Marca al menos una franja.'),
      if (c.mensajeDe('deportivos.franjas') != null && c.esErrorDe('deportivos.franjas'))
        Text(c.mensajeDe('deportivos.franjas')!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
      for (var i = 0; i < 7; i++)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            SizedBox(width: 90, child: Text(_dias[i])),
            for (final t in Tramo.values)
              FilterChip(
                key: Key('franja-${i + 1}-${t.name}'),
                label: Text(switch (t) { Tramo.manana => 'Mañana', Tramo.mediodia => 'Mediodía', Tramo.tarde => 'Tarde' }),
                selected: marcada(i + 1, t),
                onSelected: (s) {
                  d.franjas.removeWhere((f) => f.dia == i + 1 && f.tramo == t);
                  if (s) d.franjas.add(FranjaHoraria(i + 1, t));
                  c.cambio();
                },
              ),
          ]),
        ),
      const SizedBox(height: 12),
      CampoTexto(c: c, campo: 'deportivos.preferenciaTexto', etiqueta: 'Comentarios sobre horarios (opcional)', valor: d.preferenciaTexto, lineas: 2, alCambiar: (v) => d.preferenciaTexto = v),
    ];
  }

  // ── 3. Tutores ──
  List<Widget> _tutores() {
    final ts = c.datos.tutores;
    final custodia = c.datos.alumno.custodiaCompartida;
    return [
      for (var i = 0; i < ts.length; i++) ...[
        Seccion(i == 0 ? 'Tutor 1' : 'Tutor 2 (recomendable)'),
        CampoTexto(c: c, campo: 'tutores[$i].nombre', etiqueta: 'Nombre', valor: ts[i].nombre, alCambiar: (v) => ts[i].nombre = v),
        CampoTexto(c: c, campo: 'tutores[$i].apellidos', etiqueta: 'Apellidos', valor: ts[i].apellidos, alCambiar: (v) => ts[i].apellidos = v),
        CampoTexto(c: c, campo: 'tutores[$i].documentoNumero', etiqueta: 'DNI / NIE / pasaporte', valor: ts[i].documentoNumero, alCambiar: (v) => ts[i].documentoNumero = v),
        CampoSelect<RelacionTutor>(
            c: c, campo: 'tutores[$i].relacion', etiqueta: 'Relación', valor: ts[i].relacion,
            opciones: const {RelacionTutor.padre: 'Padre', RelacionTutor.madre: 'Madre', RelacionTutor.tutor: 'Tutor/a legal'},
            alCambiar: (v) => ts[i].relacion = v),
        CampoTexto(c: c, campo: 'tutores[$i].telefonoMovil', etiqueta: 'Teléfono móvil', valor: ts[i].telefonoMovil, teclado: TextInputType.phone, alCambiar: (v) => ts[i].telefonoMovil = v),
        CampoTexto(c: c, campo: 'tutores[$i].telefonoAlternativo', etiqueta: 'Teléfono alternativo', valor: ts[i].telefonoAlternativo, teclado: TextInputType.phone, alCambiar: (v) => ts[i].telefonoAlternativo = v),
        CampoTexto(c: c, campo: 'tutores[$i].email', etiqueta: 'Correo electrónico', valor: ts[i].email, teclado: TextInputType.emailAddress, alCambiar: (v) => ts[i].email = v),
        CampoTexto(c: c, campo: 'tutores[$i].direccion', etiqueta: 'Dirección (obligatoria si se factura)', valor: ts[i].direccion, alCambiar: (v) => ts[i].direccion = v),
        if (custodia)
          CampoTexto(
              c: c, campo: 'tutores[$i].restriccionesRecogida', etiqueta: 'Restricciones de recogida (custodia compartida)',
              valor: ts[i].restriccionesRecogida, lineas: 2, alCambiar: (v) => ts[i].restriccionesRecogida = v),
        if (ts.length > 1)
          RadioGroup<int>(
            groupValue: ts.indexWhere((t) => t.esFirmantePrincipal),
            onChanged: (v) {
              for (var k = 0; k < ts.length; k++) {
                ts[k].esFirmantePrincipal = k == v;
              }
              c.cambio();
            },
            child: RadioListTile<int>(key: Key('principal-$i'), contentPadding: EdgeInsets.zero, title: const Text('Firmante principal'), value: i),
          ),
      ],
      if (c.mensajeDe('tutores') != null && c.esErrorDe('tutores'))
        Text(c.mensajeDe('tutores')!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
      if (ts.length < 2)
        TextButton.icon(
          key: const Key('anadir-tutor'),
          onPressed: () {
            ts.add(TutorDatos());
            c.cambio();
          },
          icon: const Icon(Icons.person_add_alt),
          label: const Text('Añadir segundo tutor'),
        )
      else
        TextButton.icon(
          key: const Key('quitar-tutor'),
          onPressed: () {
            ts.removeLast();
            if (ts.every((t) => !t.esFirmantePrincipal)) ts.first.esFirmantePrincipal = true;
            c.cambio();
          },
          icon: const Icon(Icons.person_remove_outlined),
          label: const Text('Quitar segundo tutor'),
        ),
    ];
  }

  // ── 4. Personas autorizadas ──
  List<Widget> _autorizados() {
    final xs = c.datos.autorizados;
    return [
      const Seccion('Personas autorizadas a recoger al alumno', nota: 'Opcional. Son datos de terceros: pide solo lo necesario.'),
      for (var i = 0; i < xs.length; i++) ...[
        Row(children: [
          Expanded(child: Text('Persona ${i + 1}', style: Theme.of(context).textTheme.titleSmall)),
          IconButton(
            key: Key('quitar-autorizado-$i'),
            tooltip: 'Quitar',
            icon: const Icon(Icons.delete_outline),
            onPressed: () {
              xs.removeAt(i);
              c.cambio();
            },
          ),
        ]),
        CampoTexto(c: c, campo: 'autorizados[$i].nombre', etiqueta: 'Nombre', valor: xs[i].nombre, alCambiar: (v) => xs[i].nombre = v),
        CampoTexto(c: c, campo: 'autorizados[$i].apellidos', etiqueta: 'Apellidos', valor: xs[i].apellidos, alCambiar: (v) => xs[i].apellidos = v),
        CampoTexto(c: c, campo: 'autorizados[$i].telefono', etiqueta: 'Teléfono', valor: xs[i].telefono, teclado: TextInputType.phone, alCambiar: (v) => xs[i].telefono = v),
        CampoTexto(c: c, campo: 'autorizados[$i].parentesco', etiqueta: 'Parentesco', valor: xs[i].parentesco, alCambiar: (v) => xs[i].parentesco = v),
        CampoTexto(c: c, campo: 'autorizados[$i].documentoNumero', etiqueta: 'Documento (opcional)', valor: xs[i].documentoNumero, alCambiar: (v) => xs[i].documentoNumero = v),
      ],
      TextButton.icon(
        key: const Key('anadir-autorizado'),
        onPressed: () {
          xs.add(AutorizadoDatos());
          c.cambio();
        },
        icon: const Icon(Icons.add),
        label: const Text('Añadir persona autorizada'),
      ),
    ];
  }

  // ── 5. Salud y emergencia ──
  Widget _lista(String campo, String etiqueta, ListaSalud l) {
    final m = c.mensajeDe(campo);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      CampoCasilla(
          c: c, campo: '$campo.ninguna', titulo: '$etiqueta: ninguna', valor: l.ninguna,
          alCambiar: (v) {
            l.ninguna = v;
            if (v) l.texto = null;
          }),
      if (!l.ninguna)
        CampoTexto(c: c, campo: campo, etiqueta: '$etiqueta (descríbelas)', valor: l.texto, lineas: 2, alCambiar: (v) => l.texto = v)
      else if (m != null)
        Text(m, style: TextStyle(color: Theme.of(context).colorScheme.error)),
    ]);
  }

  List<Widget> _salud() {
    final s = c.datos.salud;
    return [
      const Seccion('Estos datos son de salud', nota: 'Se guardan cifrados y solo accede el personal autorizado.'),
      CampoTexto(c: c, campo: 'salud.emergenciaNombre', etiqueta: 'Contacto de emergencia: nombre', valor: s.emergenciaNombre, alCambiar: (v) => s.emergenciaNombre = v),
      CampoTexto(c: c, campo: 'salud.emergenciaTelefono', etiqueta: 'Contacto de emergencia: teléfono', valor: s.emergenciaTelefono, teclado: TextInputType.phone, alCambiar: (v) => s.emergenciaTelefono = v),
      CampoTexto(c: c, campo: 'salud.emergenciaParentesco', etiqueta: 'Contacto de emergencia: parentesco', valor: s.emergenciaParentesco, alCambiar: (v) => s.emergenciaParentesco = v),
      _lista('salud.alergias', 'Alergias', s.alergias),
      _lista('salud.enfermedades', 'Enfermedades relevantes (asma, diabetes, epilepsia, cardiopatías…)', s.enfermedades),
      CampoTexto(c: c, campo: 'salud.medicacion', etiqueta: 'Medicación habitual y pauta', valor: s.medicacion, lineas: 2, alCambiar: (v) => s.medicacion = v),
      CampoTexto(c: c, campo: 'salud.lesiones', etiqueta: 'Lesiones previas o limitaciones', valor: s.lesiones, lineas: 2, alCambiar: (v) => s.lesiones = v),
      CampoCasilla(
          c: c, campo: 'salud.certificadoMedico', titulo: 'Dispongo de certificado médico', subtitulo: 'El archivo se podrá adjuntar cuando esté habilitada la subida.',
          valor: s.tieneCertificadoMedico, alCambiar: (v) => s.tieneCertificadoMedico = v),
      if (s.tieneCertificadoMedico)
        CampoFecha(c: c, campo: 'salud.certificadoFecha', etiqueta: 'Fecha del certificado', valor: s.certificadoFecha, alCambiar: (v) => s.certificadoFecha = v),
      CampoTexto(c: c, campo: 'salud.tarjetaSanitariaOSeguro', etiqueta: 'Tarjeta sanitaria o seguro médico', valor: s.tarjetaSanitariaOSeguro, alCambiar: (v) => s.tarjetaSanitariaOSeguro = v),
      CampoCasilla(
          c: c, campo: 'salud.declaracionAptitud', titulo: 'Declaro que el alumno está apto para la práctica deportiva (muy recomendable)',
          valor: s.declaracionAptitud, alCambiar: (v) => s.declaracionAptitud = v),
    ];
  }

  // ── 6. Pago ──
  List<Widget> _pago() {
    final p = c.datos.pago;
    return [
      CampoSelect<Periodicidad>(
          c: c, campo: 'pago.periodicidad', etiqueta: 'Periodicidad', valor: p.periodicidad,
          opciones: const {Periodicidad.mensual: 'Mensual', Periodicidad.trimestral: 'Trimestral', Periodicidad.anual: 'Anual'},
          alCambiar: (v) => p.periodicidad = v),
      CampoSelect<FormaPago>(
          c: c, campo: 'pago.formaPago', etiqueta: 'Forma de pago', valor: p.formaPago,
          opciones: const {
            FormaPago.domiciliacion: 'Domiciliación bancaria', FormaPago.tarjeta: 'Tarjeta', FormaPago.transferencia: 'Transferencia', FormaPago.efectivo: 'Efectivo',
          },
          alCambiar: (v) => p.formaPago = v),
      if (p.formaPago == FormaPago.domiciliacion) ...[
        CampoTexto(c: c, campo: 'pago.titularCuenta', etiqueta: 'Titular de la cuenta', valor: p.titularCuenta, alCambiar: (v) => p.titularCuenta = v),
        CampoTexto(c: c, campo: 'pago.iban', etiqueta: 'IBAN', valor: p.iban, alCambiar: (v) => p.iban = v, ayuda: 'Se guarda cifrado.'),
        CampoCasilla(
            c: c, campo: 'pago.mandatoSepa', titulo: 'Acepto el mandato de domiciliación SEPA', valor: p.mandatoSepaAceptado, alCambiar: (v) => p.mandatoSepaAceptado = v),
      ],
      if (p.formaPago == FormaPago.tarjeta)
        const Padding(
          padding: EdgeInsets.only(bottom: 12),
          child: Text('Aquí solo se registra la forma de pago elegida. No se guardan datos de tarjeta; el cobro se gestionará aparte.'),
        ),
      ExpansionTile(
        title: const Text('Datos de facturación (opcional)'),
        childrenPadding: const EdgeInsets.only(top: 8),
        children: [
          CampoTexto(c: c, campo: 'pago.factRazonSocial', etiqueta: 'Razón social', valor: p.factRazonSocial, alCambiar: (v) => p.factRazonSocial = v),
          CampoTexto(c: c, campo: 'pago.factNif', etiqueta: 'NIF', valor: p.factNif, alCambiar: (v) => p.factNif = v),
          CampoTexto(c: c, campo: 'pago.factDireccion', etiqueta: 'Dirección fiscal', valor: p.factDireccion, alCambiar: (v) => p.factDireccion = v),
        ],
      ),
      const Seccion('Descuentos (opcional)'),
      Wrap(spacing: 8, children: [
        for (final e in const {Descuento.hermanos: 'Hermanos', Descuento.familiaNumerosa: 'Familia numerosa', Descuento.socio: 'Socio'}.entries)
          FilterChip(
            key: Key('descuento-${e.key.name}'),
            label: Text(e.value),
            selected: p.descuentos.contains(e.key),
            onSelected: (s) {
              s ? p.descuentos.add(e.key) : p.descuentos.remove(e.key);
              c.cambio();
            },
          ),
      ]),
    ];
  }

  // ── 7. Licencia y seguro ──
  List<Widget> _licencia() {
    final l = c.datos.licencia;
    return [
      CampoCasilla(
          c: c, campo: 'licencia.tramita', titulo: 'Se tramita licencia federativa',
          subtitulo: 'Exige documento, fecha de nacimiento, dirección y nacionalidad del alumno.', valor: l.tramitaLicencia, alCambiar: (v) => l.tramitaLicencia = v),
      CampoSelect<SeguroAccidentes>(
          c: c, campo: 'licencia.seguro', etiqueta: 'Seguro de accidentes', valor: l.seguro,
          opciones: const {SeguroAccidentes.incluidoPorEscuela: 'Incluido por la escuela', SeguroAccidentes.propio: 'Seguro propio'},
          alCambiar: (v) => l.seguro = v),
      if (l.seguro == SeguroAccidentes.propio) ...[
        CampoTexto(c: c, campo: 'licencia.aseguradora', etiqueta: 'Aseguradora', valor: l.aseguradora, alCambiar: (v) => l.aseguradora = v),
        CampoTexto(c: c, campo: 'licencia.poliza', etiqueta: 'Número de póliza', valor: l.poliza, alCambiar: (v) => l.poliza = v),
      ],
    ];
  }

  // ── 8. Consentimientos (nunca premarcados; cada uno con su texto versionado) ──
  Widget _consentimiento(TipoConsentimiento t, String titulo, {String? nota}) {
    final texto = c.config.texto(t);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      CampoCasilla(
        c: c,
        campo: 'consentimientos.${t.name}',
        titulo: titulo,
        subtitulo: texto?.contenido ?? '[TEXTO PENDIENTE: la escuela debe publicar este texto legal]',
        valor: c.datos.consentimientos[t],
        habilitada: texto != null,
        alCambiar: (v) => c.datos.consentimientos[t] = v,
      ),
      if (nota != null) Padding(padding: const EdgeInsets.only(left: 4, bottom: 8), child: Text(nota, style: Theme.of(context).textTheme.bodySmall)),
    ]);
  }

  List<Widget> _consentimientos() {
    final cons = c.datos;
    return [
      _primeraCapa(),
      const SizedBox(height: 8),
      _consentimiento(TipoConsentimiento.tratamientoDatos, 'Tratamiento de datos personales (obligatorio)'),
      _consentimiento(TipoConsentimiento.datosSalud, 'Tratamiento de datos de salud (obligatorio)'),
      _consentimiento(TipoConsentimiento.reglamentoCondiciones, 'Reglamento y condiciones (obligatorio)'),
      _consentimiento(TipoConsentimiento.atencionMedicaUrgencia, 'Atención médica de urgencia (recomendable)'),
      _consentimiento(TipoConsentimiento.salidaRecogida,
          'Salida y recogida${cons.alumno.puedeIrseSolo || cons.autorizados.isNotEmpty ? ' (obligatorio en tu caso)' : ''}'),
      const Seccion('Autorización de imagen (opcional, cada opción por separado)'),
      _consentimiento(TipoConsentimiento.imagenWeb, 'Imagen en la web'),
      _consentimiento(TipoConsentimiento.imagenRedes, 'Imagen en redes sociales'),
      _consentimiento(TipoConsentimiento.imagenCarteleria, 'Imagen en cartelería'),
      _consentimiento(TipoConsentimiento.comunicacionesComerciales, 'Comunicaciones comerciales (opcional)'),
      if (c.config.exencionActiva) _consentimiento(TipoConsentimiento.exencionResponsabilidad, 'Exención de responsabilidad (obligatorio)'),
    ];
  }

  // ── 9. Revisión y firma ──
  List<Widget> _revision(BuildContext context) {
    final v = c.validacion;
    final firmante = c.datos.tutores.where((t) => t.esFirmantePrincipal).firstOrNull;
    final nombreFirmante = [firmante?.nombre, firmante?.apellidos].where((x) => (x ?? '').isNotEmpty).join(' ');
    final errores = v.errores;
    return [
      Text('Alumno: ${[c.datos.alumno.nombre, c.datos.alumno.apellidos].where((x) => (x ?? '').isNotEmpty).join(' ')}'),
      Text('Temporada: ${c.temporada}'),
      const SizedBox(height: 12),
      if (c.textosFaltantes.isNotEmpty)
        Card(
          key: const Key('textos-faltantes'),
          child: const Padding(
            padding: EdgeInsets.all(12),
            child: Text('La escuela aún no ha publicado todos los textos legales necesarios, así que no se puede enviar la inscripción todavía.'),
          ),
        ),
      if (errores.isEmpty)
        const Text('Todos los datos obligatorios están completos.', key: Key('sin-errores'))
      else ...[
        Text('Faltan ${errores.length} dato(s) por completar o corregir:', style: Theme.of(context).textTheme.titleSmall),
        for (final p in PasoInscripcion.values.where((p) => c.erroresDe(p).isNotEmpty))
          ListTile(
            key: Key('ir-${p.name}'),
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.error_outline),
            title: Text(p.titulo),
            subtitle: Text('${c.erroresDe(p).length} campo(s)'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => c.irA(p),
          ),
      ],
      if (v.avisos.isNotEmpty) Text('${v.avisos.length} campo(s) recomendables sin rellenar (no bloquean el envío).'),
      const SizedBox(height: 12),
      CheckboxListTile(
        key: const Key('firma'),
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        value: c.firmaConfirmada,
        onChanged: (x) {
          c.firmaConfirmada = x ?? false;
          c.cambio();
        },
        title: Text('Firmo esta inscripción${nombreFirmante.isEmpty ? '' : ' como $nombreFirmante'} y confirmo que los datos son correctos'),
        subtitle: const Text('Se registrará tu usuario, la fecha y la hora.'),
      ),
    ];
  }
}
