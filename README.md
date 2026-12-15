# HydroSafe Mini

Sistem pemantauan level air dan kendali pompa berbasis ESP32 untuk tugas besar IoT. Aplikasi Flutter dan dashboard web menggunakan API dan database Cloudflare D1 yang sama.

[Dashboard privat](https://hydrosafe-mini-iot.stephen-rubi-7906.chatgpt.site) · [Unduh APK Android](https://github.com/hbtw25/hydrosafe-mini-android/releases/tag/v1.0.0) · [Panduan pemasangan ESP32](firmware/BACA-DULU.md)

![Dashboard HydroSafe Mini dalam simulasi](docs/dashboard-web.png)

## Struktur proyek

| Folder | Isi | Mulai dari |
| --- | --- | --- |
| [mobile](mobile/) | Aplikasi Flutter untuk Android | [Panduan Android](mobile/README.md) dan [main.dart](mobile/lib/main.dart) |
| [web](web/) | Dashboard React, API HTTPS dan migrasi D1 | [Panduan web](web/README.md), [API](web/app/api/tank/route.ts) dan [skema SQL](web/drizzle/0000_tank.sql) |
| [firmware](firmware/) | Program DOIT ESP32 DEVKIT V1 serta konfigurasi USB | [Sketch](firmware/HydroSafeCloud/HydroSafeCloud.ino), [koneksi HTTPS](firmware/HydroSafeCloud/CloudLink.h) dan [Setup.html](firmware/Setup.html) |

## Cara mencoba

1. Buka dashboard atau pasang APK. Pilih **Simulasi** untuk mencoba kontrol, grafik, riwayat 24 jam dan ekspor CSV. Simulasi berjalan terpisah di setiap perangkat.
2. Untuk data asli, ikuti panduan ESP32. Buka Setup.html dari salinan lokal menggunakan Chrome atau Edge di komputer. Setelah pemasangan, ESP32 cukup mendapat daya dan Wi-Fi 2,4 GHz dengan internet.
3. Pilih **ESP32 asli**. Pastikan waktu pembacaan berubah. Aplikasi Android membutuhkan token layanan situs privat dari pemilik. Kalibrasi kapasitas tangki dan faktor K di masing-masing klien.

## Alur data

```mermaid
flowchart LR
  sensor["HC-SR04 dan ZJ-S401"] --> esp["ESP32"]
  esp --> pompa["Pompa dan LCD"]
  esp <-->|HTTPS| api["API /api/tank"]
  web["Web"] <--> api
  app["Android"] <--> api
  api <--> db[("Cloudflare D1")]
```

ESP32 mengirim telemetri dan mengambil perintah dari respons API. Kendali otomatis di board memakai ambang nyala di bawah 10% dan mati pada 97%. Perintah jarak jauh kedaluwarsa dalam 5 detik. Saat internet putus, kontrol lokal tetap berjalan.

## Pengembangan dan akses

Jalankan perintah pengembangan dari folder setiap komponen. Perubahan di GitHub perlu diterapkan terpisah ke situs, APK atau board. Tag v1.0.0 menyimpan rilis Android awal. Gunakan cabang main untuk memperoleh ketiga komponen.

Pertahankan akses situs khusus pemilik. Autentikasi perangkat dan Android bergantung pada pemeriksaan akses layanan oleh Sites. Jangan menyimpan token, kredensial Wi-Fi, file .env atau kunci penandatanganan di Git. Riwayat sensor produksi tidak disertakan.

APK sudah diuji pada emulator dan firmware sudah dikompilasi. Pengujian ujung ke ujung dengan board dan pompa asli masih diperlukan.
