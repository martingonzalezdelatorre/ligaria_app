import 'package:flutter/material.dart';
import 'package:ligaria_ui/ligaria_ui.dart';
import '../../core/idioma.dart';
import '../../core/theme/paleta.dart';

/// Validadores compartidos.
String? validarEmail(String? v) {
  final t = v?.trim() ?? '';
  if (t.isEmpty) return l10nActual.introduceEmail;
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(t)) {
    return l10nActual.emailNoValido;
  }
  return null;
}

String? validarPassword(String? v) {
  if (v == null || v.isEmpty) return l10nActual.introduceContrasena;
  if (v.length < 8) return l10nActual.minimo8;
  return null;
}

/// Armazón de las pantallas de acceso: fondo aurora + panel de marca (solo en pantallas anchas)
/// y tarjeta blanca con el formulario.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({super.key, required this.child, this.atras = false});
  final Widget child;
  final bool atras;

  @override
  Widget build(BuildContext context) {
    final ancha = Pantalla.esAncha(context);
    return Scaffold(
      body: FondoBlobs(
        child: SafeArea(
          child: Stack(
            children: [
              if (ancha)
                Row(
                  children: [
                    const Expanded(child: _PanelMarca()),
                    Expanded(child: _Formulario(child: child)),
                  ],
                )
              else
                _Formulario(cabecera: true, child: child),
              const Positioned(right: 8, top: 8, child: SelectorIdioma()),
              if (atras)
                Positioned(
                  left: 8,
                  top: 8,
                  child: IconButton.filledTonal(
                    tooltip: context.l10n.volver,
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Formulario extends StatelessWidget {
  const _Formulario({required this.child, this.cabecera = false});
  final Widget child;
  final bool cabecera;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, cabecera ? 56 : 24, 20, 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (cabecera) ...[
              const Aparece(child: _Marca()),
              const SizedBox(height: 24),
            ],
            Aparece(
              retardo: 120,
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Paleta.blanco,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: Paleta.linea),
                  boxShadow: [
                    BoxShadow(
                      color: Paleta.verde.withValues(alpha: .10),
                      blurRadius: 32,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                // Material propio para que las tintas (ListTile, checkbox) no queden tapadas por la tarjeta.
                child: Material(type: MaterialType.transparency, child: child),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Marca extends StatelessWidget {
  const _Marca({this.color});

  /// Color del nombre; sobre el panel verde va en blanco.
  final Color? color;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      const LogoLigaria(tam: 44, icono: Icons.groups),
      const SizedBox(width: 12),
      Flexible(
        child: Text(
          'Ligaria Friends',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(letterSpacing: -.5, color: color),
        ),
      ),
    ],
  );
}

class _PanelMarca extends StatelessWidget {
  const _PanelMarca();
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.all(32),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(36),
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Paleta.verde, Color(0xFF0A4430)],
            ),
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: const PistaPainter(
                    linea: Paleta.blanco,
                    opacidad: .14,
                    grosor: 2,
                  ),
                ),
              ),
              const Positioned(right: 36, top: 36, child: BolaTenis(tam: 64)),
              Padding(
                padding: const EdgeInsets.all(44),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _Marca(color: Paleta.blanco),
                    const Spacer(),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        Insignia(
                          context.l10n.tenis,
                          icono: Icons.sports_tennis,
                          color: Paleta.blanco,
                        ),
                        Insignia(
                          context.l10n.padel,
                          icono: Icons.sports_baseball,
                          color: Paleta.blanco,
                        ),
                        Insignia(
                          context.l10n.pickleball,
                          icono: Icons.sports_cricket,
                          color: Paleta.blanco,
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Text(
                      context.l10n.tuLigaTusAmigos,
                      style: t.displaySmall?.copyWith(
                        height: 1.02,
                        color: Paleta.blanco,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      context.l10n.organizaPartidos,
                      style: t.bodyLarge?.copyWith(
                        color: Paleta.blanco.withValues(alpha: .85),
                      ),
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
}

/// Campo de contraseña con botón mostrar/ocultar.
class CampoPassword extends StatefulWidget {
  const CampoPassword({
    super.key,
    required this.controller,
    this.etiqueta,
    this.validator = validarPassword,
    this.accion = TextInputAction.done,
    this.onEnviar,
  });
  final TextEditingController controller;
  final String? etiqueta;
  final String? Function(String?) validator;
  final TextInputAction accion;
  final VoidCallback? onEnviar;

  @override
  State<CampoPassword> createState() => _CampoPasswordState();
}

class _CampoPasswordState extends State<CampoPassword> {
  bool _oculta = true;
  @override
  Widget build(BuildContext context) => CampoTextoForm(
    controller: widget.controller,
    obscureText: _oculta,
    autofillHints: const [AutofillHints.password],
    textInputAction: widget.accion,
    validator: widget.validator,
    onFieldSubmitted: (_) => widget.onEnviar?.call(),
    decoration: decoracionCampo(
      widget.etiqueta ?? context.l10n.contrasena,
      Icons.lock_outline_rounded,
      sufijo: IconButton(
        tooltip: _oculta
            ? context.l10n.mostrarContrasena
            : context.l10n.ocultarContrasena,
        onPressed: () => setState(() => _oculta = !_oculta),
        icon: Icon(
          _oculta ? Icons.visibility_outlined : Icons.visibility_off_outlined,
        ),
      ),
    ),
  );
}

/// Botón principal con estado de carga.
class BotonPrincipal extends StatelessWidget {
  const BotonPrincipal({
    super.key,
    required this.texto,
    required this.onPressed,
    this.cargando = false,
  });
  final String texto;
  final VoidCallback onPressed;
  final bool cargando;
  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: cargando ? null : onPressed,
    style: FilledButton.styleFrom(minimumSize: const Size(64, 54)),
    child: cargando
        ? const SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.5, color: tinta),
          )
        : Text(texto, style: const TextStyle(fontSize: 16)),
  );
}

/// Mensaje de error en línea.
class AvisoError extends StatelessWidget {
  const AvisoError(this.texto, {super.key});
  final String texto;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.error;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.withValues(alpha: .4)),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, color: c, size: 20),
          const SizedBox(width: 10),
          Expanded(child: Text(texto)),
        ],
      ),
    );
  }
}
