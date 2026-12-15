import 'package:material_ui/material_ui.dart';

import 'design.dart';
import 'domain.dart';
import 'controller.dart';

class Feed extends StatelessWidget {
  const Feed({super.key, required this.events, this.withDate = false});
  final List<Event> events;
  final bool withDate;
  @override
  Widget build(BuildContext context) {
    if (events.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(10),
        child: words('Belum ada aktivitas.', 14, color: muted),
      );
    }
    return Column(children: [for (final e in events) _event(e)]);
  }

  Widget _event(Event e) {
    final (icon, color, bg) = switch (e.kind) {
      Kind.level => (Icons.water_drop_outlined, blue, const Color(0xffe9f3ff)),
      Kind.fault => (
        Icons.warning_amber_rounded,
        const Color(0xffae4b0b),
        const Color(0xfffff2dc),
      ),
      Kind.pump => (Icons.power_settings_new_rounded, green, mint),
      Kind.system => (
        Icons.wifi_rounded,
        const Color(0xff8051ca),
        const Color(0xfff1ebff),
      ),
    };
    final t = wib(e.time);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          tile(icon, color: color, bg: bg),
          space,
          Expanded(child: words(e.title, 13)),
          space,
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              words(clock(e.time), 12, color: muted),
              if (withDate)
                words('${two(t.day)}/${two(t.month)}', 11, color: muted),
            ],
          ),
        ],
      ),
    );
  }
}

class HistoryFilters extends StatelessWidget {
  const HistoryFilters({
    super.key,
    required this.selected,
    required this.select,
  });
  final Kind? selected;
  final ValueChanged<Kind?> select;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      title('24 jam terakhir'),
      const SizedBox(height: 8),
      Wrap(
        spacing: 7,
        children: [
          for (final entry in <Kind?, String>{
            null: 'Semua',
            Kind.pump: 'Pompa',
            Kind.level: 'Level air',
            Kind.fault: 'Gangguan',
          }.entries)
            ChoiceChip(
              label: words(
                entry.value,
                12,
                color: entry.key == selected ? green : muted,
              ),
              selected: entry.key == selected,
              backgroundColor: white,
              selectedColor: mint,
              showCheckmark: false,
              side: const BorderSide(color: line),
              onSelected: (_) => select(entry.key),
            ),
        ],
      ),
    ],
  );
}

class DevicePage extends StatelessWidget {
  const DevicePage({super.key, required this.m, required this.source});
  final Monitor m;
  final VoidCallback source;
  @override
  Widget build(BuildContext context) {
    final r = m.current;
    final info = <String, String>{
      'Pengendali': 'ESP32 DOIT DevKit V1',
      'Sensor jarak': 'HC-SR04 · GPIO 26 / 27',
      'Sensor aliran': 'ZJ-S401 · GPIO 33',
      'Pompa': 'DC 3–5 V · GPIO 23',
      'LCD 1602': 'I²C · GPIO 21 / 22',
      'Data terakhir': r == null ? '—' : '${clock(r.time)} WIB',
    };
    return Column(
      children: [
        panel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  tile(Icons.memory_rounded),
                  space,
                  Expanded(child: title('HydroSafe Mini')),
                ],
              ),
              gap,
              words(
                !m.live
                    ? 'Simulasi di HP ini'
                    : m.stale
                    ? 'Menunggu koneksi ESP32'
                    : r?.direct == true
                    ? 'ESP32 terhubung langsung lewat HTTPS'
                    : 'Terhubung melalui gateway',
                14,
                color: m.stale ? muted : green,
              ),
              gap,
              for (final e in info.entries) ...[
                const Divider(),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(
                    children: [
                      Expanded(flex: 4, child: words(e.key, 13, color: muted)),
                      Expanded(
                        flex: 6,
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: words(e.value, 13, weight: 700),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              gap,
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: source,
                  icon: const Icon(Icons.swap_horiz),
                  label: const Text('Ganti sumber data'),
                ),
              ),
            ],
          ),
        ),
        gap,
        panel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              title('Koneksi internet'),
              gap,
              words(
                'Pasang firmware HydroSafeCloud dan hubungkan ESP32 ke Wi-Fi 2,4 GHz melalui Setup.html.',
                14,
                color: muted,
              ),
              gap,
              words(
                'Masukkan token layanan di Pengaturan lalu pilih ESP32 asli. HP dan ESP32 bisa memakai jaringan berbeda.',
                14,
                color: muted,
              ),
              gap,
              words(
                'Saat koneksi putus, kontrol lokal tetap berjalan. Perintah jarak jauh menunggu data terbaru.',
                14,
                color: muted,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class Settings extends StatefulWidget {
  const Settings({
    super.key,
    required this.m,
    required this.message,
    required this.run,
  });
  final Monitor m;
  final ValueChanged<String> message;
  final Future<void> Function(Future<void> Function()) run;
  @override
  State<Settings> createState() => _SettingsState();
}

class _SettingsState extends State<Settings> {
  final secret = TextEditingController();
  late final capacity = TextEditingController(
    text: widget.m.capacity.toString(),
  );
  late final k = TextEditingController(
    text: widget.m.calibration == 0 ? '' : widget.m.calibration.toString(),
  );
  @override
  void dispose() {
    secret.dispose();
    capacity.dispose();
    k.dispose();
    super.dispose();
  }

  Widget input(String name, TextEditingController text, {bool token = false}) =>
      TextField(
        controller: text,
        obscureText: token,
        enableSuggestions: false,
        autocorrect: false,
        keyboardType: token
            ? TextInputType.visiblePassword
            : const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: name,
          labelStyle: type(14, color: muted),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
  void save() {
    final cap = double.tryParse(capacity.text.replaceAll(',', '.'));
    final factor = k.text.trim().isEmpty
        ? 0.0
        : double.tryParse(k.text.replaceAll(',', '.'));
    if (cap == null ||
        !cap.isFinite ||
        cap < .1 ||
        cap > 100000 ||
        factor == null ||
        !factor.isFinite ||
        factor < 0 ||
        (factor > 0 && factor < .001)) {
      widget.message('Periksa kapasitas dan faktor K.');
      return;
    }
    widget.run(() async {
      await widget.m.settings(cap, factor);
      widget.message('Pengaturan disimpan di HP ini.');
    });
  }

  void connect() {
    final value = secret.text.trim();
    if (!RegExp(r'^[a-zA-Z0-9_.~+/=-]{32,128}$').hasMatch(value)) {
      widget.message('Periksa format token layanan.');
      return;
    }
    FocusScope.of(context).unfocus();
    widget.run(() async {
      secret.clear();
      await widget.m.setToken(value);
      widget.message('Token tersimpan. Memeriksa koneksi…');
    });
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      panel(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                tile(Icons.lock_outline),
                space,
                Expanded(child: title('Akses situs privat')),
              ],
            ),
            gap,
            words(
              'Gunakan token layanan Sites milik pemilik HydroSafe Mini. Token dienkripsi dengan Android Keystore. Jangan bagikan token.',
              13,
              color: muted,
            ),
            gap,
            input(
              widget.m.connected
                  ? 'Ganti token layanan'
                  : 'Token layanan Sites',
              secret,
              token: true,
            ),
            gap,
            Wrap(
              spacing: 6,
              children: [
                FilledButton(
                  onPressed: connect,
                  child: const Text('Hubungkan'),
                ),
                if (widget.m.connected)
                  TextButton(
                    onPressed: () => widget.run(() async {
                      await widget.m.setToken('');
                      widget.message('Token dihapus. Mode simulasi aktif.');
                    }),
                    child: const Text('Hapus token'),
                  ),
              ],
            ),
          ],
        ),
      ),
      gap,
      panel(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            title('Tangki & sensor'),
            gap,
            input('Kapasitas tangki (liter)', capacity),
            gap,
            input('Faktor K (Hz per L/menit)', k),
            gap,
            words(
              'Kosongkan K untuk melihat Hz. Simulasi memakai K contoh 72. Volume dihitung dengan asumsi penampang tangki tetap.',
              13,
              color: muted,
            ),
            gap,
            FilledButton.icon(
              onPressed: save,
              icon: const Icon(Icons.check_rounded),
              label: const Text('Simpan pengaturan'),
            ),
          ],
        ),
      ),
      gap,
      words('HydroSafe Mini  ·  1.0.0', 12, color: muted),
    ],
  );
}
