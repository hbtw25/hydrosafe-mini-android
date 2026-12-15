# HydroSafe Mini • Android

Aplikasi Flutter untuk memantau tangki air dan mengendalikan pompa ESP32. Aplikasi dan [dashboard web](https://hydrosafe-mini-iot.stephen-rubi-7906.chatgpt.site) menggunakan API privat dan database Cloudflare D1 yang sama.

[Unduh APK versi terbaru](https://github.com/hbtw25/hydrosafe-mini-android/releases/latest)

<img src="docs/dashboard.png" width="320" alt="Dashboard HydroSafe Mini dalam mode simulasi di Android 13">

## Pemakaian

1. Instal APK rilis pada Android 7.0 (API 24) atau lebih baru.
2. Aplikasi pertama kali membuka **Simulasi**. Grafik dan kontrol di mode ini hanya mengubah data di HP.
3. Untuk perangkat asli, pemilik situs membuka **Pengaturan** dan memasukkan token layanan Sites untuk HydroSafe Mini. Token disimpan terenkripsi menggunakan Android Keystore. Token memberi akses privat ke situs, jadi gunakan hanya pada perangkat tepercaya. Jangan membagikannya lewat chat, tangkapan layar atau repositori.
4. Pilih **ESP32 asli** lalu cek waktu data di **Perangkat**. Firmware HydroSafeCloud harus sudah tersambung ke internet. Jangan jalankan gateway lama bersamaan.
5. Isi kapasitas tangki dan hasil kalibrasi faktor K di tiap HP. Pengaturan ini disimpan lokal. Volume mengasumsikan luas penampang konstan. Tanpa K sensor asli tampil dalam Hz. Simulasi memakai K contoh 72.

## Fitur

- Level air, volume, jarak sensor, frekuensi aliran atau debit, status pompa, dan gangguan.
- Grafik 1, 6, 12, atau 24 jam yang dapat disentuh. Riwayat dapat difilter dan data dapat diekspor ke CSV dengan pemilih dokumen Android.
- Panel notifikasi di aplikasi selama penggunaan. Tidak ada push notification latar belakang.
- Mode otomatis mengikuti firmware, nyala di bawah 10% dan mati mulai 97%. Pilihan Manual menghentikan pompa dan menonaktifkan otomatis. Tes 3 detik memerlukan firmware dengan `timedManual`.
- Perintah fisik perlu konfirmasi dan dikunci saat data kedaluwarsa. Pengiriman perintah belum menandakan pompa bergerak. Periksa status terbaru dan awasi alat saat menguji. Aplikasi bukan alat penghentian darurat.

## Integrasi

```text
Flutter Android ─┐
                 ├─ HTTPS /api/tank ─ Cloudflare Worker ─ D1
Web browser ────┘             │
                         HydroSafeCloud
                            ESP32
```

Situs harus tetap privat khusus pemilik. Sites memverifikasi token layanan sebelum meneruskan permintaan. Android memakai GET dengan parameter `since` untuk telemetri serta POST untuk perintah. Aplikasi mengecek data baru sekitar dua detik sekali saat aktif. Tidak ada kredensial database langsung di APK. Lihat juga [kode Worker](../web/app/api/tank/route.ts) dan [firmware ESP32](../firmware/BACA-DULU.md).

## Pengembangan

Diuji dengan Flutter 3.50.3, Dart 3.14, Java 21 dan Android SDK 36.

```sh
flutter pub get
flutter analyze
flutter test
flutter run
flutter build apk --release
```

Hasil build berada di `build/app/outputs/flutter-apk/app-release.apk`. Untuk rilis bertanda tangan sendiri, siapkan `android/hydrosafe.jks` dengan alias `hydrosafe` dan `android/key.properties` berisi properti `password` yang sama untuk kunci dan keystore. Tanpa kedua berkas ini build pengembangan menggunakan tanda tangan debug. Pembaruan instalasi memerlukan kunci yang sama dengan rilis sebelumnya.

## Verifikasi

Pengujian otomatis mencakup logika pompa simulasi, data lama, perpindahan sumber ketika permintaan berlangsung, konversi CSV serta navigasi pada tiga lebar layar. APK terpasang di emulator Android 13. GET API privat berhasil dan POST dengan aksi tidak valid ditolak. Respons perangkat fisik belum diuji.
