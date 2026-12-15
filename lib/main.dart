import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'api.dart';
import 'controller.dart';
import 'design.dart';
import 'domain.dart';
import 'dashboard.dart';
import 'sections.dart';

void main() => runApp(const HydroApp());

class HydroApp extends StatefulWidget {
  const HydroApp({super.key});
  @override
  State<HydroApp> createState() => _HydroAppState();
}

class _HydroAppState extends State<HydroApp> {
  final api = TankApi();
  late final Monitor monitor;
  @override
  void initState() {
    super.initState();
    monitor = Monitor(api);
    unawaited(monitor.init());
  }

  @override
  void dispose() {
    monitor.dispose();
    api.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'HydroSafe Mini',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      fontFamily: 'Jakarta',
      scaffoldBackgroundColor: paper,
      colorScheme: ColorScheme.fromSeed(
        seedColor: green,
        primary: green,
        surface: white,
      ),
      dividerColor: line,
      dividerTheme: const DividerThemeData(color: line),
      iconTheme: const IconThemeData(color: ink),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: deep,
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: white,
        showDragHandle: true,
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: deep,
      ),
    ),
    home: Home(monitor: monitor),
  );
}

const labels = ['Dashboard', 'Riwayat', 'Perangkat', 'Pengaturan'];
const navIcons = [
  Icons.grid_view_rounded,
  Icons.history_rounded,
  Icons.memory_rounded,
  Icons.settings_outlined,
];

class Home extends StatefulWidget {
  const Home({super.key, required this.monitor});
  final Monitor monitor;
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver {
  Monitor get m => widget.monitor;
  int tab = 0, seen = 0;
  Kind? filter;
  final scroll = ScrollController();
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    scroll.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) =>
      m.resume(s == AppLifecycleState.resumed);
  void go(int i) {
    if (scroll.hasClients) scroll.jumpTo(0);
    setState(() {
      tab = i;
      filter = null;
    });
  }

  void message(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> run(Future<void> Function() action) async {
    try {
      await action();
    } on PlatformException {
      message('Operasi gagal. Periksa penyimpanan perangkat.');
    }
  }

  Future<void> changeSource() async {
    final choice = await showModalBottomSheet<bool>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              title('Sumber data'),
              gap,
              for (final active in [false, true])
                ListTile(
                  leading: tile(
                    active ? Icons.sensors : Icons.science_outlined,
                  ),
                  title: words(active ? 'ESP32 asli' : 'Simulasi', 16),
                  subtitle: words(
                    active ? 'Terhubung ke database web' : 'Data uji di HP ini',
                    13,
                    color: muted,
                  ),
                  trailing: m.live == active
                      ? const Icon(Icons.check_circle, color: green)
                      : null,
                  onTap: () => Navigator.pop(ctx, active),
                ),
            ],
          ),
        ),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice && !m.connected) {
      go(3);
      message('Masukkan token layanan untuk mengakses ESP32.');
      return;
    }
    await run(() => m.source(choice));
  }

  Future<void> send(String action) async {
    final live = m.live;
    if (live) {
      final yes = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Kontrol ESP32'),
          content: Text(switch (action) {
            'a' => 'Aktifkan mode otomatis pada perangkat asli?',
            '1' =>
              'Jalankan pompa selama 3 detik? Pastikan alat siap dan diawasi.',
            _ => 'Matikan pompa dan nonaktifkan mode otomatis?',
          }),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Konfirmasi'),
            ),
          ],
        ),
      );
      if (yes != true || !mounted || !m.live) return;
    }
    message(await m.command(action));
  }

  Future<void> notifications() async {
    setState(() => seen = m.now);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                title('Notifikasi'),
                gap,
                Feed(events: m.events.take(6).toList()),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget header() => Row(
    children: [
      const Expanded(
        child: Align(
          alignment: Alignment.centerLeft,
          child: FittedBox(fit: BoxFit.scaleDown, child: Logo()),
        ),
      ),
      TextButton(
        onPressed: changeSource,
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          backgroundColor: mint,
          minimumSize: const Size(0, 38),
        ),
        child: Row(
          children: [
            Icon(m.live ? Icons.sensors : Icons.science_outlined, size: 18),
            const SizedBox(width: 5),
            words(m.live ? 'ESP32' : 'Simulasi', 13, color: green, weight: 700),
            const Icon(Icons.expand_more, size: 18),
          ],
        ),
      ),
      IconButton(
        tooltip: 'Notifikasi',
        onPressed: notifications,
        icon: Badge(
          isLabelVisible: m.events.isNotEmpty && m.events.first.time > seen,
          backgroundColor: const Color(0xfffc7853),
          child: const Icon(Icons.notifications_none_rounded, size: 25),
        ),
      ),
    ],
  );
  Widget heading() => Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            words(
              tab == 0 ? 'Ringkasan sistem' : labels[tab],
              25,
              weight: 790,
              spacing: -1,
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 10,
              runSpacing: 4,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.calendar_today_outlined,
                      color: muted,
                      size: 14,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: words(date(m.now), 12, color: muted, weight: 520),
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.access_time_rounded,
                      size: 15,
                      color: muted,
                    ),
                    const SizedBox(width: 5),
                    words('${clock(m.now)} WIB', 12, color: muted, weight: 520),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
      if (tab < 2)
        IconButton.filled(
          tooltip: 'Ekspor CSV',
          onPressed: m.rows.isEmpty
              ? null
              : () => run(() async {
                  if (await m.export()) message('CSV tersimpan.');
                }),
          style: IconButton.styleFrom(
            backgroundColor: deep,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(13),
            ),
          ),
          icon: const Icon(
            Icons.file_download_outlined,
            color: white,
            size: 21,
          ),
        ),
    ],
  );
  List<Widget> content() => switch (tab) {
    0 => [
      TankCard(sample: m.current, capacity: m.capacity, stale: m.stale),
      gap,
      Pump(m: m, send: send),
      gap,
      SensorChart(key: ValueKey(m.live), m: m),
      gap,
      panel(
        Column(
          children: [
            Row(
              children: [
                Expanded(child: title('Aktivitas terbaru')),
                TextButton(
                  onPressed: () => go(1),
                  child: const Text('Lihat semua'),
                ),
              ],
            ),
            Feed(events: m.events.take(5).toList()),
          ],
        ),
      ),
    ],
    1 => [
      HistoryFilters(
        selected: filter,
        select: (v) => setState(() => filter = v),
      ),
      gap,
      ...historyItems(),
    ],
    2 => [DevicePage(m: m, source: changeSource)],
    _ => [Settings(m: m, message: message, run: run)],
  };
  Iterable<Widget> historyItems() {
    final items = m.events
        .where((e) => filter == null || filter == e.kind)
        .toList();
    if (items.isEmpty) {
      return [
        panel(
          words('Belum ada aktivitas dalam 24 jam terakhir.', 14, color: muted),
        ),
      ];
    }
    return [panel(Feed(events: items, withDate: true))];
  }

  Widget notice() {
    final r = m.current;
    String text = m.error;
    if (text.isEmpty) {
      text = m.loading && r == null
          ? 'Menghubungkan…'
          : r == null
          ? 'Belum ada data. Pastikan ESP32 sudah terhubung.'
          : m.stale
          ? 'Koneksi terputus. Data terakhir ${clock(r.time)} WIB.'
          : r.fault == noFault
          ? 'Menunggu pembacaan sensor.'
          : r.fault;
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xffffeedb),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Expanded(child: words(text, 13, color: const Color(0xff86430d))),
            IconButton(
              tooltip: 'Coba lagi',
              onPressed: m.loading ? null : m.refresh,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: m,
    builder: (context, _) => Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(64),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            color: white,
            border: Border(bottom: BorderSide(color: line)),
          ),
          child: SafeArea(
            bottom: false,
            child: Center(
              child: Container(
                constraints: const BoxConstraints(maxWidth: 640),
                padding: const EdgeInsets.only(left: 18, right: 6),
                child: header(),
              ),
            ),
          ),
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: RefreshIndicator(
              onRefresh: m.refresh,
              child: ListView(
                controller: scroll,
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 21, 16, 24),
                children: [
                  heading(),
                  const SizedBox(height: 19),
                  if (m.live && (m.stale || m.current?.healthy != true))
                    notice(),
                  ...content(),
                ],
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          color: white,
          border: Border(top: BorderSide(color: line)),
        ),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              for (int i = 0; i < 4; i++)
                Expanded(
                  child: Semantics(
                    selected: i == tab,
                    button: true,
                    child: InkWell(
                      onTap: () => go(i),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              navIcons[i],
                              color: tab == i ? green : muted,
                              size: 23,
                            ),
                            const SizedBox(height: 4),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: words(
                                labels[i],
                                12,
                                weight: i == tab ? 750 : 550,
                                color: tab == i ? green : muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
