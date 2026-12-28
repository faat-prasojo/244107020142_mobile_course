# Clean Architecture Notes — Week 13 CI/CD Automation

## 1. Tujuan Pembelajaran

- menjelaskan alur CI/CD dari commit hingga artefak aplikasi;
- membuat workflow untuk format, analisis statis, test, dan build Android;
- menyimpan APK/AAB sebagai artefak yang dapat ditinjau;
- menggunakan versioning dan memahami batasan penyimpanan secret.

## 2. Konsep CI dan CD

**Continuous Integration (CI)** menjalankan pemeriksaan otomatis saat perubahan
diajukan atau di-push. **Continuous Delivery/Deployment (CD)** mengotomatiskan
penyiapan atau pengiriman rilis.

Alur pipeline yang digunakan:

```text
Commit / Pull Request
        |
        v
[1] Checkout source code
        |
        v
[2] Setup Flutter SDK + cache
        |
        v
[3] flutter pub get
        |
        v
[4] dart format --set-exit-if-changed
        |
        v
[5] flutter analyze --fatal-infos
        |
        v
[6] flutter test --coverage
        |
        v
[7] flutter build apk --release
        |
        v
[8] flutter build appbundle --release
        |
        v
[9] Upload artefak android-builds (APK + AAB)
```

Job berhenti pada kegagalan pertama. Jika format, analyze, atau test gagal, build
dan upload artefak tidak dijalankan sehingga artefak hanya berasal dari commit
yang lolos seluruh pemeriksaan.

## 3. Event dan Permission

Workflow menggunakan event dan permission minimum berikut:

- `push` ke branch `main` untuk memeriksa perubahan yang sudah masuk;
- `pull_request` ke branch `main` untuk memeriksa perubahan sebelum merge;
- `workflow_dispatch` untuk menjalankan workflow secara manual dari tab Actions;
- `permissions: contents: read` karena job hanya membaca source code;
- `concurrency` untuk membatalkan run lama pada branch yang sama ketika ada run
  baru.

Pull request dari fork tidak mendapat akses ke GitHub Secrets repository,
sehingga material sensitif tidak boleh dibutuhkan pada job pemeriksaan pull
request.

## 4. Konfigurasi Workflow CI/CD

Contoh konfigurasi workflow CI/CD (path di root repositori:
`.github/workflows/flutter-ci.yml`) untuk folder project Week 13:

```yaml
name: Flutter CI

on:
  push:
    branches: [main]
  pull_request:
    branches: [main]
  workflow_dispatch:

permissions:
  contents: read

concurrency:
  group: ${{ github.workflow }}-${{ github.ref }}
  cancel-in-progress: true

defaults:
  run:
    working-directory: 13_week_13_ci_cd_automation/Source_code

jobs:
  test-and-build:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: subosito/flutter-action@v2
        with:
          flutter-version: 3.50.4
          channel: stable
          cache: true
      - run: flutter pub get
      - run: dart format --output=none --set-exit-if-changed lib test integration_test
      - run: flutter analyze --fatal-infos
      - run: flutter test --coverage
      - run: flutter build apk --release
      - run: flutter build appbundle --release
      - uses: actions/upload-artifact@v4
        with:
          name: android-builds
          path: |
            13_week_13_ci_cd_automation/Source_code/build/app/outputs/flutter-apk/app-release.apk
            13_week_13_ci_cd_automation/Source_code/build/app/outputs/bundle/release/app-release.aab
          if-no-files-found: error
          retention-days: 7
```

Catatan konfigurasi:

- `working-directory` membuat seluruh step `run` berjalan di folder
  `13_week_13_ci_cd_automation/Source_code`.
- Step `uses` tidak mengikuti `working-directory`, sehingga path artefak ditulis
  dari root repositori.
- `flutter-version: 3.50.4` dipin agar hasil format dan analyzer konsisten dengan
  environment lokal.
- `if-no-files-found: error` mencegah job dianggap sukses ketika APK/AAB tidak
  benar-benar dihasilkan.
- `flutter test --coverage` menghasilkan `coverage/lcov.info` untuk evaluasi
  cakupan pengujian.

## 5. Pemeriksaan Lokal

Sebelum push, perintah yang sama dengan pipeline dijalankan secara lokal dari
folder `Source_code`.

### 5.1 Format

```powershell
dart format --output=none --set-exit-if-changed lib test integration_test
```

Hasil:

```text
Formatted 78 files (0 changed) in 1.49 seconds.
```

### 5.2 Analyze

```powershell
flutter analyze --fatal-infos
```

Hasil:

```text
Analyzing Source_code...
No issues found!
```

Perbaikan yang dilakukan agar analyze bersih di Flutter 3.50.4:

- migrasi import `package:flutter/material.dart` ke
  `package:material_ui/material_ui.dart` dan menambahkan dependency
  `material_ui: ^1.13.0` pada `pubspec.yaml`;
- menaikkan Android Gradle Plugin dari `9.1.0` ke `9.1.1` karena Flutter 3.50.4
  mensyaratkan minimal AGP `9.1.1`.

### 5.3 Test

```powershell
flutter test
```

Hasil:

```text
00:08 +104: All tests passed!
```

Suite terdiri dari 21 file test unit/widget dan 1 integration test
(`integration_test/app_test.dart`).

### 5.4 Menjalankan dan Build Release

Menjalankan aplikasi pada perangkat Android:

```powershell
flutter run --debug -d XGAEX8EEG6SSCYNV
```

Membangun artefak release:

```powershell
flutter build apk --release
flutter build appbundle --release
```

Lokasi artefak:

```text
build/app/outputs/flutter-apk/app-release.apk
build/app/outputs/bundle/release/app-release.aab
```

Screenshot build release menunjukkan APK release berhasil dibangun dengan ukuran
**21,2 MB** dan diinstal ke perangkat Android.

## 6. Versioning

Nilai versi saat ini pada `Source_code/pubspec.yaml`:

```yaml
version: 1.0.0+1
```

Rencana versi berikutnya setelah otomatisasi CI/CD ditambahkan:

```yaml
version: 1.0.1+2
```

- `1.0.1` adalah versi aplikasi (`versionName`). Perubahan ini merupakan patch
  karena berisi otomatisasi, perbaikan dependency, dan penyesuaian build tanpa
  perubahan fitur/API yang tidak kompatibel.
- `2` adalah build number (`versionCode`) yang harus dinaikkan untuk setiap
  unggahan baru ke Google Play.
- Tag rilis seperti `v1.0.1` dibuat pada commit yang sudah lolos seluruh
  pemeriksaan lokal/CI agar source, log pipeline, dan artefak dapat ditelusuri.

## 7. Rahasia dan Konfigurasi

- Password, token privat, dan material signing tidak boleh masuk ke source code
  atau repository. Simpan melalui **GitHub Actions Secrets**.
- Material signing hanya diinjeksikan pada workflow rilis yang dibatasi, bukan
  pada workflow yang dipicu pull request.
- Secret tidak boleh dicetak ke log atau dikirim ke proses yang tidak dipercaya.
- URL API dan nama environment umumnya konfigurasi publik, bukan credential.
- Nilai yang dikirim melalui `--dart-define` dapat diekstrak dari binary
  aplikasi, sehingga bukan tempat menyimpan secret.
- API key AI milik pengguna disimpan melalui `flutter_secure_storage`; fallback
  ke penyimpanan biasa tetap menjadi risiko yang perlu ditinjau.

## 8. Batasan dan Risiko yang Masih Perlu Ditangani

1. **Release masih memakai debug signing key.** `android/app/build.gradle.kts`
   masih menggunakan `signingConfigs.getByName("debug")`. Artefak valid untuk
   uji internal, tetapi belum siap dipublikasikan ke Play Store.
2. **Belum ada deployment otomatis.** Pipeline menyimpan artefak APK/AAB, tetapi
   belum mengunggah ke Play Store atau mendistribusikan ke tester. Ini baru
   continuous delivery sederhana, belum continuous deployment.
3. **Action belum dipin ke commit SHA.** `actions/checkout@v4`,
   `actions/upload-artifact@v4`, dan `subosito/flutter-action@v2` masih memakai
   tag major yang dapat berubah. Untuk keamanan rantai pasok, pin ke SHA.
4. **Artefak hanya disimpan 7 hari.** Setelah kedaluwarsa, build harus dijalankan
   ulang dari commit yang sama atau diarsipkan di tempat terpisah.
5. **Workflow belum membatasi perubahan dokumen.** Setiap push menjalankan build
   penuh; filter `paths-ignore` dapat ditambahkan bila perlu, dengan tetap
   memperhatikan aturan branch protection.
6. **Build sukses tidak otomatis berarti siap rilis.** Signing, izin aplikasi,
   konfigurasi Firebase, dan pengujian manual di perangkat tetap perlu ditinjau.

## 9. Bukti Hasil dan Screenshot

### 9.1 Hasil Analyze dan Test

![Hasil flutter analyze dan flutter test](screenshot/flutter_analyze_test.png)

Screenshot menunjukkan `flutter analyze` selesai tanpa masalah dan `flutter test`
melaporkan `+104: All tests passed!`.

### 9.2 Build APK Release

![Build APK release dan instalasi ke perangkat](screenshot/release_APK_dan_AAB.png)

Screenshot menunjukkan Gradle task `assembleRelease` berhasil membangun
`app-release.apk` (21,2 MB) lalu menginstalnya ke perangkat Android.

### 9.3 Tampilan Aplikasi

<img src="screenshot/home.png" width="240" alt="Tampilan aplikasi Clean Architecture Notes">

Screenshot tersimpan di folder [`screenshot/`](screenshot/).

## 10. Penjelasan Dokumentasi Pendukung (`docs/`)

Folder `docs/` menyimpan analisis terperinci yang menjadi lampiran laporan ini.

### 10.1 `docs/ci-cd-report.md` — Laporan CI/CD

Dokumen ini menjelaskan:

- ringkasan workflow `Flutter CI`, trigger, permission, runner, dan concurrency;
- perbandingan lingkungan lokal dan CI serta alasan versi Flutter dipin;
- alur sembilan tahap pipeline dari checkout hingga upload artefak;
- konfigurasi `working-directory`, quality check, build APK/AAB, dan upload
  artefak `android-builds`;
- hasil verifikasi lokal untuk format, analyze, test, dan build;
- riwayat eksekusi CI: run pertama gagal pada step Analyze karena versi Flutter
  belum dipin, lalu run kedua sukses setelah versi Flutter dan action diperbaiki;
- rincian artefak, retensi 7 hari, versioning, batasan/risiko rilis, dan langkah
  verifikasi ulang.

### 10.2 `docs/ci-cd-findings.md` — Temuan dan Perbaikan

Dokumen ini mencatat 8 temuan utama beserta gejala, akar masalah, perbaikan,
dan pelajarannya:

| # | Temuan | Status |
|---|---|---|
| 1 | Versi Flutter belum dipin (`channel: stable`) sehingga Analyze gagal di CI | Diperbaiki dengan pin versi Flutter |
| 2 | Action lama masih memakai Node.js 20 | Diperbaiki ke action versi baru |
| 3 | Path artefak tidak mengikuti `working-directory` | Diperbaiki dengan prefix folder |
| 4 | Gradle wrapper tidak di-commit | Diverifikasi, build mengandalkan injeksi Flutter |
| 5 | Release masih ditandatangani debug key | Belum, perlu keystore produksi |
| 6 | Penanganan API key AI (fallback `shared_preferences`, key di query parameter) | Belum, perlu peninjauan keamanan |
| 7 | Action dipin ke tag major, belum commit SHA | Belum, peningkatan supply chain |
| 8 | Semua push memicu build penuh | Belum, dapat memakai `paths-ignore` |

Dokumen `docs/` merupakan catatan analisis saat pipeline disusun. Hasil
verifikasi terbaru pada README ini menggunakan Flutter 3.50.4, 104 test lulus,
dan APK release 21,2 MB sebagaimana bagian 5 dan 9.

## 11. Refleksi

1. **Masalah apa yang ditemukan otomatis sebelum perubahan di-merge?**
   Format yang tidak konsisten, lint/deprecation import `flutter/material.dart` pada Flutter 3.50.4, kegagalan unit/widget test, serta ketidaksesuaian konfigurasi build seperti versi AGP yang di bawah minimum Flutter.
2. **Informasi apa yang dibutuhkan untuk menyelidiki build yang gagal?**
   Log lengkap step yang gagal beserta exit code, commit SHA, versi Flutter/Dart dan dependency, perintah yang dijalankan, hasil test/coverage, serta path artefak yang diharapkan.
3. **Bagian mana yang masih perlu persetujuan atau pemeriksaan manual sebelum
   rilis?**
   Konfigurasi release signing/keystore, pengelolaan GitHub Actions Secrets, unggah ke Play Store, peninjauan izin dan konfigurasi Firebase, serta pengujian fungsional dan keamanan pada perangkat nyata.

## 12. Referensi

- [Codelab Minggu 13: CI/CD Automation](https://jti-polinema.github.io/flutter-codelab/13-minggu-13-ci-cd-automation/index.html)
- [`docs/ci-cd-report.md`](docs/ci-cd-report.md)
- [`docs/ci-cd-findings.md`](docs/ci-cd-findings.md)
- [GitHub Actions documentation](https://docs.github.com/actions)
- [Continuous delivery with Flutter](https://docs.flutter.dev/deployment/cd)
- [Build and release an Android app](https://docs.flutter.dev/deployment/android)
- [Using secrets in GitHub Actions](https://docs.github.com/actions/security-guides/using-secrets-in-github-actions)
- [Semantic Versioning](https://semver.org/)
