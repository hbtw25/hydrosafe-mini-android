import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'domain.dart';

const ink = Color(0xff102e2a),
    muted = Color(0xff546e6a),
    green = Color(0xff007d5e),
    mint = Color(0xffddfaef),
    accent = Color(0xff03b686),
    paper = Color(0xfff4f8f7),
    line = Color(0xffdfeae6),
    white = Colors.white,
    deep = Color(0xff083e35),
    blue = Color(0xff2474db);
TextStyle type(
  double size, {
  Color color = ink,
  int weight = 600,
  double spacing = 0,
}) => TextStyle(
  fontFamily: 'Jakarta',
  fontSize: size,
  color: color,
  height: 1.32,
  letterSpacing: spacing,
  fontVariations: [FontVariation('wght', weight.toDouble())],
);
Widget words(
  String text,
  double size, {
  Color color = ink,
  int weight = 600,
  double spacing = 0,
}) => Text(
  text,
  style: type(size, color: color, weight: weight, spacing: spacing),
);
const gap = SizedBox(height: 16), space = SizedBox(width: 8);
Widget title(String text) => words(text, 17, weight: 760, spacing: -.5);
Widget panel(Widget child, {double padding = 18}) => Container(
  width: double.infinity,
  padding: EdgeInsets.all(padding),
  decoration: BoxDecoration(
    color: white,
    borderRadius: BorderRadius.circular(22),
    border: Border.all(color: line),
    boxShadow: const [
      BoxShadow(color: Color(0x04133e35), offset: Offset(0, 3), blurRadius: 6),
    ],
  ),
  child: child,
);
Widget tile(IconData icon, {Color color = green, Color bg = mint}) => Container(
  decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
  width: 38,
  height: 38,
  child: Icon(icon, size: 21, color: color),
);
Widget badge(String label, {bool dark = false, bool off = false}) {
  final c = dark
      ? const Color(0xff95ffe0)
      : off
      ? muted
      : green;
  return Container(
    decoration: BoxDecoration(
      color: dark
          ? const Color(0x2613db9c)
          : off
          ? paper
          : mint,
      borderRadius: BorderRadius.circular(20),
    ),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.circle,
          size: 7,
          color: dark
              ? c
              : off
              ? muted
              : accent,
        ),
        const SizedBox(width: 6),
        words(label, 12, color: c, weight: 730),
      ],
    ),
  );
}

class Logo extends StatelessWidget {
  const Logo({super.key});
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      const CustomPaint(size: Size(30, 33), painter: DropPainter()),
      const SizedBox(width: 5),
      words('Hydro', 20, weight: 800, spacing: -1),
      words('Safe', 20, color: green, weight: 800, spacing: -1),
    ],
  );
}

class DropPainter extends CustomPainter {
  const DropPainter();
  @override
  void paint(Canvas c, Size s) {
    c.scale(s.width / 42, s.height / 46);
    c.drawPath(
      Path()
        ..moveTo(21, 1)
        ..cubicTo(18, 6, 3, 19, 3, 28)
        ..cubicTo(3, 51, 39, 51, 39, 28)
        ..cubicTo(39, 19, 24, 6, 21, 1),
      Paint()..color = const Color(0xff009770),
    );
    c.drawPath(
      Path()
        ..moveTo(8, 26)
        ..quadraticBezierTo(13, 20, 22, 25)
        ..quadraticBezierTo(30, 30, 34, 24)
        ..quadraticBezierTo(31, 35, 21, 30)
        ..quadraticBezierTo(14, 25, 8, 29),
      Paint()..color = white,
    );
    c.drawPath(
      Path()
        ..moveTo(10, 32)
        ..quadraticBezierTo(14, 29, 21, 33)
        ..quadraticBezierTo(28, 37, 32, 33)
        ..quadraticBezierTo(22, 46, 10, 32),
      Paint()..color = const Color(0xff82ffcf),
    );
  }

  @override
  bool shouldRepaint(DropPainter old) => false;
}

class TankCard extends StatelessWidget {
  const TankCard({
    super.key,
    required this.sample,
    required this.capacity,
    required this.stale,
  });
  final Reading? sample;
  final double capacity;
  final bool stale;
  @override
  Widget build(BuildContext context) {
    final level = sample?.level;
    final state = stale
        ? 'Terputus'
        : level == null
        ? 'Menunggu'
        : sample?.fault != noFault
        ? 'Gangguan'
        : level >= 97
        ? 'Penuh'
        : level < 10
        ? 'Rendah'
        : 'Normal';
    return ClipRRect(
      borderRadius: BorderRadius.circular(23),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(.55, -.18),
            radius: 1.03,
            colors: [Color(0xff096f5a), Color(0xff073e35), Color(0xff062e2b)],
          ),
        ),
        child: CustomPaint(
          painter: const GridPainter(),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 9, 8, 17),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      flex: 44,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.waves_rounded,
                                size: 22,
                                color: Color(0xff6afed1),
                              ),
                              space,
                              Flexible(
                                child: words('Level air', 15, color: white),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                words(
                                  number(level, 0),
                                  56,
                                  color: white,
                                  weight: 730,
                                  spacing: -2,
                                ),
                                words(
                                  ' %',
                                  30,
                                  color: const Color(0xff63f8ce),
                                  weight: 650,
                                  spacing: -1,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: badge(state, dark: true),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 56,
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(end: level ?? 0),
                        duration: const Duration(milliseconds: 650),
                        builder: (_, v, _) => SizedBox(
                          height: 174,
                          child: CustomPaint(painter: GlassTank(v)),
                        ),
                      ),
                    ),
                  ],
                ),
                const Padding(
                  padding: EdgeInsets.only(right: 12, bottom: 12),
                  child: Divider(color: Color(0x38ffffff), height: 10),
                ),
                Row(
                  children: [
                    Expanded(
                      child: _metric(
                        'Volume air',
                        level == null ? null : level * capacity / 100,
                        'L',
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 40,
                      color: const Color(0x38ffffff),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(left: 22),
                        child: _metric('Jarak sensor', sample?.distance, 'cm'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _metric(String label, double? value, String unit) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      words(label, 12, color: const Color(0xffbce4da), weight: 500),
      const SizedBox(height: 3),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            words(number(value), 21, color: white, weight: 730),
            words(' $unit', 14, color: white),
          ],
        ),
      ),
    ],
  );
}

class GridPainter extends CustomPainter {
  const GridPainter();
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = const Color(0x0ca8ffea)
      ..strokeWidth = .7;
    for (double x = 0; x < s.width; x += 24) {
      c.drawLine(Offset(x, 0), Offset(x, s.height), p);
    }
    for (double y = 0; y < s.height; y += 24) {
      c.drawLine(Offset(0, y), Offset(s.width, y), p);
    }
  }

  @override
  bool shouldRepaint(GridPainter old) => false;
}

class GlassTank extends CustomPainter {
  GlassTank(this.level);
  final double level;
  @override
  void paint(Canvas c, Size s) {
    final scale = math.min(s.width / 340, s.height / 320);
    c.translate((s.width - scale * 340) / 2, (s.height - scale * 320) / 2);
    c.scale(scale);
    Paint solid(int color) => Paint()..color = Color(color);
    Paint edge(int color, [double w = 1.5]) => solid(color)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w;
    void oval(double y, double rx, double ry, Paint p) => c.drawOval(
      Rect.fromCenter(center: Offset(145, y), width: rx * 2, height: ry * 2),
      p,
    );
    Path body(double left, double right, double top, double bottom) => Path()
      ..moveTo(left, top)
      ..lineTo(left, bottom)
      ..cubicTo(left, bottom + 33, right, bottom + 33, right, bottom)
      ..lineTo(right, top);
    oval(
      283,
      111,
      13,
      solid(0x9910ffbd)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );
    oval(270, 110, 27, solid(0xff083e36));
    final jar = body(35, 255, 43, 267);
    c.drawPath(jar, solid(0x226fffe6));
    c.drawPath(jar, edge(0xbad8fff8, 2));
    final y = 259 - level * 2.13;
    if (level > 0) {
      final liquid = body(41, 249, y, 260)..close();
      final rect = Rect.fromLTRB(41, y, 249, 285);
      c.drawPath(
        liquid,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xff2ef8bf), Color(0xff00bc97), Color(0xff008471)],
          ).createShader(rect),
      );
      c.drawPath(
        liquid,
        Paint()
          ..shader = const LinearGradient(
            colors: [
              Color(0x99006458),
              Color(0x663ffff8),
              Color(0x1100ffb0),
              Color(0x55002425),
              Color(0x8819ffdf),
            ],
            stops: [0, .09, .35, .92, 1],
          ).createShader(rect),
      );
      c.save();
      c.clipPath(liquid);
      for (int i = 0; i < 51; i++) {
        c.drawCircle(
          Offset(50 + (i * 79 % 190).toDouble(), y + 9 + i * 41 % 192),
          i % 7 == 0 ? 2.8 : 1.4,
          solid(0x99cdfff5),
        );
      }
      c.restore();
      oval(
        y,
        104,
        23,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xffaaffeb), Color(0xff27e7ae)],
          ).createShader(Rect.fromLTRB(41, y - 23, 249, y + 23)),
      );
      oval(y, 104, 23, edge(0xffc4fff1, 2));
      c.drawPath(
        Path()
          ..moveTo(42, y)
          ..cubicTo(132, y + 36, 171, y - 42, 248, y),
        edge(0xccffffff, 2),
      );
    }
    c.drawPath(
      jar,
      Paint()
        ..shader = const LinearGradient(
          colors: [
            Color(0x99e7fffe),
            Color(0x12ffffff),
            Color(0x66ffffff),
            Color(0x0dffffff),
            Color(0x01ffffff),
            Color(0x44ffffff),
            Color(0x11ffffff),
            Color(0x88ffffff),
          ],
          stops: [0, .03, .08, .18, .73, .92, .97, 1],
        ).createShader(const Rect.fromLTWH(35, 42, 220, 246)),
    );
    oval(43, 110, 26, edge(0xccffffff, 2.5));
    oval(43, 105, 21, edge(0x99ffffff));
    oval(43, 109, 24, solid(0x21eaffff));
    for (final x in [52.0, 60.0, 237.0]) {
      c.drawLine(
        Offset(x, 63),
        Offset(x, 270),
        edge(0x66ffffff, x == 52 ? 5 : 2),
      );
    }
    c.drawPath(
      Path()
        ..moveTo(36, 261)
        ..cubicTo(36, 295, 254, 295, 254, 261),
      edge(0xccffffff, 2),
    );
    for (int i = 0; i <= 20; i++) {
      final h = 46 + i * 10.65;
      c.drawLine(
        Offset(264, h),
        Offset(i % 5 == 0 ? 277 : 270, h),
        edge(0xb6ebfffb),
      );
      if (i % 5 == 0) {
        final text = TextPainter(
          text: TextSpan(
            text: '${100 - i * 5}%',
            style: type(17, color: white, weight: 530),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        text.paint(c, Offset(282, h - text.height / 2));
        text.dispose();
      }
    }
  }

  @override
  bool shouldRepaint(GlassTank old) => old.level != level;
}
