import 'package:flutter/material.dart';
import '../../../core/l10n/textos.dart';
import '../../../core/theme/paleta.dart';
import '../../../core/utils/formato.dart';
import '../../../core/widgets/ancho.dart';
import '../../../core/widgets/pistas.dart';
import '../../community/application/scope.dart';
import '../../community/domain/modelos.dart';
import '../../community/presentation/acciones.dart';
import '../../community/presentation/jugador_ancho.dart';

/// Detalle de partido: la pista con cada uno en su sitio y, al lado, el
/// resumen con el precio y la acción.
class DetalleAncho extends StatelessWidget {
  const DetalleAncho({
    super.key,
    required this.partido,
    required this.dentro,
    required this.trabajando,
    required this.bloqueo,
    required this.onUnirse,
    required this.onSalir,
    required this.onAvisarme,
  });
  final Partido partido;
  final bool dentro, trabajando;

  /// Motivo por el que el jugador no puede apuntarse.
  final String? bloqueo;
  final VoidCallback onUnirse, onSalir, onAvisarme;

  @override
  Widget build(BuildContext context) {
    final p = partido;
    final s = context.comunidad;
    final jugadores = s.jugadoresDe(p);
    final puede = !dentro && !p.cancelado && bloqueo == null;

    final pista = PistaCenital(
      partido: p,
      jugadores: jugadores,
      alto: Ancho.estrecho(context) ? 220 : 330,
      ofrecerSitio: puede,
      onJugador: (j) => j.id == s.yo.id ? context.irAPestana(4) : Acciones.verPerfil(context, j.id),
    );
    final gente = SeccionAncha(
      titulo: 'Jugadores',
      child: RejillaAncha(
        minimo: 320,
        huecoX: 32,
        huecoY: 16,
        children: [
          for (final j in jugadores)
            if (j.id == s.yo.id) _Yo(j) else JugadorAncho(key: ValueKey(j.id), jugador: j),
        ],
      ),
    );
    final resumen = _Resumen(
      partido: p,
      dentro: dentro,
      trabajando: trabajando,
      avisarme: s.avisarme(p.id),
      bloqueo: bloqueo,
      organizador: s.jugador(p.organizadorId)?.nombre,
      onUnirse: onUnirse,
      onSalir: onSalir,
      onAvisarme: onAvisarme,
    );
    final descripcion = p.descripcion.isEmpty
        ? null
        : SeccionAncha(titulo: 'Descripción', child: Text(p.descripcion, style: Ancho.texto(15)));

    return Scaffold(
      body: SafeArea(
        left: false,
        bottom: false,
        child: PaginaAncha(
          separacion: 36,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Transform.translate(
                  offset: const Offset(-12, 0),
                  child: EnlaceAncho(
                    'Volver',
                    icono: Icons.arrow_back,
                    onTap: () => Navigator.of(context).maybePop(),
                  ),
                ),
                const SizedBox(height: 8),
                CabeceraAncha(titulo: p.titulo, detalle: Formato.cuando(p.inicio)),
              ],
            ),
            LayoutBuilder(
              builder: (context, c) {
                List<Widget> separados(List<Widget?> l) => [
                  for (final (i, w) in l.nonNulls.indexed) ...[if (i > 0) const SizedBox(height: 48), w],
                ];
                if (c.maxWidth < 860) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: separados([pista, resumen, gente, descripcion]),
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: separados([pista, gente, descripcion]),
                      ),
                    ),
                    const SizedBox(width: 48),
                    SizedBox(width: c.maxWidth < 1000 ? 320 : 380, child: resumen),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Mi propia plaza en la lista: sin acción de amistad.
class _Yo extends StatelessWidget {
  const _Yo(this.yo);
  final Jugador yo;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Row(
      children: [
        AvatarAncho(yo),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${yo.nombre} (tú)', style: Ancho.texto(15, peso: FontWeight.w600, alto: 1.3)),
              Text(
                '${Formato.deporte(yo.deporte)}, nivel ${Formato.nivel(yo.nivel)}',
                style: Ancho.texto(14, color: Ancho.gris),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Resumen extends StatelessWidget {
  const _Resumen({
    required this.partido,
    required this.dentro,
    required this.trabajando,
    required this.avisarme,
    required this.bloqueo,
    required this.organizador,
    required this.onUnirse,
    required this.onSalir,
    required this.onAvisarme,
  });
  final Partido partido;
  final bool dentro, trabajando, avisarme;
  final String? bloqueo, organizador;
  final VoidCallback onUnirse, onSalir, onAvisarme;

  @override
  Widget build(BuildContext context) {
    final p = partido;
    final completo = p.libres <= 0;
    final Widget accion;
    if (p.cancelado) {
      accion = const BotonAncho('Partido cancelado', expandido: true, onPressed: null);
    } else if (dentro) {
      accion = BotonAncho(
        'Salir del partido',
        tono: TonoBoton.contorno,
        expandido: true,
        cargando: trabajando,
        onPressed: onSalir,
      );
    } else if (completo) {
      accion = BotonAncho(
        avisarme ? 'Aviso activado' : 'Avisarme si hay hueco',
        tono: TonoBoton.contorno,
        icono: avisarme ? Icons.notifications_active_outlined : Icons.notifications_none,
        expandido: true,
        onPressed: onAvisarme,
      );
    } else if (bloqueo != null) {
      accion = const BotonAncho('No puedes apuntarte', expandido: true, onPressed: null);
    } else {
      accion = BotonAncho(
        T.unirmePartido,
        tono: TonoBoton.naranja,
        expandido: true,
        cargando: trabajando,
        onPressed: onUnirse,
      );
    }
    final plazas = switch (p.libres) {
      <= 0 => 'Las ${p.plazas} plazas están ocupadas',
      1 => 'Queda 1 plaza de ${p.plazas}',
      final n => 'Quedan $n plazas de ${p.plazas}',
    };
    final estado = p.cancelado
        ? 'Este partido se ha cancelado.'
        : bloqueo ?? (dentro ? 'Estás apuntado. $plazas.' : plazas);
    final reglas = p.reglas;
    final datos = [
      ('Club', p.club),
      if (p.pista.isNotEmpty) ('Pista', p.pista),
      ('Zona', p.localidad),
      ('Nivel', 'De ${Formato.nivel(p.nivelMin)} a ${Formato.nivel(p.nivelMax)}'),
      if (organizador != null) ('Organiza', organizador!),
      ('Tipo', p.modalidad == ModoPartido.amistoso ? 'Amistoso' : 'Competitivo'),
      if (reglas != null) ...[
        ('Modalidad', reglas.nombreModalidad),
        ('Juego', reglas.nombreFormato),
        ('Puntuación', reglas.nombreSistema),
      ],
    ];
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: Ancho.suave, borderRadius: BorderRadius.circular(28)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!Ancho.estrecho(context)) PistaEscena.de(p, alto: 170),
          Padding(
            padding: EdgeInsets.all(Ancho.estrecho(context) ? 20 : 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text.rich(
                  TextSpan(
                    text: p.precio == null ? 'Gratis' : Formato.precio(p.precio!),
                    style: Ancho.titulo(32),
                    children: [
                      if (p.precio != null)
                        TextSpan(
                          text: '  por jugador',
                          style: Ancho.texto(15, color: Ancho.gris).copyWith(letterSpacing: 0),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                accion,
                const SizedBox(height: 14),
                Text(
                  estado,
                  style: Ancho.texto(14, peso: FontWeight.w600, color: p.cancelado ? Ancho.tierra : Paleta.verde),
                ),
                const SizedBox(height: 14),
                for (final (i, (nombre, valor)) in datos.indexed)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      border: i == datos.length - 1 ? null : const Border(bottom: BorderSide(color: Ancho.linea)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(nombre, style: Ancho.texto(15, color: Ancho.gris)),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Text(valor, textAlign: TextAlign.right, style: Ancho.texto(15, peso: FontWeight.w600)),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
