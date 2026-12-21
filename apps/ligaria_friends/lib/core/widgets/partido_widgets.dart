import 'package:flutter/material.dart';
import '../../features/community/domain/modelos.dart';
import '../theme/ligaria_theme.dart';
import '../theme/paleta.dart';
import '../theme/tipo.dart';
import '../utils/formato.dart';
import 'texto.dart';

/// Bloque de fecha: día de la semana, número serif grande y mes.
class MatchDateIndicator extends StatelessWidget {
  const MatchDateIndicator({super.key, required this.fecha, this.seleccionado = false, this.ancho = 56});
  final DateTime fecha;
  final bool seleccionado;
  final double ancho;

  @override
  Widget build(BuildContext context) {
    final fg = seleccionado ? Paleta.crema : Paleta.verde;
    final sec = seleccionado ? Paleta.linea : Paleta.grisTexto;
    return Semantics(
      label: Formato.fechaLarga(fecha),
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: ancho,
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: seleccionado ? Paleta.verde : Paleta.verde.withValues(alpha: .07),
          border: Border.all(color: seleccionado ? Paleta.verde : Colors.transparent),
          borderRadius: BorderRadius.circular(radioEditorial),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(Formato.diaCorto(fecha).toUpperCase(), style: Tipo.sobretitulo.copyWith(color: sec, fontSize: 10)),
            const SizedBox(height: 2),
            Text('${fecha.day}', style: Tipo.titulo(28, color: fg)),
            const SizedBox(height: 2),
            Text(Formato.mesCorto(fecha).toUpperCase(), style: Tipo.sobretitulo.copyWith(color: sec, fontSize: 10)),
          ],
        ),
      ),
    );
  }
}

/// Texto de estado del partido. El terracota se reserva para «Cancelado».
class EstadoPartidoTag extends StatelessWidget {
  const EstadoPartidoTag(this.estado, {super.key});
  final EstadoPartido estado;

  @override
  Widget build(BuildContext context) {
    final (t, c) = switch (estado) {
      EstadoPartido.abierto => ('Abierto', Paleta.verdeSecundario),
      EstadoPartido.confirmado => ('Confirmado', Paleta.verde),
      EstadoPartido.completo => ('Completo', Paleta.grisTexto),
      EstadoPartido.cancelado => ('Cancelado', Paleta.terracota),
    };
    return Text(t.toUpperCase(), style: Tipo.sobretitulo.copyWith(color: c, fontSize: 10));
  }
}

/// Indicador de plazas: cuadraditos llenos/vacíos.
class PlazasIndicador extends StatelessWidget {
  const PlazasIndicador({super.key, required this.plazas, required this.inscritos});
  final int plazas, inscritos;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 0; i < plazas; i++)
        Container(
          width: 8,
          height: 8,
          margin: const EdgeInsets.only(right: 4),
          decoration: BoxDecoration(
            color: i < inscritos ? Paleta.verde : Colors.transparent,
            border: Border.all(color: i < inscritos ? Paleta.verde : Paleta.grisTexto, width: 1),
          ),
        ),
    ],
  );
}

/// Fila editorial de partido.
class MatchRow extends StatelessWidget {
  const MatchRow({super.key, required this.partido, required this.onTap, this.inscrito = false, this.compacta = false});
  final Partido partido;
  final VoidCallback onTap;
  final bool inscrito, compacta;

  @override
  Widget build(BuildContext context) {
    final p = partido;
    final inactivo = p.estado == EstadoPartido.cancelado;
    final pocas = p.libres > 0 && p.libres <= 2 && !inactivo;
    return Semantics(
      button: true,
      label: '${p.titulo}, ${Formato.fechaLarga(p.inicio)} a las ${Formato.hora(p.inicio)}, ${Formato.plazas(p.libres)}',
      child: InkWell(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Paleta.blanco,
            borderRadius: BorderRadius.circular(radioEditorial + 2),
            boxShadow: sombraTarjeta,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              MatchDateIndicator(fecha: p.inicio),
              const SizedBox(width: 18),
              Expanded(
                child: Opacity(
                  opacity: inactivo ? .6 : 1,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(child: Eyebrow('${Formato.deporte(p.deporte)} · ${Formato.hora(p.inicio)}')),
                          const SizedBox(width: 10),
                          if (inscrito)
                            const Eyebrow('Apuntado', color: Paleta.verdeSecundario)
                          else
                            EstadoPartidoTag(p.estado),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        p.titulo,
                        style: Tipo.titulo(21).copyWith(fontSize: 17,decoration: inactivo ? TextDecoration.lineThrough : null),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${p.club} · ${p.localidad}',
                        style: Tipo.secundario,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (!compacta) ...[
                        const SizedBox(height: 10),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 14,
                          runSpacing: 6,
                          children: [
                            Text(
                              'Nivel ${Formato.nivel(p.nivelMin)}–${Formato.nivel(p.nivelMax)}',
                              style: Tipo.cuerpoMedio.copyWith(fontSize: 13, color: Paleta.verdeSecundario),
                            ),
                            PlazasIndicador(plazas: p.plazas, inscritos: p.inscritos.length),
                            Text(
                              Formato.plazas(p.libres),
                              style: Tipo.cuerpoMedio.copyWith(
                                fontSize: 13,
                                color: pocas ? Paleta.terracota : Paleta.grisTexto,
                              ),
                            ),
                            if (p.precio != null)
                              Text(Formato.precio(p.precio!), style: Tipo.cuerpoMedio.copyWith(fontSize: 13)),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const Padding(
                padding: EdgeInsets.only(top: 24),
                child: Icon(Icons.chevron_right, size: 22, color: Paleta.grisTexto),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
