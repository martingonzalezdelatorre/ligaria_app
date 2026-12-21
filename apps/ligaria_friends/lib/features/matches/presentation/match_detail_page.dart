import 'package:flutter/material.dart';
import '../../../core/l10n/textos.dart';
import '../../../core/theme/ligaria_theme.dart';
import '../../../core/theme/paleta.dart';
import '../../../core/theme/tipo.dart';
import '../../../core/utils/formato.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/widgets/aviso.dart';
import '../../../core/widgets/botones.dart';
import '../../../core/widgets/estados.dart';
import '../../../core/widgets/jugador_widgets.dart';
import '../../../core/widgets/partido_widgets.dart';
import '../../../core/widgets/texto.dart';
import '../../community/application/scope.dart';
import '../../community/domain/modelos.dart';
import '../../community/presentation/acciones.dart';

/// Detalle de partido, con los estados abierto, confirmado, completo y cancelado.
class MatchDetailPage extends StatefulWidget {
  const MatchDetailPage({super.key, required this.partidoId});
  final String partidoId;
  @override
  State<MatchDetailPage> createState() => _MatchDetailPageState();
}

class _MatchDetailPageState extends State<MatchDetailPage> {
  bool _trabajando = false;

  Future<void> _unirse(Partido p) async {
    setState(() => _trabajando = true);
    final store = context.comunidadAccion;
    await store.unirse(p.id);
    if (!mounted) return;
    setState(() => _trabajando = false);
    mostrarAviso(context, 'Te has apuntado a «${p.titulo}». ¡Nos vemos en pista!');
  }

  Future<void> _salir(Partido p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('¿Salir del partido?', style: Tipo.titulo(24)),
        content: Text('Dejarás tu plaza libre para otros jugadores.', style: Tipo.cuerpo),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Quedarme')),
          TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Salir')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _trabajando = true);
    await context.comunidadAccion.salir(p.id);
    if (!mounted) return;
    setState(() => _trabajando = false);
    mostrarAviso(context, 'Has salido del partido.');
  }

  @override
  Widget build(BuildContext context) {
    final s = context.comunidad;
    final p = s.partido(widget.partidoId);
    if (p == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const MarcoPagina(child: EmptyState(titulo: 'Este partido ya no existe.', texto: 'Puede que lo hayan retirado.', icono: Icons.event_busy_outlined)),
      );
    }
    final organizador = s.jugador(p.organizadorId);
    final dentro = s.inscrito(p);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Volver',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      bottomNavigationBar: _BarraAccion(
        partido: p,
        dentro: dentro,
        avisarme: s.avisarme(p.id),
        trabajando: _trabajando,
        bloqueo: dentro ? null : s.motivoNoPuedeUnirse(p),
        onUnirse: () => _unirse(p),
        onSalir: () => _salir(p),
        onAvisarme: () {
          s.alternarAvisarme(p.id);
          mostrarAviso(
            context,
            s.avisarme(p.id) ? 'Te avisaremos si se libera una plaza.' : 'Aviso desactivado.',
          );
        },
      ),
      body: SingleChildScrollView(
        child: MarcoPagina(
          max: 920,
          child: Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 48),
            child: LayoutBuilder(
              builder: (context, c) {
                final dos = c.maxWidth >= 760;
                final cabecera = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(child: Eyebrow('${Formato.deporte(p.deporte)} · ${p.modalidad == ModoPartido.amistoso ? 'Amistoso' : 'Competitivo'}')),
                        const SizedBox(width: 12),
                        EstadoPartidoTag(p.estado),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(p.titulo, style: Tipo.titulo(dos ? 52 : 40)),
                    const SizedBox(height: 10),
                    Text(
                      '${Formato.fechaLarga(p.inicio)} · ${Formato.hora(p.inicio)}',
                      style: Tipo.cuerpoMedio.copyWith(fontSize: 17, color: Paleta.verdeSecundario),
                    ),
                  ],
                );
                final datos = Column(
                  children: [
                    _Dato('Club', p.club),
                    _Dato('Ubicación', '${p.localidad}${p.pista.isEmpty ? '' : ' · ${p.pista}'}'),
                    _Dato('Nivel requerido', '${Formato.nivel(p.nivelMin)} – ${Formato.nivel(p.nivelMax)}'),
                    if (p.reglas != null) ...[
                      _Dato('Modalidad', p.reglas!.nombreModalidad),
                      _Dato('Juego', p.reglas!.nombreFormato),
                      _Dato('Puntuación', p.reglas!.nombreSistema),
                    ],
                    _Dato('Plazas', '${p.inscritos.length} de ${p.plazas} · ${Formato.plazas(p.libres)}'),
                    _Dato('Precio', p.precio == null ? 'Gratis' : '${Formato.precio(p.precio!)} por jugador'),
                  ],
                );
                final jugadores = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionHeader('Jugadores inscritos', padding: EdgeInsets.only(top: 8)),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 16,
                      runSpacing: 16,
                      children: [
                        for (final id in p.inscritos)
                          if (s.jugador(id) case final j?)
                            _Plaza(jugador: j, organizador: id == p.organizadorId, onTap: id == s.yo.id ? null : () => Acciones.verPerfil(context, id)),
                        for (var i = 0; i < p.libres; i++) const _PlazaLibre(),
                      ],
                    ),
                  ],
                );
                final organiza = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionHeader('Organizador', padding: EdgeInsets.only(top: 8)),
                    if (organizador != null)
                      PlayerRow(
                        jugador: organizador,
                        compacta: true,
                        sinFilete: true,
                        onTap: organizador.id == s.yo.id ? null : () => Acciones.verPerfil(context, organizador.id),
                        trailing: organizador.id == s.yo.id ? null : const Icon(Icons.arrow_forward, size: 18),
                      ),
                    if (p.descripcion.isNotEmpty) ...[
                      const SectionHeader('Descripción', padding: EdgeInsets.only(top: 32)),
                      const SizedBox(height: 14),
                      Text(p.descripcion, style: Tipo.cuerpo.copyWith(fontSize: 16, height: 1.6)),
                    ],
                  ],
                );
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    cabecera,
                    const SizedBox(height: 20),
                    _Banner(partido: p, dentro: dentro),
                    const SizedBox(height: 28),
                    if (dos)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 5, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [datos, const SizedBox(height: 32), organiza])),
                          const SizedBox(width: 56),
                          Expanded(flex: 5, child: jugadores),
                        ],
                      )
                    else ...[datos, const SizedBox(height: 32), jugadores, const SizedBox(height: 32), organiza],
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.partido, required this.dentro});
  final Partido partido;
  final bool dentro;

  @override
  Widget build(BuildContext context) {
    final (texto, icono, color) = switch (partido.estado) {
      EstadoPartido.cancelado => ('Este partido se ha cancelado. No se pueden hacer cambios.', Icons.block, Paleta.terracota),
      EstadoPartido.completo => ('Partido completo. Puedes pedir que te avisemos si se libera una plaza.', Icons.group_outlined, Paleta.grisTexto),
      EstadoPartido.confirmado => ('Partido confirmado: hay jugadores suficientes para jugar.', Icons.check_circle_outline, Paleta.verde),
      EstadoPartido.abierto => ('Aún faltan jugadores para confirmar el partido.', Icons.hourglass_empty, Paleta.verdeSecundario),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        border: Border.all(color: color.withValues(alpha: .5)),
        borderRadius: BorderRadius.circular(radioEditorial),
      ),
      child: Row(
        children: [
          Icon(icono, size: 20, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              dentro && partido.estado != EstadoPartido.cancelado ? 'Estás apuntado. $texto' : texto,
              style: Tipo.cuerpo.copyWith(fontSize: 14, color: Paleta.verde),
            ),
          ),
        ],
      ),
    );
  }
}

class _Dato extends StatelessWidget {
  const _Dato(this.etiqueta, this.valor);
  final String etiqueta, valor;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 14),
    decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Paleta.linea))),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 148, child: Eyebrow(etiqueta)),
        Expanded(child: Text(valor, style: Tipo.cuerpoMedio)),
      ],
    ),
  );
}

class _Plaza extends StatelessWidget {
  const _Plaza({required this.jugador, required this.organizador, this.onTap});
  final Jugador jugador;
  final bool organizador;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: SizedBox(
      width: 88,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PlayerAvatar(nombre: jugador.nombre, fotoUrl: jugador.fotoUrl, tam: 88),
          const SizedBox(height: 8),
          Text(jugador.nombrePila, style: Tipo.nombre.copyWith(fontSize: 14), maxLines: 1, overflow: TextOverflow.ellipsis),
          Text(
            organizador ? 'Organiza' : 'Nivel ${Formato.nivel(jugador.nivel)}',
            style: Tipo.secundario.copyWith(fontSize: 12),
          ),
        ],
      ),
    ),
  );
}

class _PlazaLibre extends StatelessWidget {
  const _PlazaLibre();

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 88,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 88,
          height: 110,
          decoration: BoxDecoration(
            border: Border.all(color: Paleta.grisTexto.withValues(alpha: .6)),
            borderRadius: BorderRadius.circular(radioEditorial),
          ),
          child: const Icon(Icons.add, color: Paleta.grisTexto),
        ),
        const SizedBox(height: 8),
        Text('Libre', style: Tipo.secundario.copyWith(fontSize: 13)),
      ],
    ),
  );
}

class _BarraAccion extends StatelessWidget {
  const _BarraAccion({
    required this.partido,
    required this.dentro,
    required this.avisarme,
    required this.trabajando,
    required this.onUnirse,
    required this.onSalir,
    required this.onAvisarme,
    this.bloqueo,
  });
  final Partido partido;
  final bool dentro, avisarme, trabajando;

  /// Motivo por el que el jugador no puede apuntarse (p. ej. cupo de género en mixto).
  final String? bloqueo;
  final VoidCallback onUnirse, onSalir, onAvisarme;

  @override
  Widget build(BuildContext context) {
    final Widget accion;
    if (partido.cancelado) {
      accion = const PrimaryButton(texto: 'Partido cancelado', onPressed: null, expandido: true);
    } else if (dentro) {
      accion = SecondaryButton(texto: 'Salir del partido', onPressed: trabajando ? null : onSalir, expandido: true);
    } else if (partido.libres <= 0) {
      accion = SecondaryButton(
        texto: avisarme ? 'Aviso activado' : 'Avisarme si hay hueco',
        icono: avisarme ? Icons.notifications_active_outlined : Icons.notifications_none,
        onPressed: onAvisarme,
        expandido: true,
      );
    } else if (bloqueo != null) {
      accion = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            bloqueo!,
            style: Tipo.secundario.copyWith(fontSize: 12),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          const PrimaryButton(
            texto: 'No puedes apuntarte',
            onPressed: null,
            expandido: true,
          ),
        ],
      );
    } else {
      accion = PrimaryButton(
        texto: T.unirmePartido,
        acento: true,
        cargando: trabajando,
        onPressed: onUnirse,
        expandido: true,
      );
    }
    return Container(
      decoration: const BoxDecoration(color: Paleta.crema, border: Border(top: BorderSide(color: Paleta.linea))),
      child: SafeArea(
        top: false,
        child: MarcoPagina(
          max: 920,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Row(
              children: [
                if (partido.precio != null && !partido.cancelado)
                  Padding(
                    padding: const EdgeInsets.only(right: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(Formato.precio(partido.precio!), style: Tipo.titulo(24)),
                        Text('por jugador', style: Tipo.secundario.copyWith(fontSize: 12)),
                      ],
                    ),
                  ),
                Expanded(child: accion),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
