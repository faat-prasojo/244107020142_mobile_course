# Threat Model — Week 15 Secure Mobile Development

## Aset dan Ancaman

| Aset | Klasifikasi | Ancaman utama | Kontrol yang ada | Risiko awal |
|---|---|---|---|---|
| Google Gemini API key pengguna | Terbatas | Terbaca dari `SharedPreferences`, URL request, log, atau backup perangkat. | Secure storage, header `x-goog-api-key`, redaksi error, `allowBackup="false"`. | Tinggi |
| Catatan pengguna (judul, isi) | Konfidensial | Backup tidak terlindungi, perangkat di-root, atau isi catatan terkirim ke telemetry/log. | SQLite lokal, `allowBackup="false"`, telemetry tanpa parameter isi catatan. | Sedang |
| Event telemetry dan laporan error | Internal | Parameter sensitif (email, token, isi catatan) terkirim ke Analytics/Crashlytics atau tercetak di logcat. | Whitelist `screen_name/feature/action/result`, blokir key sensitif, string maks. 64 karakter, hanya `runtimeType` error, log `kDebugMode`. | Sedang |
| Lalu lintas pertanyaan AI dan API key | Konfidensial | *Man-in-the-middle* atau cleartext traffic. | HTTPS ke `generativelanguage.googleapis.com`, cleartext ditolak, hanya CA sistem. | Sedang |
| Artefak build dan signing key | Terbatas | Build release masih memakai debug signing key; obfuscation sudah dijalankan tetapi build release belum diuji di perangkat. | AAB dengan `--obfuscate --split-debug-info=build/symbols` sudah dibuat; keystore produksi belum ada. | Tinggi |
| Preferensi lokal (tema, riwayat buka) | Internal/Publik | Diubah atau dibaca pada perangkat yang dikompromikan. | Data non-sensitif, disimpan melalui `SettingsRepositoryImpl`. | Rendah |

## Prinsip yang Dipakai

- **Jangan mempercayai klien**: API key yang disimpan di perangkat tetap dianggap dapat
  diekstrak pada perangkat yang di-root; secure storage hanya melindungi saat tersimpan.
- **Data minimization**: telemetry hanya menerima parameter yang di-whitelist dan tidak
  pernah memuat isi catatan, email, token, atau API key.
- **Pertahanan berlapis**: secure storage, header API key, redaksi error, pembatasan log,
  dan konfigurasi jaringan dikerjakan bersama, bukan mengandalkan satu kontrol saja.

## Jalur Serangan yang Ditinjau

- **Penyimpanan lokal**: `SharedPreferences` untuk API key (ditutup dengan secure storage),
  database SQLite catatan, dan backup aplikasi (`allowBackup="false"`).
- **Jaringan**: pengiriman API key pada query string (ditutup dengan header
  `x-goog-api-key`) dan traffic cleartext (ditolak melalui manifest dan
  `network_security_config.xml`).
- **Log dan pesan error**: potongan API key dan detail exception (diredaksi), serta log
  telemetry (dibatasi `kDebugMode` dan disaring whitelist).
- **Build**: artefak release, obfuscation, pemisahan simbol debug, dan signing key.
- **Rantai pasok**: dependensi Flutter/pub yang belum diaudit menyeluruh dan MobSF yang
  belum dijalankan.

## Keputusan Utama

- Certificate pinning ke `generativelanguage.googleapis.com` tidak diterapkan karena
  risiko rotasi sertifikat pihak ketiga yang berada di luar kendali pengembang; risiko
  ini diterima dan dicatat di [risk register](risk-register.md).
- API key tetap berada di sisi klien dengan model *bring-your-own-key*; untuk produksi
  disarankan backend proxy agar kunci tidak pernah dikirim ke klien.
