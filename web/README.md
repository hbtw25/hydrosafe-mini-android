# HydroSafe Mini

Dashboard React dan TypeScript dengan Vinext, Cloudflare Worker dan D1. Situs pemilik privat. Mode simulasi berjalan di browser dan tidak mengirim perintah. Pemuatan ulang mengulang simulasi. Tampilan waktu WIB. Grafik, riwayat dan CSV mencakup 24 jam terakhir yang tersedia. Volume merupakan estimasi untuk tangki berpenampang tetap.

## Koneksi langsung tanpa laptop

Ikuti [panduan HydroSafeCloud](../firmware/BACA-DULU.md) untuk memasang firmware dan mengatur Wi-Fi melalui Setup.html. ESP32 mengirim POST HTTPS langsung ke /api/tank dan menerima paling banyak satu perintah dalam respons. Pilih ESP32 asli dan lihat menu Perangkat untuk memeriksa jalur koneksi. Hentikan gateway lama saat menggunakan firmware ini. Situs harus tetap privat dan khusus pemilik karena autentikasi layanan diperiksa oleh Sites.

## Alternatif lama melalui gateway laptop

1. Buka https://hydrosafe-mini-iot.stephen-rubi-7906.chatgpt.site dengan akun pemilik. Jangan ubah akses menjadi publik. Endpoint gateway mengandalkan autentikasi layanan Sites privat. Token layanan memberi akses privat, simpan hanya di laptop tepercaya.
2. Hubungkan laptop ke Wi-Fi ESP32 yang memiliki internet. Hubungkan ESP32 sebagai station. Uji http://IP_ESP32/api/status di browser laptop. Pastikan respons JSON berisi levelPercent, distanceCm, pumpOn, automatic, pulses, flowHz dan fault. Jangan teruskan port ESP32 ke internet.
3. Di laptop itu gunakan Node.js 22. Buat file .env di samping gateway.mjs. Ganti nilai contoh. Gunakan token akses layanan Sites (SIWC bypass) untuk situs ini dari pengaturan pemilik. Jangan masukkan token ke dashboard, repositori atau chat.

```dotenv
ESP_IP=192.168.1.20
SITE_TOKEN=ganti_dengan_token_layanan
```

4. Jalankan `node --env-file=.env gateway.mjs` dan biarkan laptop menyala. Pilih **ESP32 asli** di dashboard. Gateway membaca status setiap sekitar dua detik, mengirim HTTPS ke /api/tank dan mengambil satu perintah yang belum kedaluwarsa. Riwayat server mempertahankan sampel tiap 30 detik dan perubahan mode, pompa dan fault. Saat tidak ada data baru selama 10 detik kontrol terkunci. Tidak ada jaminan pengiriman. Pastikan hasil lewat telemetri dan periksa langsung jika koneksi terputus.
5. Sesuaikan kapasitas dan K di Pengaturan pada tiap browser. Hitung K = frekuensi rata-rata Hz dibagi debit terukur dalam L/menit. Tanpa K, sensor asli tampil dalam Hz. Nilai K 72 dan kapasitas 20 L hanya contoh simulasi.

## Firmware lama untuk gateway

Untuk monitoring, mode otomatis (a) dan berhenti (0), gunakan firmware kelompok dengan API aktif. Tombol Manual mematikan pompa sekaligus menonaktifkan otomatis. Firmware asli menjalankan perintah HTTP 1 tanpa timer tes. Web dan gateway menolak tes kecuali perangkat menyatakan timedManual.

Untuk membuat varian dengan tes 3 detik, ekstrak ZIP asli ke luar folder web. Dari folder web jalankan `node prepare-firmware.mjs "path/ke/hydrosafe.ino" ../hydrosafe_timed` dengan folder tujuan baru. Salin wifi_config.h dari ZIP ke folder hasil. Skrip memakai manualTest dari firmware dan menyediakan dashboard_page.h minimal untuk status lokal. Periksa lalu kompilasi hydrosafe_timed.ino di Arduino IDE bersama penanggung jawab hardware. Uji tanpa beban sebelum menghubungkan pompa. Firmware ini belum diuji di perangkat fisik. Tes langsung harus diawasi. Kontrol web bukan penghentian darurat.

## Pengembangan lokal

Jalankan perintah dari folder web dengan Node.js 22.13 atau lebih baru.

```sh
npm ci
npm run build
node --import ./scripts/sites-env.mjs ./node_modules/wrangler/bin/wrangler.js d1 execute DB --local --config dist/server/wrangler.json --persist-to .wrangler/state --file drizzle/0000_tank.sql
npm run dev
```

Migrasi lokal cukup sekali. Buka http://127.0.0.1:5173. Untuk memakai gateway ke server lokal tambahkan LOCAL_TEST=1 di .env dan hapus SITE_TOKEN. Jangan paparkan server dev ke jaringan publik. Untuk produksi gunakan Sites privat dengan binding DB. Data simulasi dan lokal terpisah dari D1 produksi.
