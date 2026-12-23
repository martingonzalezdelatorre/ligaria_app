import 'package:flutter/material.dart';
import '../../../core/l10n/textos.dart';
import '../../../core/routing/rutas.dart';
import '../../../core/theme/paleta.dart';
import '../../../core/utils/formato.dart';
import '../../../core/widgets/ancho.dart';
import '../../../core/widgets/jugador_widgets.dart';
import '../../../core/widgets/pistas.dart';
import '../../community/application/scope.dart';
import '../../notifications/presentation/notifications_page.dart';
import '../../shell/marco_escritorio.dart';

/// Perfil propio: portada, datos y accesos en rejilla.
class PerfilAncho extends StatelessWidget {
  const PerfilAncho({
    super.key,
    required this.onEditar,
    required this.onPreferencias,
    required this.onActividad,
    required this.onPartidos,
  });
  final VoidCallback onEditar, onPreferencias, onActividad, onPartidos;

  @override
  Widget build(BuildContext context) {
    final s = context.comunidad;
    final yo = s.yo;
    final l = context.legado;
    VoidCallback con(void Function(BuildContext) f) =>
        () => f(context);
    final mios = s.misPartidos.length;
    return PaginaAncha(
      key: const PageStorageKey('perfil-ancho'),
      children: [
        LayoutBuilder(
          builder: (context, c) {
            final estrecho = c.maxWidth < 700;
            final movil = Ancho.estrecho(context);
            final sangria = estrecho ? 0.0 : 36.0;
            final editar = BotonAncho(T.editarPerfil, tono: TonoBoton.contorno, onPressed: onEditar);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: movil ? 210 : 300,
                  child: Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(28),
                        child: PistaEscena(deporte: yo.deporte, alto: movil ? 150 : 220, enfoque: .45),
                      ),
                      Positioned(
                        left: sangria,
                        bottom: 0,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                          child: PlayerAvatar(
                            nombre: yo.nombre,
                            fotoUrl: yo.fotoUrl,
                            tam: movil ? 92 : 124,
                            fondo: Paleta.verde,
                            tinta: Colors.white,
                          ),
                        ),
                      ),
                      if (!estrecho) Positioned(right: sangria, bottom: 8, child: editar),
                    ],
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(sangria, 20, sangria, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(header: true, child: Text(yo.nombre, style: Ancho.titulo(estrecho ? 26 : 32))),
                      const SizedBox(height: 8),
                      Text(
                        '${yo.localidad}. ${Formato.deporte(yo.deporte)}, nivel ${Formato.nivel(yo.nivel)} '
                        '(${Formato.nivelNombre(yo.nivel).toLowerCase()})',
                        style: Ancho.texto(15, color: Ancho.gris),
                      ),
                      if (yo.bio.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 680),
                          child: Text(yo.bio, style: Ancho.texto(15)),
                        ),
                      ],
                      if (estrecho) ...[const SizedBox(height: 20), editar],
                      const SizedBox(height: 40),
                      RejillaAncha(
                        minimo: 130,
                        huecoY: 28,
                        children: [
                          _Dato('${yo.partidos}', 'Partidos disputados'),
                          _Dato('${yo.amigos}', 'Amigos'),
                          _Dato('${yo.grupos}', 'Grupos'),
                          _Dato('${yo.desde}', 'En Ligaria desde'),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
        SeccionAncha(
          titulo: 'Tu juego',
          child: _Accesos([
            _Acceso(
              'Mis partidos',
              mios == 0 ? 'Aún no tienes ninguno' : (mios == 1 ? '1 apuntado' : '$mios apuntados'),
              onPartidos,
            ),
            _Acceso('Mi actividad', 'Lo último de tu comunidad', onActividad),
            if (l.estadisticas case final f?) _Acceso('Estadísticas', 'Tu rendimiento en detalle', con(f)),
            if (l.ranking case final f?) _Acceso('Ranking', 'Clasificación de tus grupos', con(f)),
            if (l.grupos case final f?) _Acceso('Mis grupos y ligas', 'Ligas, amistosos y marcador', con(f)),
            _Acceso(
              'Preferencias deportivas',
              yo.niveles.keys.map(Formato.deporte).join(' y '),
              onPreferencias,
            ),
          ]),
        ),
        SeccionAncha(
          titulo: 'Cuenta',
          child: _Accesos([
            if (l.ajustes case final f?) ...[
              _Acceso('Configuración', 'Cuenta, idioma y contraseña', con(f)),
              _Acceso('Privacidad', 'Quién puede encontrarte', con(f)),
            ],
            _Acceso(
              'Notificaciones',
              s.avisosSinLeer > 0 ? '${s.avisosSinLeer} sin leer' : 'Estás al día',
              () => Rutas.abrir<void>(context, const NotificacionesPage(), destino: Destino.avisos),
            ),
          ]),
        ),
        if (l.salir != null)
          Align(
            alignment: Alignment.centerLeft,
            child: BotonAncho('Cerrar sesión', tono: TonoBoton.contorno, icono: Icons.logout, onPressed: l.salir),
          ),
      ],
    );
  }
}

class _Dato extends StatelessWidget {
  const _Dato(this.valor, this.texto);
  final String valor, texto;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(valor, style: Ancho.titulo(32)),
      const SizedBox(height: 4),
      Text(texto, style: Ancho.texto(14, color: Ancho.gris)),
    ],
  );
}

class _Accesos extends StatelessWidget {
  const _Accesos(this.hijos);
  final List<Widget> hijos;

  @override
  Widget build(BuildContext context) =>
      RejillaAncha(minimo: 270, huecoX: 20, huecoY: 20, igualar: true, children: hijos);
}

class _Acceso extends StatelessWidget {
  const _Acceso(this.titulo, this.detalle, this.onTap);
  final String titulo, detalle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Ancho.suave,
    borderRadius: BorderRadius.circular(20),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      hoverColor: Ancho.neutro,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(titulo, style: Ancho.texto(15, peso: FontWeight.w600)),
            Text(detalle, style: Ancho.texto(14, color: Ancho.gris)),
          ],
        ),
      ),
    ),
  );
}
