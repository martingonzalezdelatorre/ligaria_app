import 'package:flutter/material.dart';
import '../../../core/theme/ligaria_theme.dart';
import '../../../core/theme/paleta.dart';
import '../../../core/theme/tipo.dart';
import '../../../core/utils/formato.dart';
import '../../../core/widgets/texto.dart';
import '../../community/domain/modelos.dart';

/// Secciones reutilizadas por el perfil de otro jugador y por el perfil propio.

class SeccionSobreMi extends StatelessWidget {
  const SeccionSobreMi({super.key, required this.bio, this.titulo = 'Sobre mí'});
  final String bio, titulo;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SectionHeader(titulo),
      const SizedBox(height: 16),
      Text(
        bio.isEmpty ? 'Todavía no ha escrito nada.' : bio,
        style: Tipo.cuerpo.copyWith(fontSize: 16, height: 1.55, color: bio.isEmpty ? Paleta.grisTexto : Paleta.verde),
      ),
    ],
  );
}

class SeccionDeportes extends StatelessWidget {
  const SeccionDeportes({super.key, required this.jugador});
  final Jugador jugador;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SectionHeader('Deportes'),
      for (final e in jugador.niveles.entries)
        Container(
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Paleta.linea))),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(Formato.deporte(e.key), style: Tipo.titulo(24)),
                    const SizedBox(height: 2),
                    Text(Formato.nivelNombre(e.value), style: Tipo.secundario),
                  ],
                ),
              ),
              _BarraNivel(valor: e.value),
              const SizedBox(width: 14),
              SizedBox(
                width: 34,
                child: Text(Formato.nivel(e.value), textAlign: TextAlign.right, style: Tipo.titulo(22)),
              ),
            ],
          ),
        ),
    ],
  );
}

/// Siete tramos finos; los alcanzados, en verde.
class _BarraNivel extends StatelessWidget {
  const _BarraNivel({required this.valor});
  final double valor;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (var i = 1; i <= 7; i++)
        Container(
          width: 12,
          height: 3,
          margin: const EdgeInsets.only(left: 3),
          color: i <= valor.floor() + (valor % 1 >= .5 && i == valor.floor() + 1 ? 1 : 0) ? Paleta.verde : Paleta.linea,
        ),
    ],
  );
}

class SeccionDisponibilidad extends StatelessWidget {
  const SeccionDisponibilidad({super.key, required this.franjas});
  final Set<Franja> franjas;

  static const _etiquetas = {
    Franja.entreSemana: 'Entre semana',
    Franja.finesDeSemana: 'Fines de semana',
    Franja.mananas: 'Mañanas',
    Franja.tardes: 'Tardes',
  };

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SectionHeader('Disponibilidad'),
      const SizedBox(height: 16),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final e in _etiquetas.entries)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: franjas.contains(e.key) ? Paleta.verde : Colors.transparent,
                border: Border.all(color: franjas.contains(e.key) ? Paleta.verde : Paleta.linea),
                borderRadius: BorderRadius.circular(radioEditorial),
              ),
              child: Text(
                e.value,
                style: Tipo.boton.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: franjas.contains(e.key) ? Paleta.crema : Paleta.grisTexto,
                  decoration: franjas.contains(e.key) ? null : TextDecoration.lineThrough,
                  decorationColor: Paleta.linea,
                ),
              ),
            ),
        ],
      ),
    ],
  );
}

class SeccionEstadisticas extends StatelessWidget {
  const SeccionEstadisticas({super.key, required this.jugador});
  final Jugador jugador;

  @override
  Widget build(BuildContext context) {
    final datos = [
      ('${jugador.partidos}', 'Partidos disputados'),
      ('${jugador.amigos}', 'Amigos'),
      ('${jugador.grupos}', 'Grupos'),
      ('${jugador.desde}', 'En Ligaria desde'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader('Estadísticas'),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, c) {
            final cols = c.maxWidth >= 480 ? 4 : 2;
            return Wrap(
              children: [
                for (final (v, t) in datos)
                  Container(
                    width: c.maxWidth / cols,
                    padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(v, style: Tipo.titulo(40)),
                        const SizedBox(height: 4),
                        Text(t, style: Tipo.secundario.copyWith(fontSize: 12)),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
