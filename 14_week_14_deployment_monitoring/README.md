# Clean Architecture Notes — Week 14 Deployment & Monitoring

Laporan praktikum Minggu 14 berdasarkan codelab
[Deployment & Monitoring](https://jti-polinema.github.io/flutter-codelab/14-minggu-14-deployment-monitoring/index.html).

## 1. Tujuan Pembelajaran

Setelah praktikum ini, target yang ingin dicapai:

- menjelaskan alur kandidat rilis hingga pengujian beta;
- menyiapkan versi aplikasi dan Android App Bundle (AAB) untuk pengujian
  internal;
- mengonfigurasi Firebase Crashlytics dan Analytics untuk pengujian;
- meninjau sinyal rilis dan menentukan tindak lanjut berdasarkan bukti;
- menggunakan AI secara bertanggung jawab saat menganalisis log.

## 2. Dari CI ke Rilis Beta

Pipeline CI dari Minggu 13 menghasilkan build yang sudah diperiksa. Untuk menguji
build tersebut kepada pengguna terbatas, alur kandidat rilis yang diikuti:

1. Pastikan commit kandidat lulus `dart format`, `flutter analyze`, dan
   `flutter test`.
2. Naikkan atau tetapkan nomor build, lalu siapkan AAB release.
3. Distribusikan build melalui track pengujian internal atau Firebase App
   Distribution.
4. Kumpulkan laporan, crash, dan sinyal penggunaan dari tester.
5. Reproduksi masalah, perbaiki, lalu putuskan apakah rilis dilanjutkan atau
   ditahan.

Aplikasi yang diuji pada praktikum ini adalah **Clean Architecture Notes** dengan
tambahan modul rilis, monitoring, dan telemetry.

## 3. Track Pengujian dan Status Distribusi

Google Play menyediakan track pengujian dengan audiens dan proses berbeda.
**Internal testing** sesuai untuk pemeriksaan awal oleh kelompok kecil. Jika
akses Play Console tidak tersedia, codelab menyarankan **Firebase App
Distribution** sebagai jalur distribusi privat.

Status bukti pada repositori ini:

- Aplikasi sudah dijalankan dan diuji pada perangkat Android; screenshot
  pengaturan menampilkan versi build serta status monitoring.
- Belum ada bukti unggah AAB ke track **Internal testing** Play Console atau
  Firebase App Distribution pada folder `screenshot/`.
- Karena itu, laporan ini tidak mengklaim distribusi beta sudah dilakukan.
  Bagian 12 mencatat langkah yang masih diperlukan sebelum distribusi diperluas.

## 4. Versioning dan Kandidat Rilis

Pada `Source_code/pubspec.yaml` saat ini tercatat:

```yaml
version: 1.0.0+1
```

Sementara itu, screenshot halaman pengaturan menampilkan **Versi 1.0.2+3** yang
dibaca melalui `package_info_plus` dari build yang terpasang. Format tersebut
berarti:

- `1.0.2` adalah versi aplikasi (`versionName`);
- `3` adalah build number (`versionCode`) yang harus naik untuk setiap unggahan
  baru.

Perbedaan antara nilai di `pubspec.yaml` dan build yang terpasang perlu
diselaraskan sebelum membuat AAB/unggahan berikutnya. Langkah yang disarankan:
samakan `version` di `pubspec.yaml` dengan kandidat rilis (misalnya
`1.0.2+3` atau build number berikutnya), rebuild, lalu kaitkan kandidat dengan
commit atau tag Git serta catatan rilis.

## 5. Pemeriksaan dan Build Kandidat

Perintah pemeriksaan yang dijalankan mengikuti codelab:

```powershell
flutter pub get
dart format --output=none --set-exit-if-changed .
flutter analyze --fatal-infos
flutter test
flutter build appbundle --release
```

Bukti yang tersedia pada screenshot `flutter_test_analyze.png`:

```text
flutter analyze
Analyzing Source_code...
No issues found! (ran in 55.2s)

flutter test
00:26 +76: All tests passed!
```

Suite pengujian terdiri dari 18 file test unit/widget. Screenshot tersebut belum
menampilkan proses `flutter build appbundle --release`, sehingga keberadaan file
AAB perlu diverifikasi terpisah melalui
`build/app/outputs/bundle/release/app-release.aab` sebelum diunggah.

## 6. Firebase Crashlytics dan Firebase Analytics

Dependency yang ditambahkan pada `Source_code/pubspec.yaml`:

| Paket | Kegunaan |
|---|---|
| `firebase_crashlytics` | Mencatat error fatal dan non-fatal |
| `firebase_analytics` | Mencatat event penggunaan non-sensitif |
| `package_info_plus` | Menampilkan versi dan build number aplikasi |

Implementasi utama:

- `main.dart` menginisialisasi Firebase dengan
  `DefaultFirebaseOptions.currentPlatform`.
- `FlutterError.onError` dan `PlatformDispatcher.instance.onError` diarahkan ke
  `TelemetryService.recordError` agar error fatal dapat dilaporkan.
- `TelemetryService` memiliki dua mode: `firebase` dan `local`. Jika inisialisasi
  Firebase gagal atau tidak tersedia, service memakai **fallback lokal** agar
  aplikasi tetap berjalan dan event tetap dapat didemonstrasikan.
- Fallback lokal menyimpan maksimal 20 event terakhir di memori dan mencetaknya
  ke log debug.
- Halaman **Pengaturan & Preferensi** menampilkan kartu **Rilis & Monitoring**
  berisi versi aplikasi dan status mode telemetry (`Firebase aktif` atau
  `Fallback lokal`).
- Screenshot pengaturan menunjukkan status **Fallback lokal**, sehingga bukti
  dashboard Firebase/Crashlytics belum ditampilkan.

## 7. Event Analytics Non-Sensitif

| Event | Parameter | Pemicu |
|---|---|---|
| `app_opened` | `screen_name: notes` | Saat `main()` selesai menyiapkan aplikasi |
| `note_created` | `screen_name: notes` | Setelah catatan berhasil divalidasi dan disimpan |
| `beta_feedback_sent` | `screen_name: settings` | Saat tombol kirim event uji di halaman pengaturan ditekan |

`TelemetryService.sanitizeParameters` hanya mengizinkan parameter `screen_name`,
`feature`, `action`, dan `result`. Parameter sensitif seperti `email`, `token`,
`api_key`, `password`, `secret`, `note`, `title`, `body`, `content`, `query`,
`user_id`, dan `uid` dibuang. Nilai string juga dipotong maksimal 64 karakter.
`recordError` hanya menyimpan tipe error, bukan pesan error mentah.

## 8. Verifikasi Telemetry dan Monitoring

Verifikasi yang dilakukan pada praktikum:

1. Menjalankan aplikasi uji dan memastikan event `app_opened` tercatat.
2. Menekan tombol event uji di halaman pengaturan sehingga muncul notifikasi
   **"Event beta_feedback_sent dicatat tanpa data pribadi."**
3. Membuat catatan **RilisBeta14** dan memastikan penyimpanan berhasil serta
   event `note_created` dipicu setelah penyimpanan.
4. Menguji sanitasi parameter dan `recordError` melalui `telemetry_test.dart`:
   parameter sensitif dibuang, string panjang dipotong, dan pesan error mentah
   tidak disimpan.
5. Memastikan output test menampilkan event fallback lokal, termasuk
   `TELEMETRY event=note_created`, `TELEMETRY event=beta_feedback_sent`, dan
   `TELEMETRY error=StateError fatal=false`.

Screenshot belum menunjukkan dashboard Firebase Analytics atau Crashlytics karena
aplikasi berjalan dalam mode **Fallback lokal**. Untuk verifikasi dashboard
sesungguhnya, diperlukan konfigurasi Firebase yang aktif, pengiriman event/error
dari build uji, lalu pemeriksaan event, versi aplikasi, perangkat, dan stack
trace di console Firebase.

## 9. Triage, Keputusan Rilis, dan Penggunaan AI

- Sinyal yang dipantau: crash-free users/sessions, issue baru, jumlah pengguna
  terdampak, versi aplikasi, dan laporan tester.
- Data agregat adalah sinyal awal, bukan bukti tunggal akar masalah. Bug perlu
  direproduksi dan dicocokkan dengan stack trace sebelum disimpulkan.
- Jika masalah berdampak pada alur utama atau berisiko bagi pengguna, perluas
  distribusi harus ditahan. Catat alasan, bukti, penanggung jawab, dan versi
  perbaikan.
- Sebelum log dikirim ke AI, hapus token, email, ID pengguna, URL privat, dan
  payload sensitif. Minta hipotesis beserta bukti, lalu verifikasi dengan kode,
  test, dan perangkat.

Berdasarkan bukti yang tersedia saat ini, distribusi beta belum layak diperluas
sebelum build AAB, signing, distribusi internal, dan verifikasi dashboard
Firebase diselesaikan.

## 10. Keamanan dan Privasi Data Monitoring

- Password, token privat, keystore, dan material signing tidak boleh masuk ke
  repository maupun log. Simpan melalui GitHub Actions Secrets atau penyimpanan
  rahasia yang sesuai.
- Event Analytics hanya memakai parameter yang di-whitelist dan tidak memuat isi
  catatan, email, token, atau pengenal pribadi.
- Pesan error mentah tidak disimpan pada fallback lokal; hanya tipe error yang
  dicatat.
- Nilai yang dikompilasi melalui `--dart-define` bukan tempat menyimpan secret
  karena dapat diekstrak dari binary.
- Build release saat ini masih memakai `signingConfigs.getByName("debug")` pada
  `android/app/build.gradle.kts`, sehingga belum siap untuk distribusi produksi.

## 11. Bukti Hasil dan Screenshot

### 11.1 Hasil Analyze dan Test

![Hasil flutter analyze dan flutter test](screenshot/flutter_test_analyze.png)

Screenshot menunjukkan `flutter analyze` selesai tanpa masalah dan `flutter test`
melaporkan `+76: All tests passed!`, termasuk output event telemetry fallback
lokal.

### 11.2 Tampilan Aplikasi Week 14

<img src="screenshot/01-home-week14.png" width="240" alt="Tampilan utama aplikasi Clean Architecture Notes Week 14">

Halaman utama menampilkan judul **Week 14 • Deployment & Monitoring** dan alur
Clean Architecture aplikasi catatan.

### 11.3 Halaman Pengaturan: Versi dan Status Monitoring

<img src="screenshot/02-settings-release-monitoring.png" width="240" alt="Halaman pengaturan menampilkan versi aplikasi dan status monitoring">

Kartu **Rilis & Monitoring** menampilkan **Versi 1.0.2+3 • Fallback lokal**.
Kartu ini membaca versi aplikasi melalui `package_info_plus` dan status
`TelemetryService`.

### 11.4 Event `beta_feedback_sent`

<img src="screenshot/03-event-beta-feedback.png" width="240" alt="Snackbar event beta_feedback_sent dicatat tanpa data pribadi">

Setelah tombol event uji ditekan, aplikasi menampilkan snackbar
**"Event beta_feedback_sent dicatat tanpa data pribadi."**

### 11.5 Event `note_created`

<img src="screenshot/04-note-created-event.png" width="240" alt="Catatan RilisBeta14 berhasil dibuat dan disimpan">

Catatan **RilisBeta14** berhasil dibuat dan disimpan. Event `note_created`
dipicu oleh kode setelah penyimpanan catatan berhasil.

## 12. Batasan dan Tindak Lanjut

1. **Belum ada bukti distribusi beta.** Unggah AAB ke track Internal testing Play
   Console atau Firebase App Distribution, lalu catat tester, versi build, dan
   tautan undangan.
2. **Belum ada bukti dashboard Firebase.** Screenshot masih menunjukkan
   **Fallback lokal**. Aktifkan Firebase, kirim event non-sensitif dan error uji,
   lalu verifikasi di dashboard Analytics/Crashlytics.
3. **Belum ada bukti build AAB.** Jalankan `flutter build appbundle --release`,
   simpan AAB bersama catatan commit dan hasil CI, dan jangan bagikan secara
   publik.
4. **Versi belum konsisten.** `pubspec.yaml` masih `1.0.0+1`, sedangkan build
   pada screenshot menampilkan `1.0.2+3`. Samakan sebelum unggahan berikutnya.
5. **Release masih memakai debug signing key.** Siapkan keystore produksi dan
   injeksi rahasia melalui CI sebelum rilis di luar pengujian internal.
6. **Laporan terpisah belum dibuat.** Codelab menyebut `docs/release-report.md`;
   saat ini laporan Week 14 ditempatkan di README ini dan belum ada file
   `docs/release-report.md` terpisah.

## 13. Refleksi

1. **Bukti apa yang diperlukan sebelum memperluas distribusi beta?**
   Hasil format/analyze/test pada commit kandidat, AAB yang tertandatangani
   dengan benar, catatan versi/build dan commit, bukti distribusi ke tester,
   laporan hasil uji perangkat, serta event dan crash yang terverifikasi di
   dashboard monitoring.
2. **Bagaimana memutuskan untuk menahan atau melanjutkan rilis?**
   Tahan rilis jika ada crash pada alur utama, masalah keamanan/data pribadi,
   atau dampak signifikan pada pengguna. Lanjutkan jika tidak ada masalah
   kritis, sinyal monitoring stabil, temuan tester sudah ditangani, dan bukti
   verifikasi lengkap.
3. **Data apa yang tidak perlu dikirim ke layanan monitoring?**
   Isi catatan, judul, email, token, API key, password, ID pengguna, data
   pribadi, URL privat, dan payload sensitif lainnya. Cukup kirim event agregat
   dan parameter aman seperti nama layar atau jenis fitur.

## 14. Referensi

- [Codelab Minggu 14: Deployment & Monitoring](https://jti-polinema.github.io/flutter-codelab/14-minggu-14-deployment-monitoring/index.html)
- [Flutter: Build and release an Android app](https://docs.flutter.dev/deployment/android)
- [Google Play: Internal testing](https://support.google.com/googleplay/android-developer/answer/9845334)
- [Firebase Crashlytics for Flutter](https://firebase.google.com/docs/crashlytics/flutter/get-started)
- [Firebase Analytics for Flutter](https://firebase.google.com/docs/analytics/get-started?platform=flutter)
- [Firebase App Distribution](https://firebase.google.com/docs/app-distribution)
