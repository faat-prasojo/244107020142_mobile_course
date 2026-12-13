# Clean Architecture Notes — Testing & Quality Assurance

## 1. Tujuan Praktikum
Mengacu pada codelab Minggu 12 (lihat bagian 10). Setelah praktikum ini, target yang ingin dicapai:
- Menentukan bagian aplikasi yang perlu diuji dengan unit, widget, atau integration test.
- Menulis unit test untuk logika dan kasus tepi.
- Menguji tampilan serta interaksi widget Flutter.
- Memisahkan dependensi agar kode mudah diuji, termasuk memakai fake repository.
- Menjalankan integration test dan memakai cakupan kode sebagai bahan evaluasi.

Tambahan dari praktikum ini:
- Setiap test memeriksa perilaku yang terlihat atau dijanjikan, bukan sekadar mengeksekusi baris kode.
- Bug yang ditemukan test diperbaiki di kode produksi, lalu dijaga dengan test regresi.
- Keterbatasan pengujian didokumentasikan terbuka, bukan disembunyikan di balik angka coverage.

## 2. Strategi Pengujian
Detail lengkap ada di [`docs/testing-report.md`](docs/testing-report.md).

```text
        ┌──────────────────────────┐
        │  Integration test (1)    │  alur nyata + SQLite + navigasi
        ├──────────────────────────┤
        │  Widget test (12 baru)   │  UI, validasi, dialog, error state
        ├──────────────────────────┤
        │  Unit test (15 baru)     │  aturan bisnis, use case, fake repo
        └──────────────────────────┘
```

| Lapisan | Yang diverifikasi | Tidak diverifikasi |
|---|---|---|
| Unit murni | aturan judul, format tanggal, ringkasan performa | UI, I/O |
| Unit + fake | use case `AddNote`, `UpdateNote`, `DeleteNote`, `GetNotes`; kontrak sukses/gagal repository | SQLite, jaringan |
| Widget | render awal, validasi input, dialog, SnackBar, pencarian, error state, navigasi keluar | database nyata, platform channel |
| Integrasi | tambah catatan → buka detail → hapus, memakai `main()` dan SQLite asli | skenario jamak, rotasi, offline |

## 3. Rancangan agar Mudah Diuji
- **Fake repository** (`test/helpers/fake_note_repository.dart`) menggantikan `NoteRepository` pada unit dan widget test. Fake menyimpan data di memori, mengurutkan seperti query SQLite (`updated_at DESC`), mendukung `limit`/`offset`, dan menghitung pemanggilan (`fetchCalls`, `addCalls`, `updateCalls`, `deleteCalls`).
- **Kegagalan dapat dikonfigurasi** lewat `fetchFailure`, `addFailure`, `updateFailure`, `deleteFailure`, dan `dirtyCountFailure`. Satu fake dapat mensimulasikan sukses maupun error tanpa mengubah kode produksi.
- **Override provider** memakai `noteRepositoryProvider.overrideWithValue(fake)` di dalam `ProviderScope`, sehingga tidak ada koneksi SQLite, file, atau jaringan saat unit/widget test.
- **Waktu tetap** dipakai pada data uji (`DateTime(2026, 11, 15, ...)`) agar urutan dan label tanggal tidak bergantung pada jam sistem.
- **Viewport tetap 800 × 1600** pada widget test. Font default test (Ahem) membuat setiap glyph selebar em, sehingga layout 430 px melaporkan overflow palsu. Overflow SnackBar yang nyata tetap diperbaiki di kode produksi.
- **Key widget** (`add-note-fab`, `note-title-field`, `save-note-button`, `detail-title-field`, `delete-note-button`, dst.) menjadi kontrak stabil antara test dan UI.

## 4. Skenario yang Diuji
Rincian lengkap tiap skenario ada di [`docs/testing-report.md`](docs/testing-report.md) bagian 4.

| Kelompok | Jumlah | Contoh skenario |
|---|---|---|
| Unit validasi (`validators_test.dart`) | 5 | judul berisi teks, spasi tepi, kosong, whitespace, *zero-width space* (kasus tepi) |
| Unit use case + fake (`note_usecases_fake_test.dart`) | 10 | tambah/update/hapus sukses, input invalid, repository gagal tanpa exception |
| Widget daftar (`notes_page_widget_test.dart`) | 7 | empty state, daftar terisi, gagal memuat, validasi judul, tambah sukses/gagal, pencarian |
| Widget detail (`note_detail_page_widget_test.dart`) | 4 | data tampil, update invalid, update sukses, update gagal |
| Widget AI chat (`ai_chat_widget_test.dart`) | 1 baru | simpan API key di-trim tanpa error lifecycle |
| Integration (`integration_test/app_test.dart`) | 1 | tambah catatan → buka detail → hapus |

Setiap kelompok mencakup minimal satu kasus sukses, satu input tidak valid, dan satu kegagalan, sesuai permintaan codelab. Judul catatan pada integration test memakai timestamp (`Catatan Integrasi <epoch>`) agar setiap run memakai data unik.

## 5. Perintah dan Hasil
### 5.1 Analisis statis dan format

```text
PS ...\12_week_12_testing_quality_assurance\Source_code> flutter analyze
Analyzing Source_code...
No issues found! (ran in 54.5s)

PS ...\12-week-12-testing-quality-assurance> dart format --set-exit-if-changed lib test integration_test
Formatted 56 files (0 changed) in 0.34 seconds.
```

### 5.2 Unit dan widget test

```text
PS ...\12_week_12_testing_quality_assurance\Source_code> flutter test
00:24 +104: All tests passed!
```

Laporan coverage di [`docs/testing-report.md`](docs/testing-report.md) diukur saat suite berisi 73 test (46 test bawaan Week 7–11 + 27 test baru Week 12). Suite saat ini berisi **104 test** dan seluruhnya lulus.

### 5.3 Integration test

```text
PS ...\12_week_12_testing_quality_assurance\Source_code> flutter test integration_test/app_test.dart -d windows
00:35 +1: All tests passed!
```

Integration test dijalankan pada target **Windows desktop** karena perintah untuk perangkat Android tidak berhasil pada sesi ini:

```text
flutter test integration_test/app_test.dart -d ofscrc7dcaucssmv
```

Perangkat berada pada kondisi `mWakefulness=Dozing` / layar mati dan MIUI menolak injeksi input dari `adb shell input` (`INJECT_EVENTS` SecurityException). Upaya membangunkan layar lewat `settings put global stay_on_while_plugged_in` juga ditolak karena shell tidak memiliki `WRITE_SECURE_SETTINGS`. Target Windows memakai kode aplikasi, navigasi, provider, dan SQLite yang sama (lewat `sqflite_common_ffi`).

Catatan teknis Windows: build dari path project yang panjang gagal dengan `MSB4184 ... exceeds the OS max path limit`. Build dijalankan lewat junction `C:\w12` → folder project agar path artefak MSBuild tetap di bawah 260 karakter.

## 6. Cakupan Pengujian
Laporan dihasilkan dengan `flutter test --coverage` dan dibaca dari `coverage/lcov.info`.

| Metrik | Nilai |
|---|---|
| Line coverage total | **803 / 1060 = 75,8%** |
| File terukur | 28 |
| Branch coverage | Tidak tersedia (LCOV Dart menulis `BRF/BRH = 0/0`) |

Contoh file dengan cakupan tinggi: `lib/core/format.dart` (100%), `lib/core/validators.dart` (100%), seluruh use case notes (100%), `note_tile.dart` (100%), `cached_note_repository.dart` (92%), `notes_page.dart` (87%), `note_detail_page.dart` (77%).

Angka 75,8% **bukan target yang dikejar**. Lapisan domain dan presentasi sudah tercakup tinggi. Lapisan data yang bergantung pada platform (`note_repository_impl.dart`, `notes_database.dart`, `ai_remote_datasource.dart`) tetap 0% karena unit/widget test sengaja tidak menyentuh SQLite; lapisan itu diverifikasi lewat integration test. Ketiadaan branch coverage di LCOV Dart berarti keputusan `if/else` penting diverifikasi lewat assertion perilaku, bukan lewat angka.

## 7. Temuan dan Perbaikan
Detail lengkap ada di [`docs/testing-findings.md`](docs/testing-findings.md).

| # | Bug | Dampak | Perbaikan |
|---|---|---|---|
| 1 | Controller dialog tambah catatan dipakai setelah `dispose()` | Exception saat animasi keluar dialog | `_AddNoteDialog` memiliki dan melepas controller sendiri |
| 2 | Bug lifecycle sama pada dialog API key | Exception serupa di fitur AI | `_ApiKeyDialog` dengan controller milik `State` |
| 3 | Dialog tertutup walau validasi gagal | Input pengguna hilang | Dialog tetap terbuka saat failure, SnackBar error tampil |
| 4 | `Row` SnackBar overflow | Teks error panjang terpotong | Teks dibungkus `Expanded` |

Setiap bug memiliki test regresi yang gagal sebelum perbaikan dan lulus sesudahnya. Satu temuan lain — SnackBar hapus yang tidak konsisten terlihat setelah `Navigator.pop` pada integration test — diselesaikan dengan memverifikasi hasil yang lebih stabil (halaman detail tertutup dan catatan hilang dari daftar), sementara perilaku SnackBar tetap diuji di level widget.

## 8. Tampilan dan Screenshot

### Hasil Analyze dan Test
![Hasil flutter analyze dan flutter test](screenshot/dlutter_analyze-test.png)

### Laporan Coverage
![Laporan line coverage 75,8%](screenshot/hasil-coverage.png)

### Hasil Integration Test
![Integration test pada Windows desktop](screenshot/hasil-integration.png)

### Tampilan Aplikasi

<table>
  <tr>
    <th>Daftar catatan</th>
    <th>Detail &amp; edit catatan</th>
  </tr>
  <tr>
    <td><img src="screenshot/tampilan-daftar.png" width="240" alt="Daftar catatan"></td>
    <td><img src="screenshot/tampilan-detail.png" width="240" alt="Detail catatan"></td>
  </tr>
  <tr>
    <th colspan="2">Validasi judul: dialog tetap terbuka dan pesan error tampil</th>
  </tr>
  <tr>
    <td colspan="2"><img src="screenshot/tampilan-validasi.png" width="240" alt="Validasi judul catatan"></td>
  </tr>
</table>

Screenshot berada di folder `screenshot/`. Belum ada screenshot tambahan untuk widget test yang berjalan, karena bukti utamanya adalah keluaran `flutter test`.

## 9. Refleksi
1. **Bug yang paling mungkin terlewat tanpa test:** bug lifecycle `TextEditingController` dan dialog yang tetap tertutup saat validasi gagal. Keduanya tidak terlihat pada alur normal yang dijalankan cepat, tetapi muncul ketika test menunggu animasi selesai dan memeriksa kondisi tepat setelah tombol ditekan.
2. **Bagian yang perlu fake:** seluruh akses `NoteRepository`. Fake membuat skenario sukses dan gagal dapat dijalankan tanpa SQLite, sekaligus memastikan repository tidak dipanggil saat validasi gagal.
3. **Nilai widget test vs integration test:** widget test memeriksa detail interaksi (pesan error, dialog, SnackBar) dengan waktu yang deterministik; integration test memastikan bagian-bagian nyata (UI, use case, SQLite, navigasi) tetap tersambung dalam satu alur.
4. **Pelajarannya:** test yang hanya mengeksekusi kode tanpa assertion tidak memberi perlindungan. Nilai test berasal dari kemampuannya gagal ketika perilaku rusak.

## 10. Referensi
- [Codelab Minggu 12: Testing & Quality Assurance](https://jti-polinema.github.io/flutter-codelab/12-minggu-12-testing-quality-assurance/index.html)
- [Testing Flutter apps](https://docs.flutter.dev/testing/overview)
- [Introduction to widget testing](https://docs.flutter.dev/cookbook/testing/widget/introduction)
- [Integration testing](https://docs.flutter.dev/testing/integration-tests)
- [Dart test package](https://pub.dev/packages/test)