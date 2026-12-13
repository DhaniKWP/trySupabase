# Tugas 9 - Integrasi Firebase Auth & Push Notification FCM (PHP)

Project aplikasi mobile berbasis **Flutter** (`latihan_flutter_9`) yang menggabungkan autentikasi pengguna melalui **Firebase Authentication** dengan sistem **push notification real-time** dari dashboard web **"Notifikasi Kampus"** berbasis **PHP lokal** via **Firebase Cloud Messaging (FCM)**.

---

## 👤 Biodata Mahasiswa

| Keterangan        | Data                                       |
| ----------------- | ------------------------------------------ |
| **Nama**          | Dhani Kusuma Wardana Putra                 |
| **NIM**           | 1124160014                                 |
| **Kelas**         | TI24 P SE3                                 |
| **Program Studi** | Teknik Informatika - Software Engineering  |

---

## ⚙️ Alur Kerja & Implementasi

1. **Autentikasi & Registrasi Device**
   Setelah login dengan akun Firebase, aplikasi meminta izin notifikasi, mendaftarkan channel notifikasi lokal (`high_importance_channel`), mengambil **FCM Device Token**, lalu mendaftarkannya ke server lewat `POST /api/me/devices`. Satu user bisa punya lebih dari satu device, dan token yang sudah tidak berlaku dihapus otomatis saat pengiriman gagal.

2. **Pengiriman Pesan via PHP** (`backend/php/index.php`)
   Script PHP menandatangani **JWT** memakai *private key* dari `service-account.json` untuk memperoleh **OAuth 2.0 Access Token**, lalu mengirim payload notifikasi lewat endpoint **FCM HTTP v1 API**. Notifikasi bisa dikirim ke **satu user** atau **semua user**, dengan judul, isi pesan, URL gambar (opsional), dan data tambahan (`key=value`).

3. **Penerimaan & Navigasi Detail**
   Notifikasi dari dashboard (`http://localhost:5001`) diterima perangkat Android baik saat aplikasi **aktif (foreground)**, **di latar belakang (background)**, maupun **tertutup (terminated)**. Saat diklik, aplikasi membuka halaman **Detail Notifikasi** yang menampilkan judul, isi pesan, dan data payload.

4. **Riwayat & Status Dibaca**
   Setiap notifikasi tercatat di halaman **Riwayat**, lengkap dengan tujuan, status push FCM, dan jumlah user yang sudah membaca.

### Fitur Dashboard "Notifikasi Kampus"

| Menu                 | Fungsi                                                                  |
| -------------------- | ----------------------------------------------------------------------- |
| **Kirim Notifikasi** | Statistik (user, device, notifikasi terkirim, belum dibaca) & form kirim |
| **Data User**        | Daftar user yang sudah login dari aplikasi Flutter                      |
| **Device**           | Daftar device beserta FCM token, platform, dan waktu terakhir aktif     |
| **Riwayat**          | Log notifikasi terkirim dan siapa saja yang sudah membaca               |

---

## 📸 Dokumentasi Tampilan

| 1. Dashboard Kirim Notifikasi | 2. Detail Notifikasi di Aplikasi |
| :---: | :---: |
| <img src="screenshot/s1.png" width="420" alt="Dashboard Kirim Notifikasi"> | <img src="screenshot/s2.png" width="220" alt="Detail Notifikasi di Aplikasi"> |
| Form kirim notifikasi ke satu user atau semua user, berisi judul, isi pesan, URL gambar, dan data tambahan. | Halaman yang terbuka saat notifikasi diklik, menampilkan judul, isi pesan, dan data payload (`kategori = pengumuman`). |

| 3. Setiap User Memiliki Device | 4. Riwayat & Status Dibaca |
| :---: | :---: |
| <img src="screenshot/s3.png" width="420" alt="Daftar Device Terdaftar"> | <img src="screenshot/s4.png" width="420" alt="Riwayat Notifikasi dan Status Dibaca"> |
| Setiap HP yang login otomatis mendaftarkan FCM token-nya, jadi tiap user terhubung ke device masing-masing. | Riwayat notifikasi beserta status push FCM dan jumlah user yang sudah membaca. |

---

## 🚀 Cara Menjalankan

### Aplikasi Flutter
```bash
flutter pub get
flutter run
```

### Dashboard PHP
```bash
cd backend/php
php -S localhost:5001
```
Lalu buka `http://localhost:5001` di browser.

> ⚠️ Pastikan `service-account.json` ada di folder `backend/php/` dan **jangan di-commit** ke repository (masukkan ke `.gitignore`).
