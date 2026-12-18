import '../../core/idioma.dart';
import 'package:flutter/material.dart';
import 'textos_legales_page.dart';

/// Área «Administración» de una escuela u organización. Por ahora: Textos legales.
/// Las siguientes opciones de administración se añaden como tarjetas de esta lista.
class AdministracionHome extends StatelessWidget {
  const AdministracionHome({super.key, required this.orgId});
  final String orgId;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
      children: [
        Card(
          child: ListTile(
            key: const Key('admin-textos-legales'),
            leading: const CircleAvatar(child: Icon(Icons.gavel_outlined)),
            title: Text(l.textosLegalesTitulo),
            subtitle: Text(
              l.textosLegalesAyuda,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => TextosLegalesPage(orgId: orgId),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
