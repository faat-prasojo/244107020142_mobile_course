# Clean Architecture Notes — Performance Optimization

## 1. Deskripsi Aplikasi
Clean Architecture Notes adalah aplikasi catatan Flutter dengan arsitektur Feature-First dan Clean Architecture (Presentation → Domain → Data). Data catatan disimpan di SQLite lokal. Fitur lain: pencarian catatan, pengaturan tema, dan AI Note Assistant. Project ini merupakan lanjutan dari Week 7–10.

## 2. Tujuan Praktikum
Mengacu pada codelab Minggu 11 (lihat bagian 11). Setelah praktikum ini, target yang ingin dicapai:
- Menggunakan Flutter DevTools untuk profiling CPU dan memori.
- Mengidentifikasi serta mengurangi widget rebuild yang tidak diperlukan.
- Menerapkan lazy loading, pagination, dan optimasi gambar.
- Mengoptimalkan jaringan dengan caching dan strategi offline-first.
- Memperbaiki bottleneck performa pada aplikasi yang sudah ada.

Tambahan dari praktikum ini:
- Mengukur performa di perangkat Android fisik dalam mode profile.
- Menerapkan optimasi hanya jika terbukti memberi peningkatan.
- Mendokumentasikan hasil secara jujur, termasuk yang tidak berhasil.

## 3. Temuan Profiling
Detail lengkap ada di `docs/performance-findings.md`.

1. **`NotesPage` me-rebuild seluruh halaman tiap ketikan pencarian.** Halaman menonton empat provider sekaligus, sehingga AppBar, TabBar, dan header ikut dibangun ulang.
2. **`NoteTile` tidak diisolasi dari repaint tetangga.** Tidak ada `RepaintBoundary` pada item.
3. **`TextEditingController` dialog tidak di-dispose.** Potensi kebocoran memori setiap dialog dibuka.
4. **`fetchNotes()` mengambil seluruh baris tanpa limit dan tanpa cache.**
5. **API key AI dibaca ulang dari secure storage setiap pesan.** Overhead platform channel sebelum request.
6. **`imageCache` tidak dibatasi.**
7. **`filteredNotesProvider` selalu menyalin list**, walaupun query kosong.

Analisis baseline: bottleneck berada di UI thread. Rata-rata build 13,30 ms, sedangkan raster 4,75 ms.

## 4. Optimasi yang Diterapkan
Enam teknik diterapkan, memenuhi syarat minimal tiga optimasi pada modul.

| Kode | Optimasi | Teknik codelab | File utama |
|---|---|---|---|
| O1 | `const` constructor dan ekstraksi widget (`NoteTile`) | Langkah 3.1 dan 3.2 (A dan B) | `note_tile.dart` |
| O2 | `RepaintBoundary` per item dan per bubble chat | Langkah 3.3 (C) | `note_tile.dart`, `ai_chat_page.dart` |
| O3 | Riverpod `select` dan `Consumer` scoped | Langkah 3.4 (D) | `notes_page.dart`, `notes_providers.dart` |
| O4 | Cache-first repository, pagination `limit/offset` di repository, index SQLite (DB versi 2 dengan `onUpgrade`) | Langkah 3.8 (repository cache) dan 3.7 (pagination, level repository) | `cached_note_repository.dart`, `note_repository_impl.dart`, `notes_database.dart` |
| O5 | Perbaikan kebocoran controller dan batas `imageCache` (50 entri / 24 MB) | Langkah 5 (memory) dan pengaturan `imageCache` | `notes_page.dart`, `ai_chat_page.dart`, `main.dart` |
| O6 | Cache API key AI di memori | Pengurangan pembacaan berulang | `ai_remote_datasource.dart` |

Catatan:
- `ListView.builder` (Langkah 3.5) sudah dipakai sejak awal dan dipertahankan.
- `ListView.builder` sudah menambahkan `RepaintBoundary` otomatis pada setiap item. Boundary eksplisit di O2 dipertahankan untuk konsistensi, tetapi manfaatnya tidak diklaim sebagai sumber percepatan utama.
- Cache O4 bersifat cache-first dengan invalidasi saat mutasi. Codelab menyebut stale-while-revalidate, yang belum diterapkan.
- Pagination O4 baru ada di level repository (`LIMIT/OFFSET`). Infinite scroll di UI belum diterapkan.
- Teknik yang belum diterapkan: `CachedNetworkImage` (Langkah 3.6) dan Dio interceptor, karena project tidak memakai gambar jaringan maupun endpoint REST kustom.

## 5. Hasil Before/After
Pengukuran memakai harness benchmark yang sama pada kedua kondisi: 300 item, scroll 600 px per frame selama 5 detik, dan metrik `FrameTiming`. Setelah optimasi, tiga run dilakukan dengan aplikasi di-relaunch di antara run, lalu median dipakai.

| Run (setelah optimasi) | Total frame | Jank | Jank % | Avg (ms) | P95 (ms) | Worst (ms) | Build (ms) | Raster (ms) |
|---|---|---|---|---|---|---|---|---|
| 1 | 224 | 103 | 46,0% | 20,40 | 38,21 | 72,30 | 14,35 | 4,39 |
| 2 | 246 | 74 | 30,1% | 16,51 | 26,50 | 56,20 | 11,74 | 3,57 |
| 3 (median) | 225 | 95 | 42,2% | 18,31 | 30,03 | 98,62 | 13,12 | 3,63 |

Perbandingan baseline dengan median setelah optimasi:

| Metrik | Baseline | After (median) | Perubahan |
|---|---|---|---|
| Total frame (5 detik) | 217 | 225 | +8 frame (+3,7%) |
| Frame jank | 95 | 95 | 0 |
| Persentase jank | 43,8% | 42,2% | −1,6 poin |
| Rata-rata frame time | 20,10 ms | 18,31 ms | −8,9% |
| P95 frame time | 34,23 ms | 30,03 ms | −12,3% |
| Worst frame time | 212,66 ms | 98,62 ms | −53,6% |
| Rata-rata build | 13,30 ms | 13,12 ms | −1,4% |
| Rata-rata raster | 4,75 ms | 3,63 ms | −23,6% |

Interpretasi: jumlah frame jank tidak turun karena benchmark memaksa sekitar empat tile baru per frame, sehingga biaya layout teks tetap dominan. Yang membaik adalah ekor distribusi (P95 dan worst frame). Persentase jank antar-run bervariasi (30–46%) karena thermal dan penjadwalan OS pada perangkat fisik, sehingga median dipakai, bukan run terbaik.

## 6. Tampilan Aplikasi
Perangkat uji: Xiaomi 2312DRAABG, Android 15 (API 35), mode `--profile`.

### Benchmark Before dan After

<table>
  <tr>
    <th>Before optimasi</th>
    <th>After optimasi</th>
  </tr>
  <tr>
    <td><img src="screenshot/before-profile.png" width="260" alt="Before - Benchmark"></td>
    <td><img src="screenshot/after-profile.png" width="260" alt="After - Benchmark"></td>
  </tr>
</table>

### Hasil Analyze dan Test
<img src="screenshot/hasil_analyze_&amp;_test.png" width="600" alt="Hasil flutter analyze dan flutter test">

### Tampilan Aplikasi

<table>
  <tr>
    <th>Daftar catatan</th>
    <th>Detail catatan</th>
  </tr>
  <tr>
    <td><img src="screenshot/tampilan-daftar.png" width="220" alt="Daftar catatan"></td>
    <td><img src="screenshot/tampilan-detail.png" width="220" alt="Detail catatan"></td>
  </tr>
  <tr>
    <th>Pengaturan</th>
    <th>AI Note Assistant</th>
  </tr>
  <tr>
    <td><img src="screenshot/tampilan-pengaturan.png" width="220" alt="Pengaturan"></td>
    <td><img src="screenshot/tampilan-ai-chat.png" width="220" alt="AI Note Assistant"></td>
  </tr>
</table>

### Screenshot DevTools
**BELUM ADA.** Flame Chart dan heap snapshot dari DevTools belum tersedia di folder `screenshot/`.

## 7. Hasil Pengujian

| Pemeriksaan | Hasil |
|---|---|
| Flutter Analyze | PASS (No issues found) |
| Flutter Test | PASS (+77, All tests passed) |
| Profiling fisik (skenario benchmark scroll) | PASS (3 run, median dipakai) |
| Verifikasi before/after | PARSIAL: frame time ekor membaik, jumlah jank tidak berubah |
| Skenario chat AI streaming | Belum diukur |

### 8.1 Checklist Codelab Minggu 11

| Item | Status | Keterangan |
|---|---|---|
| Baseline profiling (frame time, jank count) | Selesai | Lihat bagian 5 dan `docs/performance-report.md` |
| Baseline memory usage (heap) | Belum | Belum ada pengukuran heap dengan DevTools |
| Flame Chart before/after | Belum | Screenshot yang ada adalah halaman benchmark, bukan Flame Chart DevTools |
| Identifikasi minimal 3 masalah | Selesai | Bagian 3 dan `docs/performance-findings.md` |
| Minimal 3 optimasi | Selesai | Enam optimasi (O1–O6), bagian 4 |
| Verifikasi profiling after | Selesai (parsial) | Frame time membaik, jumlah jank tidak berubah |
| Memory profiling (heap snapshot, navigasi bolak-balik) | Belum | Perbaikan `dispose()` dan batas `imageCache` sudah diterapkan, tetapi belum diverifikasi dengan heap snapshot |
| `flutter analyze` bersih | Selesai | No issues found |
| `flutter test` bersih | Selesai | +77 All tests passed |
| Nama folder screenshot `screenshots/` | Belum sesuai | Folder di project bernama `screenshot/` |

## 9. Risiko dan Trade-off
| Optimasi | Keuntungan | Biaya / risiko |
|---|---|---|
| Cache-first (O4) | Query SQLite lebih sedikit | Data bisa basi jika ada penulisan dari luar repository; dimitigasi dengan invalidasi di semua mutasi |
| `RepaintBoundary` (O2) | Isolasi paint | Menambah layer; pada `ListView` manfaatnya kecil karena sudah otomatis |
| `Consumer` scoped (O3) | Rebuild lebih sempit | Struktur widget bertambah |
| Pagination (O4) | Memori dan I/O terkendali | Perlu penanganan `hasMore`/offset di UI |
| Batas `imageCache` (O5) | Memori stabil | Gambar lama bisa perlu di-decode ulang |
| Index SQLite (O4) | Query terurut dan filter dirty lebih cepat | Biaya tulis sedikit naik; perlu migrasi versi DB |
| Cache API key (O6) | Latency pesan turun | Kunci tersimpan di memori selama proses hidup |

Keterbatasan pengukuran: satu perangkat, satu skenario benchmark, dan variasi antar-run yang besar.

## 10. Refleksi
1. **Optimasi yang paling berpengaruh:** membatasi cakupan rebuild (O3). Pada benchmark, perbaikan paling jelas terlihat di P95 dan worst frame time.
2. **Cara memastikan hasilnya valid:** kedua kondisi diuji dengan skenario yang sama, metrik `FrameTiming` yang sama, ambang jank yang jelas, dan median dari beberapa run. P95 dan worst frame lebih tepat dipakai daripada rata-rata, karena jank terjadi di ekor distribusi.
3. **Trade-off:** cache menambah kerumitan saat invalidasi, `RepaintBoundary` menambah layer, ekstraksi widget menambah jumlah kelas, dan index database menambah biaya tulis serta migrasi.
4. **Optimasi yang sengaja tidak dilakukan:** optimasi gambar dan Dio interceptor tidak diterapkan karena project ini tidak punya gambar dari jaringan maupun endpoint REST kustom.

## 11. Kesimpulan
- Enam teknik optimasi diterapkan. Median setelah optimasi menunjukkan rata-rata frame time turun 8,9%, P95 turun 12,3%, dan worst frame turun 53,6%.
- Jumlah jank tidak turun pada skenario benchmark yang ekstrem (600 px per frame).
- Rekomendasi lanjutan:
  - infinite scroll memakai `fetchNotes(limit/offset)` yang sudah tersedia di repository;
  - `itemExtent` atau `prototypeItem` bila tinggi tile dapat diseragamkan;
  - integration test performa (`flutter drive`) agar regresi frame time terdeteksi di CI;
  - `cached_network_image` bila fitur lampiran gambar diaktifkan.

## 12. Referensi
- [Codelab Minggu 11: Performance Optimization](https://jti-polinema.github.io/flutter-codelab/11-minggu-11-performance-optimization/index.html)
- [Flutter DevTools Overview](https://docs.flutter.dev/tools/devtools/overview)
- [Flutter UI Performance](https://docs.flutter.dev/perf/rendering/ui-performance)
- [Flutter Performance Best Practices](https://docs.flutter.dev/perf/best-practices)
- [cached_network_image](https://pub.dev/packages/cached_network_image)
