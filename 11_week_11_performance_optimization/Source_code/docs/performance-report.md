# Performance Report — Campus Notify (Week 11)

## 1. Setup Pengukuran
- Perangkat: 24094RAD4G, serial XGAEX8EEG6SSCYNV, Android 16 (API 36), arm64, fisik.
- Flutter 3.47.7 (stable), Dart 3.13.5.
- Mode: `flutter run --profile -d XGAEX8EEG6SSCYNV`.
- Package: `com.example.uweek_11_performance_optimization`.
- Metode frame: event `Flutter.Frame` dari VM service (`elapsed`, `build`, `raster`, dalam mikrodetik). Jank = frame > 16,7 ms. Dibaca lewat WebSocket saat skenario berjalan.
- `dumpsys gfxinfo` TIDAK dipakai: tidak mencatat frame aplikasi Flutter ini (0 frame pada uji awal).
- Memori: `dumpsys meminfo <package>` (TOTAL PSS) sebelum dan sesudah skenario.
- Skenario ADB: swipe dan tap dengan koordinat yang sama di setiap run.

## 2. Skenario
- **S1 (beranda, scroll):** 8x swipe naik-turun (y 1900↔600, 300 ms).
- **S3 (navigasi):** 5x: tap "Lihat semua" (890,1313) → swipe → tap kembali (78,188).
- **S2 (chat AI):** TIDAK TERUKUR. Layanan Gemini membalas HTTP 503 "high demand" pada setiap percobaan, termasuk uji langsung ke endpoint (dicek 4x selama sesi). Status: NOT TESTED.
- **S4 (pull-to-refresh):** NOT TESTED. Beranda dan pengumuman tidak memiliki pull-to-refresh.
- **S5 (offline notes):** NOT TESTED. Project ini tidak memiliki fitur offline notes.

## 3. Baseline (sesi build tanpa perubahan kode performa)

| Skenario | Run | Frame | Jank | Jank % | p50 (ms) | p90 (ms) | p95 (ms) | p99 (ms) | PSS sebelum→sesudah (KB) |
|---|---|---|---|---|---|---|---|---|---|
| S1 | 1 | 689 | 2 | 0,29 | 5,69 | 6,32 | 6,74 | 8,45 | 169765 → 332987 |
| S1 | 2 | 700 | 0 | 0 | 3,86 | 4,48 | 5,10 | 6,10 | 332474 → 333597 |
| S1 | 3 | 692 | 0 | 0 | 3,84 | 4,58 | 5,01 | 6,34 | 333334 → 334639 |
| S3 | 1 | 230 | 11 | 4,78 | 5,80 | 7,13 | 11,02 | 46,09 | 334359 → 335967 |
| S3 | 2 | 231 | 10 | 4,33 | 5,76 | 6,92 | 8,18 | 40,44 | 335651 → 336372 |
| S3 | 3 | 234 | 10 | 4,27 | 5,66 | 6,36 | 7,75 | 42,37 | 336053 → 336569 |

Catatan: S1 run 1 adalah outlier (scroll pertama setelah launch). Run 1 juga memiliki PSS awal yang lebih rendah karena aplikasi baru dimulai.

Catatan awal (sesi pertama, sebelum login ulang): S1 median p50 3,86 ms, jank 0%; S3 median p50 5,70 ms, p99 40,85 ms, jank 3,42%. Angka tersebut konsisten dengan baseline di atas.

## 4. Eksperimen Optimasi
- **Hipotesis:** frame lambat saat transisi S3 disebabkan raster (build hanya ±0,4 ms, raster 27–44 ms). Hero beranda (`_AssistantHero` di `lib/pages/home_page.dart`) memakai gradient dan `BoxShadow` blur 24 yang dirender ulang setiap frame transisi.
- **Perubahan yang diuji:** `RepaintBoundary` di sekitar `_AssistantHero` (satu widget, tanpa perubahan lain).
- **Hasil:** lihat bagian 5.
- **Keputusan:** perubahan DIBATALKAN. Hasilnya tidak memberi peningkatan yang berarti, sehingga `home_page.dart` dikembalikan ke kondisi semula sesuai aturan praktikum (jangan mengklaim perbaikan jika angka after tidak lebih baik).

## 5. Perbandingan Before / After (median 3 run)

Sesi before: baseline bagian 3 (build tanpa perubahan).
Sesi after: build dengan `RepaintBoundary` (eksperimen, dibatalkan setelah pengukuran).

| Skenario | Metrik | Before (median) | After (median) | Perubahan | Keterangan |
|---|---|---|---|---|---|
| S1 | p50 (ms) | 3,86 | 3,83 | −0,8% | Tidak berbeda berarti |
| S1 | p99 (ms) | 6,34 | 6,07 | −4,3% | Dalam rentang variasi antar-run |
| S1 | Jank (%) | 0 | 0 | 0 | Tidak berubah |
| S3 | p50 (ms) | 5,76 | 5,60 | −2,8% | Dalam rentang variasi antar-run |
| S3 | p99 (ms) | 42,37 | 39,72 | −6,3% | Rentang before 40,44–46,09; after 38,41–45,17 (tumpang tindih) |
| S3 | Jank (%) | 4,27 | 4,27 | 0 | Jumlah jank per run 10 pada median kedua sesi |
| S1 | PSS akhir (KB) | 334639 | 330695 | — | Tidak relevan untuk keputusan |

Kesimpulan perbandingan: selisih S3 p99 (−6,3%) berada di dalam rentang variasi antar-run sehingga TIDAK dinyatakan sebagai peningkatan. Jank S3 tidak berubah.

## 6. Memori
- PSS selama S1 dan S3 stabil di kisaran 330–336 MB. Kenaikan per skenario sekitar 0,7–1,2 MB. Tidak ada indikasi leak dari pengukuran ini.
- Heap Snapshot dan Memory tab DevTools TIDAK dilakukan (lihat bagian 7).

## 7. Yang Belum Dilakukan (MENUNGGU INPUT MANUAL)
- **DevTools Performance (Flame Chart) before/after:** `screenshots/before-profile.png` dan `screenshots/after-profile.png`. MENUNGGU INPUT MANUAL. Langkah: buka URL DevTools dari output `flutter run`, tab Performance, Record → scroll beranda → buka pengumuman → kembali (ulangi 5x) → Stop. Simpan screenshot Flame Chart.
- **DevTools Memory (heap snapshot):** `screenshots/memory-before.png` dan `screenshots/memory-after.png`. MENUNGGU INPUT MANUAL. Langkah: tab Memory → snapshot → navigasi beranda ↔ pengumuman 5x → snapshot → bandingkan.
- Agen tidak membuat atau memalsukan screenshot DevTools.

## 8. Optimasi yang Diterapkan
- **Tidak ada optimasi performa yang dipertahankan.** Satu-satunya kandidat (`RepaintBoundary` pada hero beranda) tidak memberi peningkatan yang dapat dibuktikan.
- Perubahan kode yang dipertahankan bukan optimasi performa, melainkan perbaikan agar aplikasi bisa dibangun dan diuji:
  - `pubspec.yaml`: dependency disalin dari Week 10 dan `name` diubah menjadi `campus_notify_ai` (sesuai import di `lib/` dan `test/`).
  - `android/app/build.gradle.kts` dan `android/app/src/main/kotlin/.../MainActivity.kt`: spasi di akhir `namespace`, `applicationId`, dan `package` dihapus.
  - `test/widget_test.dart`: template counter bawaan (merujuk `MyApp` yang tidak ada) diganti smoke test halaman login.

## 9. Hasil Pengujian
- `flutter analyze`: **No issues found**.
- `flutter test`: **32 lulus, 0 gagal**. Catatan: `ai_chat_controller_test.dart` sempat gagal "loading" di satu run penuh, tapi lulus 7/7 saat dijalankan sendiri dan run penuh berikutnya hijau. Ini dicatat sebagai kemungkinan flaky.
- `flutter build apk --profile`: **Built** `app-profile.apk` (77,4 MB).
- `flutter build apk --debug`: **Built** `app-debug.apk`.

## 10. Trade-off dan Keterbatasan
- Optimasi tidak ditemukan karena jank S3 tidak dapat dijelaskan dengan pasti tanpa profil DevTools (Flame Chart / Raster). Hipotesis RepaintBoundary tidak terbukti.
- S2 (jank saat streaming chat AI) tidak dapat diukur. Dugaan rebuild per chunk di `ai_chat_page.dart` tidak bisa diuji sehingga tidak diterapkan.
- Skenario hanya di satu perangkat dan satu sesi per kondisi. Variasi antar-run cukup besar pada S3 p99 (sekitar ±4 ms).
- Pengukuran menggunakan event `Flutter.Frame` (bukan `gfxinfo`). Idle frame ikut tercatat di jendela pengukuran, sama di before dan after.
- Target minimal 3 optimasi dengan bukti terukur **tidak tercapai**.

## 11. Kesimpulan
- Kondisi performa Campus Notify pada perangkat uji sudah baik untuk beranda (p50 ~3,8 ms, tanpa jank saat scroll).
- Satu masalah terukur: jank sekitar 4% saat navigasi beranda ↔ pengumuman, dengan p99 ~40 ms. Penyebabnya belum terbukti.
- Optimasi yang diuji (RepaintBoundary) tidak memberi peningkatan terukur dan dibatalkan.
- Langkah lanjut: profil DevTools manual pada S3 untuk melihat penyebab raster, dan pemulihan layanan Gemini untuk mengukur S2.
