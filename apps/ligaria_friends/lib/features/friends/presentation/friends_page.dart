import 'package:flutter/material.dart';
import '../../../core/l10n/textos.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/widgets/entradas.dart';
import '../../../core/widgets/estados.dart';
import '../../../core/widgets/texto.dart';
import '../../community/application/scope.dart';
import '../../community/domain/modelos.dart';
import '../../community/presentation/jugador_fila.dart';

/// Tu comunidad: amigos, solicitudes recibidas y enviadas, y sugerencias.
class FriendsPage extends StatefulWidget {
  const FriendsPage({super.key});
  @override
  State<FriendsPage> createState() => _FriendsPageState();
}

class _FriendsPageState extends State<FriendsPage> {
  final _texto = TextEditingController();
  int _tab = 0;
  String _q = '';

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  static String _n(String s) => s.toLowerCase();

  @override
  Widget build(BuildContext context) {
    final s = context.comunidad;
    final listas = [s.amigos, s.recibidas, s.enviadas, s.sugerencias];
    final lista = [
      for (final j in listas[_tab])
        if (_q.isEmpty || _n('${j.nombre} ${j.localidad}').contains(_n(_q))) j,
    ];
    final (vacioTitulo, vacioTexto, vacioAccion) = switch (_tab) {
      0 => (T.vacioAmigosTitulo, T.vacioAmigosTexto, T.descubrirJugadores),
      1 => ('Nada pendiente.', 'Cuando alguien quiera conectar contigo, lo verás aquí.', null),
      2 => ('No has enviado solicitudes.', 'Encuentra jugadores con tu nivel y escríbeles primero.', T.descubrirJugadores),
      _ => ('Sin sugerencias por ahora.', 'Vuelve pronto: seguimos buscando gente cerca de ti.', null),
    };
    return SingleChildScrollView(
      key: const PageStorageKey('amigos'),
      child: MarcoPagina(
        max: 860,
        child: Padding(
          padding: const EdgeInsets.only(top: 40, bottom: 48),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const EditorialTitle(T.amigosTitulo, enfasis: 'comunidad.', sobretitulo: 'Amigos', tam: 52),
              const SizedBox(height: 28),
              EditorialTabs(
                etiquetas: const [T.tabMisAmigos, T.tabRecibidas, T.tabEnviadas, T.tabSugerencias],
                indice: _tab,
                onChanged: (i) => setState(() => _tab = i),
                contadores: {0: s.amigos.length, 1: s.recibidas.length, 2: s.enviadas.length},
                destacar: const {1},
              ),
              const SizedBox(height: 20),
              if (listas[_tab].isNotEmpty || _q.isNotEmpty)
                SearchField(
                  hint: T.amigosBuscar,
                  controller: _texto,
                  onChanged: (v) => setState(() => _q = v),
                ),
              const SizedBox(height: 8),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: lista.isEmpty
                    ? EmptyState(
                        key: ValueKey('vacio$_tab$_q'),
                        titulo: _q.isEmpty ? vacioTitulo : 'Sin coincidencias.',
                        texto: _q.isEmpty ? vacioTexto : 'No hay nadie que coincida con «$_q».',
                        icono: _q.isEmpty ? Icons.people_outline : Icons.search_off,
                        accion: _q.isEmpty ? vacioAccion : null,
                        onAccion: () => context.irAPestana(1),
                      )
                    : Column(
                        key: ValueKey('lista$_tab'),
                        children: [
                          for (final j in lista)
                            JugadorFila(
                              jugador: j,
                              compacta: true,
                              subtitulo: _subtitulo(j),
                            ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _subtitulo(Jugador j) => switch (_tab) {
    0 => 'Última actividad: ${j.ultimaActividad}',
    3 => '${j.localidad} · a ${j.distanciaKm.toStringAsFixed(1).replaceAll('.', ',')} km',
    _ => '${j.localidad} · ${j.ultimaActividad}',
  };
}
