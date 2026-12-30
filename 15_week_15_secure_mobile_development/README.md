# Secure Mobile Development Notes — Week 15

## 1. Tujuan Pembelajaran

- menjelaskan OWASP Mobile Top 10 (2024) dan memetakan risikonya pada aplikasi Flutter yang telah dibangun;
- menyimpan token dan data sensitif menggunakan *secure storage* yang disediakan sistem operasi;
- mengelola *secrets* dan konfigurasi tanpa menanamkannya di kode sumber atau riwayat Git;
- menerapkan keamanan komunikasi API, *certificate pinning*, dan *hardening* build release;
- melakukan *privacy review*, *data minimization*, dan menyusun *risk register*;
- menggunakan AI sebagai asisten review dengan verifikasi manual yang terdokumentasi.

Dokumen pendukung:

- [Threat Model](docs/threat-model.md)
- [Security Review](docs/security-review.md)
- [Risk Register](docs/risk-register.md)

## 2. Pemetaan OWASP Mobile Top 10 (2024)

| Kode | Risiko | Relevansi pada aplikasi ini | Penanganan |
|---|---|---|---|
| M1 | Improper Credential Usage | API key Gemini sebelumnya disimpan di `SharedPreferences` dan dikirim pada query string URL. | Dipindah ke secure storage (SEC-001) dan dikirim lewat header `x-goog-api-key` (SEC-002). |
| M2 | Inadequate Supply Chain Security | Dependensi Flutter/pub belum diaudit menyeluruh dan MobSF belum dijalankan. | Dicatat sebagai risiko sisa pada risk register; `flutter pub outdated`/audit CI disarankan. |
| M3 | Insecure Authentication/Authorization | Aplikasi catatan lokal tanpa login; otorisasi data sepenuhnya lokal. | Tidak ada sesi server yang perlu diotorisasi; dicatat pada risk register. |
| M4 | Insufficient Input/Output Validation | Input pertanyaan AI dan data eksternal dari Gemini harus diperlakukan tidak tepercaya. | Error mentah dan potongan API key diredaksi (SEC-003); telemetry memakai whitelist parameter. |
| M5 | Insecure Communication | Panggilan ke Gemini API harus TLS; cleartext harus ditolak. | `usesCleartextTraffic="false"` dan `network_security_config.xml` hanya memercayai CA sistem (SEC-004/SEC-005). |
| M6 | Inadequate Privacy Controls | Telemetry berpotensi memuat parameter sensitif atau mencetak event ke logcat pada release. | Sanitasi parameter, hanya tipe error yang disimpan, log dibatasi `kDebugMode` (SEC-006). |
| M7 | Insufficient Binary Protections | Build release perlu terobfuscation dan simbol debug dipisahkan. | Build AAB dengan `--obfuscate --split-debug-info=build/symbols` berhasil; signing produksi masih perlu disiapkan. |
| M8 | Security Misconfiguration | Backup aplikasi, cleartext traffic, dan log debug perlu dinonaktifkan. | `allowBackup="false"`, `usesCleartextTraffic="false"`, dan log telemetry hanya saat debug. |
| M9 | Insecure Data Storage | API key dan data catatan tersimpan lokal; API key sebelumnya plaintext. | Secure storage via `flutter_secure_storage`; migrasi plaintext lama lalu dihapus (SEC-001). |
| M10 | Insufficient Cryptography | Kriptografi tidak ditulis sendiri; enkripsi diserahkan ke Android Keystore/iOS Keychain. | Memakai `SecureKeyStore` dari `flutter_secure_storage`; tidak ada kunci hardcoded di kode Dart. |

## 3. Ringkasan Hardening

Hardening dikerjakan dalam commit terpisah agar mudah ditelusuri:

| Commit | Ringkasan |
|---|---|
| `b98a014` | Migrasi API key AI ke secure storage (SEC-001). |
| `43350f5` | API key lewat header dan redaksi pesan error (SEC-002/SEC-003). |
| `60e1d7a` | Hardening manifest dan konfigurasi jaringan Android (SEC-004/SEC-005). |
| `71aca25` | Pembatasan log telemetry hanya pada build debug (SEC-006). |
| `8ca83df` | Penambahan `test/security_test.dart` untuk verifikasi keamanan. |
| `ed18e32` | Penambahan screenshot bukti keamanan. |

| Temuan | Ringkasan | Status |
|---|---|---|
| SEC-001 | API key AI dipindah dari `SharedPreferences` ke `flutter_secure_storage` dengan migrasi dan penghapusan plaintext lama. | Diperbaiki dan diuji |
| SEC-002 | API key dikirim melalui header `x-goog-api-key`, bukan query string URL. | Diperbaiki dan diuji |
| SEC-003 | Pesan format key salah, detail exception, dan log tidak lagi membocorkan API key. | Diperbaiki dan diuji |
| SEC-004 | `allowBackup="false"` dan `usesCleartextTraffic="false"` pada manifest Android. | Diperbaiki |
| SEC-005 | `network_security_config.xml` menolak cleartext dan hanya memercayai CA sistem; certificate pinning tidak diterapkan dan dicatat sebagai risiko diterima. | Diperbaiki |
| SEC-006 | Log telemetry hanya aktif saat `kDebugMode`, parameter disaring whitelist, dan `recordError` hanya menyimpan tipe error. | Diperbaiki dan diuji |
| SEC-007 | `AiRepositoryImpl.askAi` masih menyisipkan detail exception (`$e`) pada pesan kegagalan. | Terbuka (risiko rendah) |

Detail temuan, bukti, dampak, dan mitigasi tersedia di
[Security Review](docs/security-review.md). Pemetaan aset dan ancaman tersedia di
[Threat Model](docs/threat-model.md), sedangkan risiko sisa dan keputusan penerimaan
risiko tersedia di [Risk Register](docs/risk-register.md).

## 4. Verifikasi dan Hasil Pengujian

Perintah yang dijalankan pada `Source_code` sesuai bukti screenshot:

```powershell
flutter analyze
flutter test
```

Hasil pada `screenshot/flutter_analyze_test.png`:

```text
flutter analyze
Analyzing Source_code...
No issues found! (ran in 60.0s)

flutter test
00:10 +58: .../test/security_test.dart: Kebocoran API key pada request & error (SEC-002/SEC-003) pesan format key salah tidak membocorkan potongan key
00:11 +66: .../test/notes_page_widget_test.dart: NotesPage – tambah catatan menyimpan catatan valid dan menampilkannya di daftar
TELEMETRY event=note_created params={screen_name: notes}
00:11 +67: .../test/telemetry_test.dart: TelemetryService fallback lokal mencatat event dan membuang parameter sensitif
TELEMETRY event=beta_feedback_sent params={screen_name: settings, result: ok}
00:11 +70: .../test/telemetry_test.dart: TelemetryService recordError tidak menyimpan pesan error mentah
TELEMETRY error=StateError fatal=false
00:16 +81: All tests passed!
```

### Build Release Terobfuscation

Build release dijalankan setelah menaikkan Android Gradle Plugin dari `9.1.0` ke
`9.1.1` pada `android/settings.gradle.kts` (syarat minimum Flutter 3.50.4):

```powershell
flutter build appbundle --release --obfuscate --split-debug-info=build/symbols
```

Hasil: `√ Built build\app\outputs\bundle\release\app-release.aab (55.7MB)` dan simbol
debug tersimpan di folder `build/symbols`. Bukti screenshot tersedia pada bagian 6.5.

Cakupan verifikasi keamanan:

| Verifikasi | Bukti |
|---|---|
| API key hanya ditulis ke secure store, bukan `SharedPreferences` | `security_test.dart` (SEC-001) |
| Migrasi plaintext lama ke secure store lalu dihapus | `security_test.dart` (SEC-001) |
| Nilai kosong menghapus API key dari secure store | `security_test.dart` (SEC-001) |
| API key dikirim lewat header, bukan query string | `security_test.dart` (SEC-002) |
| Pesan key salah tidak membocorkan potongan key | `security_test.dart` (SEC-003) |
| Telemetry membuang parameter sensitif | `telemetry_test.dart` |
| String telemetry dipotong 64 karakter | `telemetry_test.dart` |
| `recordError` tidak menyimpan pesan error mentah | `telemetry_test.dart` |
| Dialog API key memakai input tersamar dan menutup tanpa error lifecycle | `ai_chat_widget_test.dart` |
| Seluruh suite regresi lulus | `flutter test` — 81 test lulus |
| Build release terobfuscation berhasil dibuat | `bundleRelease.png` |

Pencarian statis `grep` pada `lib` untuk pola `api_key|secret|password|token` hanya
menemukan nama key secure storage, daftar blokir telemetry, dan teks dokumentasi —
tidak ada nilai secret yang ditanam di kode Dart.

## 5. Privasi Data dan Data Minimization

| Data | Disimpan di | Perlakuan |
|---|---|---|
| Google Gemini API key | `FlutterSecureStorage` (Keystore/Keychain) | Dienkripsi OS, tidak ditulis ke plaintext, tidak dicetak di pesan error/log. |
| Catatan pengguna | SQLite lokal | Tetap lokal; tidak dikirim ke telemetry; backup aplikasi dinonaktifkan. |
| Event telemetry | Firebase Analytics atau memori fallback lokal | Hanya parameter whitelist; nilai dipotong 64 karakter; log hanya saat debug. |
| Laporan error | Firebase Crashlytics atau memori fallback lokal | Hanya tipe error yang disimpan pada fallback, bukan pesan mentah. |
| Preferensi tema dan riwayat buka | `SharedPreferences` | Data non-sensitif. |

Catatan mengenai `android/app/google-services.json` dan `lib/firebase_options.dart`:
keduanya berisi konfigurasi klien Firebase (termasuk identifier/API key klien Firebase).
Nilai tersebut bukan rahasia server, tetapi tetap merupakan konfigurasi environment yang
sebaiknya dibatasi aksesnya dan tidak dipakai ulang untuk environment produksi lain.

## 6. Bukti dan Screenshot

### 6.1 Tampilan Utama Week 15

<img src="screenshot/01-home-week15.png" width="240" alt="Tampilan utama aplikasi Clean Architecture Notes Week 15 Secure Development">

Halaman utama menampilkan judul **Week 15 • Secure Development**. Aplikasi tetap
berjalan dengan alur Clean Architecture setelah hardening.

### 6.2 Halaman Pengaturan: Versi dan Status Monitoring

<img src="screenshot/02-settings-version.png" width="240" alt="Halaman pengaturan menampilkan versi 1.0.3+4 dan status Fallback lokal">

Kartu **Rilis & Monitoring** menampilkan **Versi 1.0.3+4 • Fallback lokal**. Terdapat
ketidaksesuaian dengan `pubspec.yaml` yang masih mencatat `version: 1.0.0+1`; nilai
tersebut perlu diselaraskan sebelum build rilis berikutnya.

### 6.3 Dialog Pengaturan API Key AI (Secure Storage)

<img src="screenshot/03-secure-key-dialog.png" width="240" alt="Dialog Pengaturan API Key AI dengan keterangan penyimpanan aman di FlutterSecureStorage">

Dialog menjelaskan bahwa Google Gemini API Key disimpan aman di
`FlutterSecureStorage` dan input disamarkan (`obscureText`).

### 6.4 Hasil `flutter analyze` dan `flutter test`

![Hasil flutter analyze dan flutter test](screenshot/flutter_analyze_test.png)

`flutter analyze` selesai tanpa masalah dan `flutter test` melaporkan
`+81: All tests passed!`, termasuk verifikasi `security_test.dart` dan
`telemetry_test.dart`.

### 6.5 Hasil Build App Bundle Release

![Hasil flutter build appbundle release terobfuscation](screenshot/bundleRelease.png)

Screenshot menunjukkan Gradle task `bundleRelease` selesai dan menghasilkan
`build\app\outputs\bundle\release\app-release.aab` berukuran 55.7 MB.

## 7. Refleksi

1. **Risiko keamanan apa yang paling berdampak pada aplikasi ini dan mengapa?**
   Penyimpanan dan pengiriman API key Gemini. Sebelum hardening, key tersimpan sebagai
   plaintext di `SharedPreferences` dan ikut pada query string URL sehingga mudah
   terbaca pada perangkat yang di-root, backup, atau log jaringan; dampaknya adalah
   penyalahgunaan kuota dan akses ke layanan AI atas nama pengguna.
2. **Kontrol mana yang gagal atau belum ada, dan bagaimana memprioritaskan perbaikannya?**
   Yang sudah diperbaiki: secure storage, pengiriman lewat header, redaksi error, log
   hanya saat debug, dan hardening manifest/jaringan. Yang belum: signing release
   produksi, uji build release di perangkat, audit dependensi, bukti runtime secure storage, dan
   pesan error repository yang masih generik sebagian. Prioritas diberikan pada
   kebocoran kredensial (SEC-001–SEC-003) terlebih dahulu, lalu konfigurasi rilis dan
   rantai pasok.
3. **Bagian mana dari hasil review/AI yang ditolak setelah verifikasi, dan mengapa?**
   Tidak ada transkrip AI yang disimpan di repositori. Dua rekomendasi umum yang ditolak
   setelah verifikasi: (a) *certificate pinning* ke endpoint Gemini karena berisiko
   memutus layanan saat sertifikat Google dirotasi (dicatat sebagai R-06), dan (b)
   menyimpan API key melalui `--dart-define` karena nilai tersebut tetap dapat
   diekstrak dari binary dan bukan tempat rahasia.
4. **Risiko sisa apa yang diterima, dan dengan justifikasi apa?**
   Pinning tidak dipakai (R-06) demi keandalan rotasi sertifikat; API key tetap di sisi
   klien (R-07) karena aplikasi praktikum memakai model *bring-your-own-key* dan
   solusi penuh memerlukan backend proxy; database catatan lokal tidak dienkripsi
   (R-08) karena data bersifat lokal dan backup dinonaktifkan; `FLAG_SECURE` belum
   dipakai (R-11) karena belum ada data sangat sensitif. Risiko signing debug (R-09)
   dan audit dependensi (R-10) tidak diterima dan harus ditutup sebelum rilis produksi.

## 8. Referensi

- [Codelab Minggu 15: Secure Mobile Development](https://jti-polinema.github.io/flutter-codelab/15-minggu-15-secure-mobile-development/index.html)
- [OWASP Mobile Top 10](https://owasp.org/www-project-mobile-top-10/)
- [OWASP MASVS](https://mas.owasp.org/MASVS/)
- [OWASP MASTG](https://mas.owasp.org/MASTG/)
- [Flutter: Security](https://docs.flutter.dev/security)
- [flutter_secure_storage](https://pub.dev/packages/flutter_secure_storage)
- [Android: Network security configuration](https://developer.android.com/privacy-and-security/security-config)
- [UU No. 27 Tahun 2022 tentang Pelindungan Data Pribadi](https://peraturan.bpk.go.id/Details/229798/uu-no-27-tahun-2022)
- [MobSF: Mobile Security Framework](https://github.com/MobSF/Mobile-Security-Framework-MobSF)
