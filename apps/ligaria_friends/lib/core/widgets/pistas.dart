import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../features/community/domain/modelos.dart';
import 'ancho.dart';
import 'jugador_widgets.dart';

/// Color de la pista de cada deporte: cristal azul, tierra batida o verde de pickleball.
Color colorPista(Disciplina d) => switch (d) {
  Disciplina.padel => Ancho.azul,
  Disciplina.tenis => Ancho.tierra,
  Disciplina.pickleball => const Color(0xFF0F5C42),
};

/// Pista vista en perspectiva, dibujada: hace de «foto» del partido sin necesitar imágenes.
/// El pádel a partir de las 18 h se ve de noche, con los focos encendidos.
class PistaEscena extends StatelessWidget {
  const PistaEscena({super.key, required this.deporte, this.noche = false, this.alto = 196, this.enfoque = .5});

  PistaEscena.de(Partido p, {Key? key, double alto = 196})
    : this(key: key, deporte: p.deporte, noche: p.inicio.hour >= 18 || p.inicio.hour < 7, alto: alto);

  final Disciplina deporte;
  final bool noche;
  final double alto;

  /// Qué parte del dibujo se conserva al recortar en vertical (0 arriba, 1 abajo).
  final double enfoque;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: SizedBox(
        height: alto,
        width: double.infinity,
        child: CustomPaint(painter: _EscenaPainter(deporte, noche && deporte == Disciplina.padel, enfoque), isComplex: true),
      ),
    ),
  );
}

typedef _P3 = (double, double, double);

/// Cámara en perspectiva: pasa puntos de la pista (metros) al lienzo de 960 × 540.
class _Camara {
  _Camara(this.pos, _P3 mira, this.focal, this.cy) {
    d = _unidad((mira.$1 - pos.$1, mira.$2 - pos.$2, mira.$3 - pos.$3));
    r = _unidad((d.$2, -d.$1, 0));
    u = (r.$2 * d.$3, -r.$1 * d.$3, r.$1 * d.$2 - r.$2 * d.$1);
  }
  final _P3 pos;
  final double focal, cy;
  late final _P3 d, r, u;

  static _P3 _unidad(_P3 v) {
    final n = math.sqrt(_por(v, v));
    return (v.$1 / n, v.$2 / n, v.$3 / n);
  }

  static double _por(_P3 a, _P3 b) => a.$1 * b.$1 + a.$2 * b.$2 + a.$3 * b.$3;

  Offset call(double x, double y, [double z = 0]) {
    final v = (x - pos.$1, y - pos.$2, z - pos.$3);
    final c = math.max(_por(v, d), .3);
    return Offset(_EscenaPainter.w / 2 + focal * _por(v, r) / c, cy - focal * _por(v, u) / c);
  }
}

class _EscenaPainter extends CustomPainter {
  const _EscenaPainter(this.deporte, this.noche, this.enfoque);
  final Disciplina deporte;
  final bool noche;
  final double enfoque;

  static const w = 960.0, h = 540.0;
  static const _poste = Color(0xFF22332C), _malla = Color(0xFF16241F);

  @override
  bool shouldRepaint(_EscenaPainter o) => o.deporte != deporte || o.noche != noche || o.enfoque != enfoque;

  @override
  void paint(Canvas canvas, Size size) {
    final k = math.max(size.width / w, size.height / h);
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..translate((size.width - w * k) / 2, (size.height - h * k) * enfoque)
      ..scale(k);
    switch (deporte) {
      case Disciplina.padel:
        _padel(canvas);
      case Disciplina.tenis:
        _tenis(canvas);
      case Disciplina.pickleball:
        _pickleball(canvas);
    }
    canvas.restore();
  }

  static void _poli(Canvas l, _Camara c, List<_P3> p, Color color) =>
      l.drawPath(Path()..addPolygon([for (final q in p) c(q.$1, q.$2, q.$3)], true), Paint()..color = color);

  static void _suelo(Canvas l, _Camara c, double x1, double y1, double x2, double y2, Color color) =>
      _poli(l, c, [(x1, y1, 0), (x2, y1, 0), (x2, y2, 0), (x1, y2, 0)], color);

  /// Línea pintada en el suelo, de grosor real.
  static void _raya(Canvas l, _Camara c, double x1, double y1, double x2, double y2, double g) {
    const blanco = Color(0xF2FFFFFF);
    x1 == x2 ? _suelo(l, c, x1 - g, y1, x1 + g, y2, blanco) : _suelo(l, c, x1, y1 - g, x2, y1 + g, blanco);
  }

  static void _seg(Canvas l, _Camara c, _P3 a, _P3 b, Color color, double g) => l.drawLine(
    c(a.$1, a.$2, a.$3),
    c(b.$1, b.$2, b.$3),
    Paint()
      ..color = color
      ..strokeWidth = g
      ..strokeCap = StrokeCap.round,
  );

  static void _fondo(Canvas l, double hor, Color cielo1, Color cielo2, Color arboles, Color suelo, int semilla, double radio) {
    const todo = Rect.fromLTWH(0, 0, w, h);
    l.drawRect(
      todo,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [cielo1, cielo2],
        ).createShader(todo),
    );
    for (var i = 0; i < 26; i++) {
      final r = radio * (.7 + .5 * math.sin(i * semilla * 1.7).abs());
      l.drawCircle(Offset(i * 40 - 20, hor - r * .35), r, Paint()..color = arboles);
    }
    l.drawRect(Rect.fromLTRB(0, hor - 1, w, h), Paint()..color = suelo);
  }

  static void _red(Canvas l, _Camara c, double x0, double x1, double y, double alto) {
    _suelo(l, c, x0, y - .9, x1, y, const Color(0x21000000));
    _poli(l, c, [(x0, y, .05), (x1, y, .05), (x1, y, alto), (x0, y, alto)], _malla.withValues(alpha: .32));
    final hilo = _malla.withValues(alpha: .35);
    for (var i = 1; i < 26; i++) {
      final x = x0 + (x1 - x0) * i / 26;
      _seg(l, c, (x, y, .05), (x, y, alto), hilo, .8);
    }
    for (var k = 1; k < 5; k++) {
      _seg(l, c, (x0, y, alto * k / 5), (x1, y, alto * k / 5), hilo, .8);
    }
    _poli(l, c, [(x0, y, alto - .09), (x1, y, alto - .09), (x1, y, alto), (x0, y, alto)], Colors.white);
    for (final x in [x0, x1]) {
      _seg(l, c, (x, y, 0), (x, y, alto + .08), const Color(0xFF26352F), 5);
    }
  }

  static void _bola(Canvas l, _Camara c, double x, double y, double z, double r) {
    final a = c(x, y, z), s = c(x - .25, y);
    final k = (c(x + r, y, z).dx - a.dx).abs() * 1.9;
    l.drawOval(Rect.fromCenter(center: s, width: k * 2.4, height: k * .9), Paint()..color = const Color(0x40000000));
    l.drawCircle(a, k, Paint()..color = const Color(0xFFDDEB4A));
    l.drawPath(
      Path()
        ..moveTo(a.dx - k * .8, a.dy - k * .4)
        ..relativeQuadraticBezierTo(k * .9, k * .7, k * 1.5, -k * .2),
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = k * .16,
    );
  }

  void _padel(Canvas l) {
    const a = 5.0, largo = 20.0;
    final c = noche
        ? _Camara((3.4, -5, 4.2), (-.5, 10, .9), 700, 300)
        : _Camara((-3.2, -5.2, 4.6), (.6, 10, .4), 700, 285);
    final hor = c(0, 400).dy;
    noche
        ? _fondo(l, hor, const Color(0xFF16283E), const Color(0xFF5C6E86), const Color(0xFF1D3333), const Color(0xFF3F4C4B), 3, 46)
        : _fondo(l, hor, const Color(0xFFA9CFE4), const Color(0xFFE8F3F4), const Color(0xFF7FA58F), const Color(0xFFC9D2CB), 3, 46);
    _suelo(l, c, -a, 0, a, largo, noche ? Ancho.azul : const Color(0xFF3A7DB5));
    _poli(l, c, [(-a, 0, 0), (-1, 0, 0), (-a, 14, 0)], const Color(0x12FFFFFF));
    for (final y in [3.05, 16.95]) {
      _raya(l, c, -a, y, a, y, .05);
    }
    _raya(l, c, 0, 3.05, 0, 16.95, .05);

    final cristal = noche ? const Color(0xFFCFE3EE) : const Color(0xFFEAF6FA);
    void pared((double, double) p, (double, double) q, int n) {
      const alto = 3.0, malla = 4.0;
      _P3 en(double t, double z) => (p.$1 + (q.$1 - p.$1) * t, p.$2 + (q.$2 - p.$2) * t, z);
      _poli(l, c, [en(0, 0), en(1, 0), en(1, alto), en(0, alto)], cristal.withValues(alpha: .34));
      for (var i = 0; i < n; i++) {
        final t = i / n;
        _poli(l, c, [en(t + .2 / n, 0), en(t + .5 / n, 0), en(t + .85 / n, alto), en(t + .55 / n, alto)], const Color(0x29FFFFFF));
      }
      for (var i = 0; i <= n; i++) {
        _seg(l, c, en(i / n, 0), en(i / n, malla), _poste, 3);
      }
      for (var j = 1; j < n * 5; j++) {
        _seg(l, c, en(j / (n * 5), alto), en(j / (n * 5), malla), _poste.withValues(alpha: .5), .8);
      }
      _seg(l, c, en(0, alto), en(1, alto), _poste.withValues(alpha: .8), 1.6);
      _seg(l, c, en(0, 3.5), en(1, 3.5), _poste.withValues(alpha: .8), .8);
      _seg(l, c, en(0, malla), en(1, malla), _poste, 3);
    }

    pared((-a, largo), (a, largo), 5);
    for (final x in [-a, a]) {
      pared((x, largo), (x, 16), 2);
      for (var y = 16.0; y >= 8; y -= .5) {
        _seg(l, c, (x, y, 0), (x, y, 3), _poste.withValues(alpha: .4), .8);
      }
      for (final z in [1.0, 2.0, 3.0]) {
        _seg(l, c, (x, 16, z), (x, 8, z), _poste.withValues(alpha: .6), z < 3 ? 1 : 2.5);
      }
    }
    if (noche) {
      for (final x in [-a - .3, a + .3]) {
        final p = c(x, largo, 6.2);
        _seg(l, c, (x, largo, 0), (x, largo, 6.2), _poste, 5);
        l
          ..drawCircle(p, 58, Paint()..color = const Color(0x38FFF3C4))
          ..drawCircle(p, 30, Paint()..color = const Color(0x59FFF3C4))
          ..drawRRect(
            RRect.fromRectAndRadius(Rect.fromCenter(center: p, width: 40, height: 15), const Radius.circular(3)),
            Paint()..color = const Color(0xFFFFFBE8),
          );
      }
    }
    _red(l, c, -a, a, 10, .92);
    _bola(l, c, 1.7, 7.4, 1.5, .11);
  }

  void _tenis(Canvas l) {
    const a = 5.485, i = 4.115, largo = 23.77, medio = largo / 2;
    final c = _Camara((-6.5, -8, 5.2), (.8, 11, .2), 720, 275);
    _fondo(l, c(0, 400).dy, const Color(0xFFB9D7E6), const Color(0xFFF1F2E6), const Color(0xFF7E9E78), const Color(0xFFB9694A), 2, 54);
    _poli(l, c, [(-40, 31, 0), (70, 31, 0), (70, 31, 2.4), (-40, 31, 2.4)], const Color(0xFF2F5F4C));
    for (var x = -39.0; x < 70; x += 3) {
      _seg(l, c, (x, 31, 0), (x, 31, 2.4), const Color(0xFF24493B), 2);
    }
    _suelo(l, c, -a, 0, a, largo, const Color(0xFFC9754F));
    for (final x in [-a, a, -i, i]) {
      _raya(l, c, x, 0, x, largo, .05);
    }
    for (final y in [0.0, largo]) {
      _raya(l, c, -a, y, a, y, .07);
    }
    for (final y in [medio - 6.4, medio + 6.4]) {
      _raya(l, c, -i, y, i, y, .05);
    }
    _raya(l, c, 0, medio - 6.4, 0, medio + 6.4, .05);
    _red(l, c, -a - .9, a + .9, medio, 1);
    _bola(l, c, 2.6, 7.6, 1.6, .13);
  }

  void _pickleball(Canvas l) {
    const a = 3.05, largo = 13.41, medio = largo / 2, k = 2.13;
    final c = _Camara((3.6, -4.6, 3.7), (-.5, 6.6, .1), 740, 280);
    _fondo(l, c(0, 400).dy, const Color(0xFFC5DEE3), const Color(0xFFF2F5EC), const Color(0xFF86A98B), const Color(0xFF7FA391), 4, 50);
    _poli(l, c, [(-25, 20, 0), (25, 20, 0), (25, 20, 1.3), (-25, 20, 1.3)], const Color(0xFFF4F1E6));
    _suelo(l, c, -a, 0, a, largo, const Color(0xFF2F7A5C));
    _suelo(l, c, -a, medio - k, a, medio + k, const Color(0xFFD9A35F));
    for (final x in [-a, a]) {
      _raya(l, c, x, 0, x, largo, .04);
    }
    for (final y in [0.0, largo, medio - k, medio + k]) {
      _raya(l, c, -a, y, a, y, .045);
    }
    _raya(l, c, 0, 0, 0, medio - k, .04);
    _raya(l, c, 0, medio + k, 0, largo, .04);
    _red(l, c, -a - .3, a + .3, medio, .9);
    _bola(l, c, -1.2, 4.6, 1.2, .1);
  }
}

/// La pista desde arriba con cada jugador en su sitio y los huecos libres marcados.
class PistaCenital extends StatelessWidget {
  const PistaCenital({
    super.key,
    required this.partido,
    required this.jugadores,
    this.alto = 236,
    this.ofrecerSitio = true,
    this.onJugador,
  });
  final Partido partido;

  /// Inscritos, en orden.
  final List<Jugador> jugadores;
  final double alto;

  /// Marca el primer hueco como «Tu sitio».
  final bool ofrecerSitio;
  final ValueChanged<Jugador>? onJugador;

  @override
  Widget build(BuildContext context) {
    final p = partido;
    final izq = (p.plazas / 2).ceil();
    // En pickleball los jugadores esperan detrás de la zona de no volea.
    final x = p.deporte == Disciplina.pickleball ? .17 : .32;
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(color: colorPista(p.deporte), borderRadius: BorderRadius.circular(22)),
      child: SizedBox(
        height: alto,
        child: CustomPaint(
          painter: _CenitalPainter(p.deporte),
          child: LayoutBuilder(
            builder: (context, c) => Stack(
              clipBehavior: Clip.none,
              children: [
                for (var i = 0; i < p.plazas; i++)
                  Positioned(
                    left: c.maxWidth * (i < izq ? x : 1 - x) - 50,
                    top: alto * ((i < izq ? i : i - izq) + .5) / (i < izq ? izq : p.plazas - izq) - 40,
                    width: 100,
                    height: 80,
                    child: _sitio(i),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _sitio(int i) {
    final j = i < jugadores.length ? jugadores[i] : null;
    final tuyo = j == null && ofrecerSitio && i == jugadores.length;
    final contenido = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (j != null)
          PlayerAvatar(nombre: j.nombre, fotoUrl: j.fotoUrl, tam: 50, fondo: Colors.white, tinta: const Color(0xFF0F5C42))
        else
          const HuecoLibre(tam: 50, color: Colors.white),
        const SizedBox(height: 5),
        Text(
          j?.nombrePila ?? (tuyo ? 'Tu sitio' : 'Libre'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Ancho.texto(13, peso: FontWeight.w600, color: Colors.white),
        ),
      ],
    );
    return j == null || onJugador == null
        ? contenido
        : InkWell(onTap: () => onJugador!(j), borderRadius: BorderRadius.circular(16), child: contenido);
  }
}

class _CenitalPainter extends CustomPainter {
  const _CenitalPainter(this.deporte);
  final Disciplina deporte;

  @override
  bool shouldRepaint(_CenitalPainter o) => o.deporte != deporte;

  @override
  void paint(Canvas canvas, Size s) {
    final fina = Paint()
      ..color = Colors.white.withValues(alpha: .6)
      ..strokeWidth = 2;
    void v(double x, [double y0 = 0, double y1 = 1]) =>
        canvas.drawLine(Offset(s.width * x, s.height * y0), Offset(s.width * x, s.height * y1), fina);
    void hz(double y, double x0, double x1) =>
        canvas.drawLine(Offset(s.width * x0, s.height * y), Offset(s.width * x1, s.height * y), fina);
    switch (deporte) {
      case Disciplina.padel:
        v(.15);
        v(.85);
        hz(.5, .15, .85);
      case Disciplina.tenis:
        hz(.125, 0, 1);
        hz(.875, 0, 1);
        v(.23, .125, .875);
        v(.77, .125, .875);
        hz(.5, .23, .77);
      case Disciplina.pickleball:
        v(.34);
        v(.66);
        hz(.5, 0, .34);
        hz(.5, .66, 1);
    }
    final gruesa = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    canvas
      ..drawRect((Offset.zero & s).deflate(1.5), gruesa)
      ..drawLine(Offset(s.width / 2, 0), Offset(s.width / 2, s.height), gruesa..strokeWidth = 4);
  }
}

/// Círculo de trazo discontinuo con un «+»: una plaza sin ocupar.
class HuecoLibre extends StatelessWidget {
  const HuecoLibre({super.key, this.tam = 38, this.color = Ancho.gris});
  final double tam;
  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _HuecoPainter(color),
    child: SizedBox.square(
      dimension: tam,
      child: Icon(Icons.add, size: tam * .45, color: color),
    ),
  );
}

class _HuecoPainter extends CustomPainter {
  const _HuecoPainter(this.color);
  final Color color;

  @override
  bool shouldRepaint(_HuecoPainter o) => o.color != color;

  @override
  void paint(Canvas canvas, Size s) {
    final n = (s.width / 3.2).round();
    final pincel = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    for (var i = 0; i < n; i++) {
      canvas.drawArc((Offset.zero & s).deflate(1), i * 2 * math.pi / n, math.pi / n, false, pincel);
    }
  }
}
