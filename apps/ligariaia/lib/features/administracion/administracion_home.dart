import '../../core/idioma.dart';
import 'package:flutter/material.dart';
import 'package:ligaria_ui/ligaria_ui.dart';
import 'textos_legales_page.dart';

/// Área «Administración» de una escuela u organización. Por ahora: Textos legales.
/// Las siguientes opciones de administración se añaden como tarjetas de esta lista.
class AdministracionHome extends StatelessWidget {
  const AdministracionHome({super.key, required this.orgId});
  final String orgId;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final opciones = <Widget>[
      _TarjetaOpcion(
        key: const Key('admin-textos-legales'),
        icono: Icons.gavel_outlined,
        titulo: l.textosLegalesTitulo,
        descripcion: l.textosLegalesAyuda,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => TextosLegalesPage(orgId: orgId),
          ),
        ),
      ),
    ];
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: Pantalla.contenidoMax),
        child: LayoutBuilder(
          builder: (context, c) {
            // Móvil: una columna. Tablet: dos columnas. Escritorio: tres.
            final columnas = c.maxWidth >= Pantalla.media
                ? 3
                : c.maxWidth >= Pantalla.compacta
                ? 2
                : 1;
            const hueco = 12.0;
            final ancho = (c.maxWidth - 24 - hueco * (columnas - 1)) / columnas;
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
              child: Wrap(
                spacing: hueco,
                runSpacing: hueco,
                children: [
                  for (final o in opciones) SizedBox(width: ancho, child: o),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Tarjeta de una opción de administración: icono en un círculo de color, título y descripción.
class _TarjetaOpcion extends StatelessWidget {
  const _TarjetaOpcion({
    super.key,
    required this.icono,
    required this.titulo,
    required this.descripcion,
    required this.onTap,
  });
  final IconData icono;
  final String titulo, descripcion;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: cs.primaryContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icono, color: cs.onPrimaryContainer),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titulo,
                      style: tema.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      descripcion,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: tema.textTheme.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right, color: cs.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}
