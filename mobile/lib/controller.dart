import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'api.dart';
import 'domain.dart';

const platform = MethodChannel('hydrosafe/device');

class Monitor extends ChangeNotifier {
  Monitor(this.repo, {int? start}) {
    now = start ?? _time();
    _demo = sim.seed(now);
    events = history(_demo);
  }
  static int _time() => DateTime.now().millisecondsSinceEpoch;
  final TankRepository repo;
  final sim = Simulator();
  Timer? _timer;
  bool _closed = false, _active = true;
  bool live = false, busy = false, loading = false;
  int _generation = 0, _next = 0, _offset = 0;
  late int now;
  double capacity = 20, calibration = 0;
  String _token = '', error = '';
  late List<Reading> _demo;
  List<Reading> _data = [];
  List<Event> events = [];
  bool get connected => _token.isNotEmpty;
  List<Reading> get rows => live ? _data : _demo;
  double get factor => live ? calibration : 72;
  Reading? get current => rows.lastOrNull;
  bool get stale =>
      live &&
      (error.isNotEmpty ||
          current == null ||
          now + _offset - current!.time > 10000);
  bool get locked => stale || busy;
  Future<void> init() async {
    try {
      final state = await platform.invokeMapMethod<String, String>('load');
      if (_closed) return;
      _token = state?['token'] ?? '';
      final prefs = state?['prefs'] ?? '';
      if (prefs.isNotEmpty) {
        final m = jsonDecode(prefs) as Map<String, dynamic>;
        capacity = (m['capacity'] as num).toDouble();
        calibration = (m['k'] as num).toDouble();
        live = m['live'] == true && connected;
      }
    } on PlatformException {
      error = 'Tidak dapat membuka penyimpanan. Simpan token kembali.';
    }
    if (_closed) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => tick(_time()));
    if (live) {
      events = [];
      unawaited(refresh());
    }
    notifyListeners();
  }

  void resume(bool active) {
    _active = active;
    if (!active) {
      _generation++;
      loading = false;
    }
    if (active) {
      _next = 0;
      tick(_time());
    }
  }

  void tick(int t) {
    if (_closed || !_active) return;
    now = t;
    if (!live) {
      final last = _demo.last;
      if (t - last.time >= 5000 || (!last.auto && last.on)) {
        _demo.add(sim.step(last, t));
        _demo.removeWhere((r) => r.time < t - dayMs);
        events = history(_demo);
      }
    } else if (!loading && t >= _next) {
      unawaited(refresh());
    }
    notifyListeners();
  }

  Future<void> refresh() async {
    if (!live || loading || !connected || _closed) return;
    final gen = _generation;
    loading = true;
    if (_data.isEmpty) notifyListeners();
    try {
      final b = await repo.fetch(_token, _data.lastOrNull?.time ?? 0);
      if (gen != _generation) return;
      now = _time();
      _offset = b.now - now;
      _data.removeWhere((r) => r.time < b.now - dayMs);
      _data.addAll(b.items);
      events = history(_data);
      error = '';
    } on UserError catch (e) {
      if (gen == _generation) error = e.message;
    } on Exception {
      if (gen == _generation) {
        error = 'Gagal membaca data. Periksa koneksi internet.';
      }
    } finally {
      if (gen == _generation) {
        loading = false;
        _next = _time() + (error.isEmpty ? 2000 : 10000);
        notifyListeners();
      }
    }
  }

  Future<void> _save() => platform.invokeMethod<void>(
    'prefs',
    jsonEncode({'capacity': capacity, 'k': calibration, 'live': live}),
  );
  Future<void> settings(double volume, double k) async {
    capacity = volume;
    calibration = k;
    notifyListeners();
    await _save();
  }

  Future<void> setToken(String value) async {
    await platform.invokeMethod<void>('token', value);
    if (_closed) return;
    _token = value;
    _data = [];
    await source(value.isNotEmpty);
  }

  Future<void> source(bool device) async {
    if (device && !connected) return;
    _generation++;
    live = device;
    loading = false;
    error = '';
    now = _time();
    _next = 0;
    _data = [];
    events = history(rows);
    notifyListeners();
    if (live) unawaited(refresh());
    await _save();
  }

  Future<String> command(String action) async {
    final r = current;
    if (r == null || locked || (live && _time() + _offset - r.time > 10000)) {
      return 'Tunggu data terbaru dari ESP32.';
    }
    if (action == '1' && !r.testAllowed || action == 'a' && !r.healthy) {
      return 'Periksa sensor dan mode pompa.';
    }
    if (!live) {
      _demo.add(sim.step(r, _time(), action: action));
      events = history(_demo);
      notifyListeners();
      return switch (action) {
        '1' => 'Tes simulasi 3 detik',
        'a' => 'Mode otomatis aktif',
        _ => 'Pompa simulasi berhenti',
      };
    }
    busy = true;
    notifyListeners();
    try {
      return await repo.send(_token, action);
    } on UserError catch (e) {
      return e.message;
    } on Exception {
      return 'Belum ada konfirmasi. Periksa kondisi pompa.';
    } finally {
      busy = false;
      _next = 0;
      if (!_closed) notifyListeners();
    }
  }

  Future<bool> export() async =>
      await platform.invokeMethod<bool>('csv', {
        'name': 'HydroSafe-${live ? "ESP32" : "Simulasi"}-$now.csv',
        'data': csv(rows, factor),
      }) ??
      false;
  @override
  void dispose() {
    _closed = true;
    _generation++;
    _timer?.cancel();
    super.dispose();
  }
}
