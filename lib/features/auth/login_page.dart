import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/auth.dart';
import '../../core/ilustraciones.dart';
import '../../core/theme.dart';
import '../home/home_page.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});
  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _cargando = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _entrar() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      await ref
          .read(authRepositoryProvider)
          .iniciarSesion(_email.text, _pass.text);
    } catch (_) {
      if (mounted) setState(() => _error = 'Correo o contraseña incorrectos.');
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final ancha = Pantalla.esAncha(context);
    final formulario = _formulario(context);

    if (!ancha) {
      return Scaffold(
        body: FondoApp(
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const LogoLigaria(tam: 56),
                      const SizedBox(height: 14),
                      Text('Ligaria', style: tema.textTheme.headlineMedium),
                      const SizedBox(height: 4),
                      Text(
                        'Calendarios, resultados y clasificación de tu liga.',
                        textAlign: TextAlign.center,
                        style: tema.textTheme.bodyMedium?.copyWith(
                          color: tema.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 24),
                      Card(
                        margin: EdgeInsets.zero,
                        child: Padding(
                          padding: const EdgeInsets.all(22),
                          child: formulario,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }
    // Pantalla ancha: panel de marca a la izquierda y formulario a la derecha.
    return Scaffold(
      body: Row(
        children: [
          Expanded(
            flex: 5,
            child: Container(
              color: verdeMarca,
              padding: const EdgeInsets.all(48),
              child: Stack(
                children: [
                  const Positioned.fill(
                    child: CustomPaint(
                      painter: PistaPainter(opacidad: .12, grosor: 1.5),
                    ),
                  ),
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: const Icon(
                              Icons.sports_tennis,
                              color: verdeMarca,
                              size: 30,
                            ),
                          ),
                          const SizedBox(height: 28),
                          Text(
                            'Ligaria',
                            style: tema.textTheme.displaySmall?.copyWith(
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Calendarios, resultados y clasificación de tu liga, siempre a mano.',
                            style: tema.textTheme.titleMedium?.copyWith(
                              color: Colors.white.withValues(alpha: .85),
                              fontWeight: FontWeight.w400,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            flex: 4,
            child: FondoApp(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(32),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 400),
                    child: formulario,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _formulario(BuildContext context) => Form(
    key: _form,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Iniciar sesión', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 20),
        TextFormField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          decoration: const InputDecoration(
            labelText: 'Correo electrónico',
            prefixIcon: Icon(Icons.mail_outline),
          ),
          validator: (v) => (v == null || !v.contains('@'))
              ? 'Introduce un correo válido'
              : null,
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _pass,
          obscureText: true,
          autofillHints: const [AutofillHints.password],
          decoration: const InputDecoration(
            labelText: 'Contraseña',
            prefixIcon: Icon(Icons.lock_outline),
          ),
          validator: (v) =>
              (v == null || v.isEmpty) ? 'Introduce tu contraseña' : null,
          onFieldSubmitted: (_) => _entrar(),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () => context.push('/recuperar'),
            child: const Text('¿Has olvidado tu contraseña?'),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: _cargando ? null : _entrar,
          child: _cargando
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Entrar'),
        ),
      ],
    ),
  );
}
