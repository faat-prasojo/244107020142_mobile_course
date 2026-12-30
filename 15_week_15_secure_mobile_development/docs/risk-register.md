# Risk Register — Week 15 Secure Mobile Development

## Daftar Risiko

| ID | Risiko | Kemungkinan | Dampak | Level | Mitigasi / Keputusan | Status |
|---|---|---|---|---|---|---|
| R-01 | API key plaintext di `SharedPreferences` | Tinggi | Tinggi | Tinggi | Migrasi ke secure storage, hapus salinan lama (SEC-001). | Ditutup |
| R-02 | API key bocor lewat URL/query string | Sedang | Tinggi | Tinggi | Kirim lewat header `x-goog-api-key` (SEC-002). | Ditutup |
| R-03 | API key/detail internal bocor lewat pesan error atau log | Sedang | Sedang | Sedang | Redaksi pesan, log hanya `kDebugMode` (SEC-003/SEC-006). | Ditutup sebagian (SEC-007 terbuka) |
| R-04 | Data aplikasi ikut backup atau traffic cleartext | Sedang | Tinggi | Tinggi | `allowBackup="false"`, cleartext ditolak, network security config (SEC-004/SEC-005). | Ditutup |
| R-05 | Telemetry mengirim data pribadi | Sedang | Tinggi | Tinggi | Whitelist parameter, blokir key sensitif, hanya tipe error. | Ditutup |
| R-06 | Certificate pinning tidak diterapkan ke endpoint Gemini | Rendah–Sedang | Sedang | Sedang | **Diterima**: pinning ke CA pihak ketiga berisiko memutus akses saat rotasi sertifikat; tetap memakai TLS + CA sistem. | Diterima |
| R-07 | API key tetap berada di sisi klien (BYOK) dan dapat diekstrak pada perangkat yang di-root | Sedang | Tinggi | Tinggi | **Diterima terbatas** untuk aplikasi praktikum: secure storage melindungi saat tersimpan; untuk produksi gunakan backend proxy agar kunci tidak pernah dikirim ke klien. | Diterima dengan catatan |
| R-08 | Database catatan SQLite lokal tidak terenkripsi | Rendah | Sedang | Sedang | **Diterima**: catatan bersifat lokal tanpa akun; backup dinonaktifkan. Enkripsi database dapat ditambahkan bila data lebih sensitif. | Diterima |
| R-09 | Build release masih memakai debug signing key; build AAB terobfuscation sudah berhasil dibuat | Tinggi | Tinggi | Tinggi | Sebagian ditutup: AAB `--release --obfuscate --split-debug-info=build/symbols` berhasil dibuat. Sisa: siapkan keystore produksi, signing via secret CI, dan uji build release di perangkat. | Sebagian terbuka |
| R-10 | Audit dependensi dan MobSF belum dijalankan | Sedang | Sedang | Sedang | Jalankan `flutter pub outdated`, audit dependensi di CI, dan MobSF pada APK sendiri. | Terbuka |
| R-11 | Layar sensitif belum memakai `FLAG_SECURE` | Rendah | Rendah | Rendah | **Diterima**: belum ada data keuangan/kesehatan; dapat ditambahkan pada layar input API key/detail catatan. | Diterima |
| R-12 | Detail exception masih disisipkan di `AiRepositoryImpl` (SEC-007) | Rendah | Rendah | Rendah | Ganti pesan error menjadi generik dan tambah test. | Terbuka |

## Justifikasi Risiko yang Diterima

- **R-06 (tanpa certificate pinning):** endpoint Gemini adalah layanan pihak ketiga
  dengan rotasi sertifikat di luar kendali pengembang; pinning yang keliru dapat memutus
  seluruh akses pengguna. TLS standar dengan CA sistem tetap dipakai.
- **R-07 (API key di sisi klien):** aplikasi praktikum memakai model *bring-your-own-key*;
  secure storage melindungi key saat tersimpan, tetapi perangkat yang di-root tetap dapat
  mengakses memori aplikasi. Untuk produksi, gunakan backend proxy dengan kunci yang
  tidak pernah dikirim ke klien.
- **R-08 (database SQLite tidak terenkripsi):** data catatan bersifat lokal tanpa akun
  pengguna dan backup aplikasi dinonaktifkan.
- **R-11 (tanpa `FLAG_SECURE`):** belum ada data keuangan/kesehatan pada aplikasi;
  perlindungan dapat ditambahkan jika cakupan data bertambah.
