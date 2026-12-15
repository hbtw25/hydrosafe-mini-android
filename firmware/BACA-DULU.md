# HydroSafe Mini • ESP32 langsung ke internet

Paket khusus **DOIT ESP32 DEVKIT V1** (ESP32 klasik). Dashboard privat di https://hydrosafe-mini-iot.stephen-rubi-7906.chatgpt.site dapat dibuka dari jaringan lain menggunakan akun pemilik. Jangan ubah situs menjadi publik.

ESP32 → Wi-Fi 2,4 GHz → HTTPS → API dan database dashboard. Respons API membawa perintah pompa. Tidak perlu laptop menyala, gateway Node.js, alamat IP tetap, atau port forwarding. Perangkat tetap memerlukan listrik dan Wi-Fi dengan internet. Jangan menjalankan gateway lama atau dua board untuk situs ini bersamaan.

## 1. Pasang firmware sekali

1. Buka folder firmware dari salinan lokal repositori. Pastikan board sesuai. Simpan salinan sketch lama. Unggah akan mengganti program ESP32. Lepaskan daya pompa selama pemasangan, pengujian awal, dan kalibrasi. Mode otomatis aktif setelah restart jika konfigurasi dan kalibrasi valid.
2. Hubungkan board melalui kabel USB data. Di Arduino IDE gunakan Boards Manager **esp32 by Espressif Systems 3.3.12** dan Library Manager **hd44780 by Bill Perry 1.3.2**. Pilih **DOIT ESP32 DEVKIT V1** serta port USB yang sesuai.
3. Buka HydroSafeCloud/HydroSafeCloud.ino bersama CloudLink.h dalam satu folder. Klik Upload. Tidak perlu wifi_config.h atau dashboard_page.h dari versi lama.
4. Alternatif dengan Arduino CLI dari folder firmware setelah core dan library terpasang. Ganti COM5 dengan port board yang benar.

```sh
arduino-cli compile --fqbn esp32:esp32:esp32doit-devkit-v1 HydroSafeCloud
arduino-cli upload --fqbn esp32:esp32:esp32doit-devkit-v1 --port COM5 HydroSafeCloud
```

## 2. Sambungkan Wi-Fi dan layanan privat

1. Tutup Serial Monitor, lalu buka **Setup.html** di Chrome atau Edge desktop. Halaman ini bekerja secara lokal dengan Web Serial. Gunakan komputer dan ESP32 tepercaya.
2. Isi SSID dan sandi Wi-Fi 2,4 GHz. Pemilik situs memasukkan token akses layanan Sites (SIWC bypass) untuk HydroSafe Mini. Ini bukan sandi ChatGPT, token Git, atau API key OpenAI. Jika token tidak tersedia, minta bantuan Codex dari akun pemilik saat board terhubung untuk memprovisikan token yang sudah ada. Jangan kirim nilai token di chat atau bagikan ke anggota lain.
3. Klik **Pilih port dan pasang** dan pilih ESP32. Tunggu board memulai ulang. Kredensial disimpan dalam Preferences/NVS board, tidak di ZIP. Firmware tidak mengaktifkan enkripsi flash. Jaga akses fisik board, jangan meminjamkannya dalam keadaan terkonfigurasi ke orang yang tidak dipercaya.
4. Setelah muncul **Tersambung**, buka web, pilih **ESP32 asli** lalu **Perangkat**. Pastikan muncul keterangan koneksi langsung lewat HTTPS dan waktu data berubah. Buka web di HP dengan data seluler untuk menguji akses dari jaringan lain.
5. Ulangi Setup.html jika jaringan atau token berubah. Setelah pemasangan, gunakan sumber daya mandiri untuk ESP32 dan pompa sesuai rancangan kelompok. Restart kembali mengaktifkan mode otomatis. Jangan mengandalkan perintah STOP untuk mempertahankan kondisi mati setelah restart.

## 3. Uji dengan penanggung jawab hardware

- GPIO sesuai sketch kelompok. TRIG 26, ECHO 27, FLOW 33, relay 23 aktif HIGH, I²C 21 dan 22. Konfirmasi karakteristik modul fisik lebih dulu.
- Serial Monitor 115200 baud, Newline. Kirim 0 untuk STOP, ? untuk bantuan, w untuk melihat status Wi-Fi dan HTTPS. Kalibrasi ketika pompa tidak mendapat daya. Kirim e saat tangki kosong, lalu f saat penuh. Periksa hasil. Posisi awal 21,4 cm dan 5 cm atau kalibrasi tersimpan mengikuti sketch lama.
- Verifikasi respons web saat beban dilepas. Manual menghentikan otomatis. Tes manual hanya tersedia saat pompa berhenti, tanpa fault, level valid di bawah 97%. Timer lokal menghentikan tes setelah sekitar tiga detik. Mode otomatis menyalakan pompa di bawah 10% dan mematikannya pada 97%. Kegagalan aliran atau sensor ditangani di board sesuai firmware kelompok. Kirim c setelah memeriksa penyebab fault, lalu a untuk kembali otomatis.
- Sebelum pengujian pompa sesungguhnya, pastikan alat siap dan diawasi langsung. Jangan jalankan pompa kering. Periksa perubahan nyata pada alat dan telemetri. Perintah kedaluwarsa setelah 5 detik dan tidak dijamin sampai. Tombol web bukan penghentian darurat.
- Putuskan internet saat pengujian tanpa beban. Pastikan kontrol web terkunci setelah data kedaluwarsa dan kontrol lokal berlanjut. Sambungkan kembali dan periksa pembaruan. Tidak ada pengiriman ulang riwayat selama offline.

## Diagnosis singkat

| Serial | Makna dan tindakan |
|---|---|
| HS_NEEDS_SETUP | Gunakan Setup.html dan cek port USB |
| HS_WIFI_OK | Wi-Fi tersambung, menunggu sinkronisasi waktu NTP untuk TLS |
| HS_HTTP 200 | Respons API dikenali |
| HS_HTTP -1 | Periksa internet, DNS, waktu dan sertifikat TLS |
| HS_HTTP -2 | Respons API tidak sesuai format |
| HS_HTTP 3xx / 401 / 403 | Cek token akses situs yang sesuai dan status situs privat |
| HS_HTTP 400 | Format telemetri ditolak |
| HS_COMMAND_REJECTED | Periksa mode, level, timer dan fault pada board |

Alamat situs tertanam di CloudLink.h. Bila nama domain berubah, perbarui ENDPOINT dan kompilasi ulang. Versi ini mengganti hotspot dan server HTTP lokal dengan HTTPS keluar. Untuk kembali ke firmware sebelumnya gunakan sketch cadangan kelompok.

## Status verifikasi

Berhasil dikompilasi untuk DOIT ESP32 DEVKIT V1. API produksi diuji dengan sampel validasi tanpa menulis riwayat. Setup.html diuji dengan port USB tiruan. Sambungan Wi-Fi, waktu jaringan, TLS, pembacaan sensor, LCD, relay, kalibrasi dan perilaku saat daya terputus masih harus diverifikasi di board asli.
