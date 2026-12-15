import 'dart:math' as math;

const noFault = 'TIDAK ADA';
const dayMs = 86400000;
String number(num? value, [int digits = 1]) =>
    value?.toStringAsFixed(digits).replaceAll('.', ',') ?? '—';
DateTime wib(int time) => DateTime.fromMillisecondsSinceEpoch(
  time,
  isUtc: true,
).add(const Duration(hours: 7));
String two(int n) => n.toString().padLeft(2, '0');
String clock(int t, {bool seconds = true}) {
  final d = wib(t);
  return '${two(d.hour)}:${two(d.minute)}${seconds ? ':${two(d.second)}' : ''}';
}

String date(int t) {
  final d = wib(t);
  const days = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];
  const months = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];
  return '${days[d.weekday - 1]}, ${d.day} ${months[d.month - 1]} ${d.year}';
}

class Reading {
  const Reading(
    this.time,
    this.level,
    this.distance,
    this.hz,
    this.on,
    this.auto, {
    this.fault = noFault,
    this.timed = true,
    this.direct = false,
  });
  final int time;
  final double? level, distance;
  final double hz;
  final bool on, auto, timed, direct;
  final String fault;
  bool get healthy => fault == noFault && level != null;
  bool get testAllowed =>
      healthy && !on && !auto && timed && (level ?? 100) < 97;
  factory Reading.fromJson(Map<String, dynamic> m) => Reading(
    m['time'] as int,
    (m['levelPercent'] as num?)?.toDouble(),
    (m['distanceCm'] as num?)?.toDouble(),
    (m['flowHz'] as num).toDouble(),
    m['pumpOn'] as bool,
    m['automatic'] as bool,
    fault: m['fault'] as String,
    timed: m['timedManual'] == true,
    direct: m['direct'] == true,
  );
  factory Reading.demo(int time, double level, bool on, bool auto) => Reading(
    time,
    level,
    21.4 - level * .164,
    on
        ? (174 + 8 * math.sin(time / 3700) + 4 * math.sin(time / 806))
              .roundToDouble()
        : 0,
    on,
    auto,
  );
}

class Simulator {
  int stopAt = 0;
  List<Reading> seed(int now) => List.generate(2881, (i) {
    final t = i - 2880, p = (t + 43) % 124;
    final on = p < 60;
    final level = on ? 9 + 88 * p / 60 : 97 - 88 * (p - 60) / 64;
    return Reading.demo(
      now + t * 30000,
      (level + math.sin(p * .41) * 1.6 + math.sin(p * .2) * 3.5)
          .clamp(9, 97)
          .roundToDouble(),
      on,
      true,
    );
  });
  Reading step(Reading r, int now, {String? action}) {
    final level =
        ((r.level ?? 0) +
                (r.on ? 0.05 : -.046) * (now - r.time).clamp(0, 10000) / 1000)
            .clamp(0, 97)
            .toDouble();
    if (action == '1' && r.testAllowed) {
      stopAt = now + 3000;
      return Reading.demo(now, level, true, false);
    }
    if (action == '0') {
      stopAt = 0;
      return Reading.demo(now, level, false, false);
    }
    final auto = action == 'a' || r.auto;
    final on =
        level < 97 && (auto ? (level < 10 || r.on) : r.on && now < stopAt);
    return Reading.demo(now, level, on, auto);
  }
}

enum Kind { level, pump, fault, system }

typedef Event = ({int time, String title, Kind kind});
List<Event> history(List<Reading> rows) {
  final result = <Event>[];
  Reading? last;
  for (final r in rows) {
    void add(String title, Kind kind) =>
        result.add((time: r.time, title: title, kind: kind));
    if (last == null || r.time - last.time > 60000) {
      add('Sistem terhubung', Kind.system);
    }
    if (last != null) {
      if (r.auto != last.auto) {
        add(r.auto ? 'Mode otomatis aktif' : 'Mode manual aktif', Kind.pump);
      }
      if (r.on != last.on) {
        add(r.on ? 'Pompa menyala' : 'Pompa berhenti', Kind.pump);
      }
      final a = last.level, b = r.level;
      if (a != null && b != null) {
        if (a >= 10 && b < 10) add('Level air di bawah 10%', Kind.level);
        for (final n in [50, 97]) {
          if (a < n && b >= n) add('Level air mencapai $n%', Kind.level);
        }
      }
    }
    if (r.fault != last?.fault && (last != null || r.fault != noFault)) {
      add(r.fault == noFault ? 'Sensor kembali normal' : r.fault, Kind.fault);
    }
    last = r;
  }
  return result.reversed.toList();
}

String csv(List<Reading> rows, double factor) {
  final out = StringBuffer(
    'Waktu ISO,Level (%),Jarak (cm),Frekuensi (Hz),Debit (L/min),Pompa,Mode,Gangguan\r\n',
  );
  for (final r in rows) {
    out.writeln(
      [
        DateTime.fromMillisecondsSinceEpoch(
          r.time,
          isUtc: true,
        ).toIso8601String(),
        r.level?.toStringAsFixed(1) ?? '',
        r.distance?.toStringAsFixed(2) ?? '',
        r.hz,
        factor > 0 ? (r.hz / factor).toStringAsFixed(2) : '',
        r.on ? 'ON' : 'OFF',
        r.auto ? 'Auto' : 'Manual',
        r.fault.replaceAll(RegExp('[^a-zA-Z ]'), ''),
      ].join(','),
    );
  }
  return out.toString();
}
