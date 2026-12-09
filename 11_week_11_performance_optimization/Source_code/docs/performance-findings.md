# Performance Findings — Campus Notify

## Kondisi Awal
- Flutter 3.47.7 (stable), Dart 3.13.5, `sdk: ^3.13.5`.
- State management: Riverpod (`flutter_riverpod` 3.5.0). Routing: `go_router` 18.1.4.
- Networking: `http` 1.6.0 (dipakai AI service). Tidak ada Dio, tidak ada cache lokal untuk AI.
- Penyimpanan key: `flutter_secure_storage` 11.2.0. Notifikasi: `firebase_messaging` 17.1.0.
- Tidak ada `Image.network` atau gambar jaringan di project.
- Pengukuran: profile mode di 24094RAD4G (fisik). Metode dan angka lengkap ada di `docs/performance-report.md`.

## Temuan 1 — Jank saat navigasi beranda ↔ pengumuman (TERUKUR)
- **Gejala:** skenario S3 (5x navigasi) menghasilkan jank 4,27% (median 10 frame per run dari ±233 frame). p50 5,76 ms, p99 median 42,37 ms.
- **Lokasi:** transisi `AppRoutes.home` → `AppRoutes.announcement` (`lib/router/app_router.dart`, `lib/pages/home_page.dart`).
- **Bukti:** frame lambat (27–44 ms) hampir seluruhnya raster: build ±0,4 ms, raster 27–43 ms. Tidak ada frame lambat yang build-bound.
- **Kategori:** CPU/Raster (GPU).
- **Penyebab (HIPOTESIS, belum terbukti):** `_AssistantHero` di `home_page.dart` memakai gradient dan `BoxShadow` dengan `blurRadius: 24`, ditambah `ClipRRect` dan dua lingkaran dekoratif. Saat transisi, layer ini dirender ulang di setiap frame. Belum dibuktikan karena DevTools Performance tidak dijalankan secara manual.
- **Dampak:** saat berpindah halaman, sebagian frame melewati budget 16,7 ms. Halaman lain (S1 scroll beranda) tidak terdampak: p99 6,34 ms, jank 0%.
- **Solusi yang diuji:** `RepaintBoundary` di sekitar `_AssistantHero`. Hasil after (median 3 run): p99 39,72 ms vs 42,37 ms, jank 4,27% vs 4,27%. Selisih berada di dalam variasi antar-run, sehingga TIDAK dinyatakan perbaikan. Perubahan dibatalkan (`home_page.dart` dikembalikan). Detail di `docs/performance-report.md`.

## Temuan 2 — Rebuild chat AI per chunk streaming (KODE TERBUKTI, TIDAK TERUKUR)
- **Gejala:** tidak terukur. Skenario S2 belum bisa dijalankan karena layanan Gemini membalas 503 "high demand" (diuji ulang 3x).
- **Lokasi:** `lib/pages/ai_chat_page.dart`, `build()` menjalankan `ref.watch(aiChatControllerProvider)` sehingga seluruh halaman, termasuk AppBar dan composer, ikut dibangun ulang setiap chunk.
- **Kategori:** CPU/Build.
- **Status:** belum diterapkan. Dampaknya tidak bisa diukur, sehingga sesuai aturan tidak diubah sekarang.

## Temuan 3 — `ref.watch` tanpa `select` di beranda (KODE TERBUKTI, DAMPAK KECIL)
- **Lokasi:** `lib/pages/home_page.dart` `build()` me-`watch` `authControllerProvider`, `pushServiceProvider`, dan `aiKeyStatusProvider`.
- **Bukti:** build p50 0,28 ms, tidak ada build di atas 16 ms pada S1 dan S3. Dampak terukur sangat kecil.
- **Status:** tidak diubah. Tidak ada bukti masalah.

## Yang diperiksa dan TIDAK menjadi masalah
- `ListView.builder` sudah dipakai di chat (`_MessageList`). Beranda dan pengumuman memakai `ListView` dengan child tetap (sedikit item), bukan daftar panjang.
- Tidak ada request API berulang: pengumuman datang lewat FCM, bukan polling. Tidak ada cache yang perlu ditambahkan.
- Controller dan subscription sudah di-dispose: `AiService` (`ref.onDispose`), `TextEditingController` dan listener di `AiChatPage`, subscription `idTokenChanges` di `AuthController`.
- Memori: PSS stabil sekitar 333–336 MB selama S1 dan S3 (kenaikan ±1 MB per skenario). Tidak ada indikasi leak dari pengukuran ini.

## Kesimpulan Temuan
- Terbukti dengan pengukuran: 1 masalah (jank raster saat navigasi, S3).
- Terbukti dari kode tetapi belum terukur: 1 masalah (rebuild chat AI, S2 terblokir).
- Tidak terbukti: rebuild beranda, request berulang, leak memori.
- Target minimal 3 temuan terbukti **tidak tercapai** dengan bukti terukur saat ini. Lihat `docs/performance-report.md` untuk status.
- Optimasi yang diterapkan dan dipertahankan: **tidak ada**. Satu kandidat diuji dan tidak memberi peningkatan terukur.
