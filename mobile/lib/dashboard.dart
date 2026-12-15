import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'design.dart';
import 'domain.dart';
import 'controller.dart';

class Pump extends StatelessWidget {
  const Pump({super.key, required this.m, required this.send});
  final Monitor m;
  final ValueChanged<String> send;
  @override
  Widget build(BuildContext context) {
    final r = m.current, on = r?.on == true, auto = r?.auto;
    final status = m.stale
        ? 'Terputus'
        : r?.fault != noFault
        ? 'Gangguan'
        : on
        ? 'Menyala'
        : 'Mati';
    final k = m.factor;
    Widget choice(bool a, IconData icon, String label) => Expanded(
      child: TextButton(
        style: TextButton.styleFrom(
          minimumSize: const Size(0, 45),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          backgroundColor: auto == a ? white : null,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        onPressed: m.locked || a && r?.healthy != true
            ? null
            : () {
                if (a != auto) send(a ? 'a' : '0');
              },
        child: Semantics(
          selected: auto == a,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              children: [
                Icon(icon, size: 19, color: auto == a ? green : muted),
                space,
                words(label, 14, color: auto == a ? green : muted, weight: 700),
              ],
            ),
          ),
        ),
      ),
    );
    return panel(
      Column(
        children: [
          Row(
            children: [
              tile(Icons.wind_power_outlined),
              space,
              Expanded(child: title('Kontrol pompa')),
              badge(status, off: m.stale || !on),
            ],
          ),
          gap,
          Container(
            decoration: BoxDecoration(
              color: const Color(0xffeff4f2),
              borderRadius: BorderRadius.circular(14),
            ),
            padding: const EdgeInsets.all(4),
            child: Row(
              children: [
                choice(true, Icons.autorenew_rounded, 'Otomatis'),
                choice(false, Icons.pan_tool_outlined, 'Manual'),
              ],
            ),
          ),
          if (auto != false)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  children: [
                    const Icon(
                      Icons.vertical_align_bottom,
                      size: 17,
                      color: green,
                    ),
                    words(' Nyala ', 13, color: muted),
                    words('< 10%', 13, weight: 740),
                    const SizedBox(width: 34),
                    const Icon(
                      Icons.vertical_align_top,
                      size: 17,
                      color: Color(0xffed874a),
                    ),
                    words(' Mati ', 13, color: muted),
                    words('≥ 97%', 13, weight: 740),
                  ],
                ),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: m.locked || (!on && r?.testAllowed != true)
                      ? null
                      : () => send(on ? '0' : '1'),
                  icon: const Icon(Icons.power_settings_new),
                  label: Text(
                    on
                        ? 'Matikan pompa'
                        : r?.timed == true
                        ? 'Tes pompa 3 detik'
                        : 'Tes perlu firmware baru',
                  ),
                ),
              ),
            ),
          const Divider(height: 1),
          gap,
          Row(
            children: [
              Expanded(
                flex: 55,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.monitor_heart_outlined,
                          color: green,
                          size: 18,
                        ),
                        space,
                        Flexible(
                          child: words(
                            k > 0 ? 'Debit air' : 'Frekuensi aliran',
                            13,
                            color: muted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          words(
                            number(
                              r == null ? null : r.hz / (k == 0 ? 1 : k),
                              k > 0 ? 2 : 1,
                            ),
                            27,
                            weight: 770,
                            spacing: -1,
                          ),
                          words(k > 0 ? ' L/menit' : ' Hz', 13, color: muted),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                flex: 45,
                child: SizedBox(
                  height: 49,
                  child: CustomPaint(
                    painter: LinePainter(
                      m.rows.skip(math.max(0, m.rows.length - 35)).toList(),
                      true,
                      0,
                      mini: true,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class SensorChart extends StatefulWidget {
  const SensorChart({super.key, required this.m});
  final Monitor m;
  @override
  State<SensorChart> createState() => _ChartState();
}

class _ChartState extends State<SensorChart> {
  int hours = 1;
  bool flow = false;
  double? fraction;
  @override
  Widget build(BuildContext context) {
    final m = widget.m;
    final span = hours * 3600000, end = m.current?.time ?? m.now;
    final data = m.rows.where((r) => r.time >= end - span).toList();
    final div = m.factor > 0 ? m.factor : 1.0;
    final unit = flow
        ? m.factor > 0
              ? ' L/mnt'
              : ' Hz'
        : '%';
    final top = flow
        ? math.max(
            4.0,
            ((data.fold<double>(0, (mx, r) => math.max(mx, r.hz)) / div) / 4)
                    .ceil() *
                4.0,
          )
        : 100.0;
    Reading? near;
    if (fraction != null && data.isNotEmpty) {
      final time = end - (1 - fraction!) * span;
      near = data.reduce(
        (a, b) => (a.time - time).abs() < (b.time - time).abs() ? a : b,
      );
    }
    Widget pick(bool f, String label) => TextButton.icon(
      onPressed: () => setState(() {
        flow = f;
        fraction = null;
      }),
      icon: Icon(
        flow == f ? Icons.circle : Icons.circle_outlined,
        size: 12,
        color: flow == f ? (flow ? blue : accent) : muted,
      ),
      style: TextButton.styleFrom(padding: const EdgeInsets.only(right: 10)),
      label: words(label, 13, color: flow == f ? ink : muted),
    );
    return panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: title('Tren sensor')),
              DropdownButtonHideUnderline(
                child: DropdownButton<int>(
                  value: hours,
                  icon: const Icon(Icons.expand_more),
                  items: [1, 6, 12, 24]
                      .map(
                        (h) => DropdownMenuItem(
                          value: h,
                          child: words('$h jam terakhir ', 12),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setState(() {
                    hours = v ?? 1;
                    fraction = null;
                  }),
                ),
              ),
            ],
          ),
          Row(children: [pick(false, 'Level air'), pick(true, 'Debit air')]),
          if (data.isEmpty)
            words('Belum ada data sensor.', 14, color: muted)
          else ...[
            if (near != null)
              words(
                '${clock(near.time)}  ·  ${number(flow ? near.hz / div : near.level, flow ? 2 : 1)}$unit',
                13,
                color: green,
              ),
            const SizedBox(height: 10),
            Row(
              children: [
                SizedBox(
                  height: 165,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (int i = 4; i >= 0; i--)
                        words(
                          '${(top * i / 4).round()}${flow ? "" : "%"}',
                          11,
                          color: muted,
                        ),
                    ],
                  ),
                ),
                space,
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, box) {
                      void touch(Offset pos) => setState(
                        () => fraction = (pos.dx / box.maxWidth)
                            .clamp(0, 1)
                            .toDouble(),
                      );
                      return GestureDetector(
                        onTapDown: (d) => touch(d.localPosition),
                        onHorizontalDragUpdate: (d) => touch(d.localPosition),
                        child: SizedBox(
                          width: double.infinity,
                          height: 150,
                          child: CustomPaint(
                            painter: LinePainter(
                              data,
                              flow,
                              span,
                              scale: top * div,
                              selected: near,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Padding(
              padding: const EdgeInsets.only(left: 36),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (int i = 3; i >= 0; i--)
                    words(
                      clock(end - span * i ~/ 3, seconds: false),
                      11,
                      color: muted,
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class LinePainter extends CustomPainter {
  LinePainter(
    this.rows,
    this.flow,
    this.span, {
    this.scale = 100,
    this.mini = false,
    this.selected,
  });
  final List<Reading> rows;
  final int span;
  final bool flow, mini;
  final double scale;
  final Reading? selected;
  @override
  void paint(Canvas c, Size s) {
    if (rows.isEmpty) return;
    final color = flow && !mini ? blue : accent;
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = mini ? 2.1 : 2.6
      ..strokeJoin = StrokeJoin.round;
    final grid = Paint()
      ..color = line
      ..strokeWidth = 1;
    if (!mini) {
      for (int i = 0; i < 5; i++) {
        for (double x = 0; x < s.width; x += 7) {
          c.drawLine(
            Offset(x, i * s.height / 4),
            Offset(x + 3, i * s.height / 4),
            grid,
          );
        }
      }
    }
    final low = mini ? rows.map((r) => r.hz).reduce(math.min) : 0.0;
    final high = mini
        ? rows.map((r) => r.hz).reduce(math.max)
        : flow
        ? scale
        : 100.0;
    final fill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [color.withValues(alpha: .27), color.withValues(alpha: .01)],
      ).createShader(Offset.zero & s);
    Offset? mark;
    var path = Path();
    double? first;
    Offset? prev;
    void finish() {
      if (first == null || prev == null) return;
      final area = Path.from(path)
        ..lineTo(prev!.dx, s.height)
        ..lineTo(first!, s.height)
        ..close();
      c.drawPath(area, fill);
      c.drawPath(path, pen);
      path = Path();
      first = null;
      prev = null;
    }

    for (int i = 0; i < rows.length; i++) {
      final r = rows[i], v = flow ? r.hz : r.level;
      if (v == null || i > 0 && r.time - rows[i - 1].time > 60000) finish();
      if (v == null) continue;
      final x =
          s.width *
          (mini
              ? i / math.max(1, rows.length - 1)
              : 1 - (rows.last.time - r.time) / span);
      final y =
          s.height *
              (1 - (v - low) / math.max(1.0, high - low) * (mini ? 0.76 : 1)) -
          (mini ? 3 : 0);
      if (first == null) {
        first = x;
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
      prev = Offset(x, y);
      if (r == (selected ?? rows.last)) mark = prev;
    }
    finish();
    if (mark != null && !mini) {
      c.drawCircle(mark, 7, Paint()..color = color.withValues(alpha: .2));
      c.drawCircle(mark, 5, Paint()..color = white);
      c.drawCircle(mark, 3.6, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(LinePainter old) =>
      old.rows.lastOrNull != rows.lastOrNull ||
      old.span != span ||
      old.flow != flow ||
      old.selected != selected ||
      old.scale != scale;
}
