# Security Review — Week 15 Secure Mobile Development

Dokumen ini mencatat temuan, bukti, dampak, mitigasi, dan status hardening pada
aplikasi **Clean Architecture Notes**.

## Ringkasan Commit

| Commit | Ringkasan |
|---|---|
| `b98a014` | Migrasi API key AI ke secure storage (SEC-001). |
| `43350f5` | API key lewat header dan redaksi pesan error (SEC-002/SEC-003). |
| `60e1d7a` | Hardening manifest dan konfigurasi jaringan Android (SEC-004/SEC-005). |
| `71aca25` | Pembatasan log telemetry hanya pada build debug (SEC-006). |
| `8ca83df` | Penambahan `test/security_test.dart` untuk verifikasi keamanan. |
| `ed18e32` | Penambahan screenshot bukti keamanan. |

## SEC-001 — API key disimpan di `SharedPreferences` (M1/M9)

**Bukti sebelum:** API key Gemini disimpan sebagai plaintext di `SharedPreferences`
dengan key `ai_api_key`, sehingga dapat terbaca pada backup atau build debug.

**Perbaikan:**

- Menambahkan abstraksi `KeyStore` dan implementasi `SecureKeyStore` di
  `lib/core/security/key_store.dart` yang memakai `flutter_secure_storage` 11.2.0
  (Android Keystore / iOS Keychain).
- `AiRemoteDatasource` membaca/menulis API key melalui `KeyStore`.
- Nilai plaintext lama dimigrasikan satu kali ke secure storage lalu dihapus dari
  `SharedPreferences`.
- Jika secure storage gagal, kode **tidak** jatuh ke penyimpanan plaintext.
- Menyimpan nilai kosong akan menghapus API key dari secure store.

```dart
abstract interface class KeyStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class SecureKeyStore implements KeyStore {
  SecureKeyStore([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}
```

**Status:** Diperbaiki dan diuji melalui `test/security_test.dart`.

## SEC-002 — API key dikirim pada query string URL (M1/M5)

**Bukti sebelum:** API key ditempel pada URL request Gemini sehingga berisiko tercatat
di log, proxy, atau histori jaringan.

**Perbaikan:** endpoint dibuat tanpa query string dan API key dikirim melalui header
`x-goog-api-key`.

```dart
final endpoint =
    'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent';
final response = await _client.post(
  Uri.parse(endpoint),
  headers: {
    'Content-Type': 'application/json',
    'x-goog-api-key': apiKey,
  },
  body: jsonEncode({/* ... */}),
);
```

**Verifikasi:** test memastikan header berisi API key dan URL tidak mengandung `key=`
serta query string kosong.

**Status:** Diperbaiki dan diuji.

## SEC-003 — Pesan error dan log berpotensi membocorkan API key (M4/M6/M8)

**Bukti sebelum:** pesan format key salah menampilkan potongan API key, detail exception
mentah ditampilkan ke pengguna, dan log fallback AI mencetak pertanyaan/konteks.

**Perbaikan:**

- Pesan format key salah tidak lagi memuat potongan key.
- Exception dan body respons mentah diredaksi menjadi pesan generik
  (`Gagal menghubungi layanan.`).
- Log fallback AI hanya mencetak panjang pertanyaan (bukan isi) dan hanya pada
  `kDebugMode`.
- Dialog API key memakai `obscureText: true` pada field input.

**Status:** Diperbaiki dan diuji melalui test format key salah.

## SEC-004 — Hardening manifest Android (M8)

Perubahan pada `android/app/src/main/AndroidManifest.xml`:

```xml
<application
    ...
    android:allowBackup="false"
    android:usesCleartextTraffic="false"
    android:networkSecurityConfig="@xml/network_security_config">
```

- `allowBackup="false"` mencegah data aplikasi (termasuk preferensi dan database catatan)
  ikut tercadangkan melalui backup Android.
- `usesCleartextTraffic="false"` menolak seluruh traffic HTTP tanpa TLS.
- Permission yang diminta hanya `android.permission.INTERNET` untuk panggilan Gemini API.

**Status:** Diperbaiki pada konfigurasi.

## SEC-005 — Network security config (M5)

`android/app/src/main/res/xml/network_security_config.xml` hanya memercayai CA sistem
dan menolak cleartext untuk seluruh domain:

```xml
<network-security-config>
    <base-config cleartextTrafficPermitted="false">
        <trust-anchors>
            <certificates src="system" />
        </trust-anchors>
    </base-config>
</network-security-config>
```

**Keputusan certificate pinning:** pinning ke endpoint pihak ketiga
(`generativelanguage.googleapis.com`) sengaja **tidak** diterapkan karena risiko rotasi
sertifikat Google yang berada di luar kendali pengembang dapat memutus seluruh akses
pengguna. Keputusan ini dicatat sebagai risiko yang diterima pada
[risk register](risk-register.md).

**Status:** Diperbaiki; pinning diterima sebagai risiko.

## SEC-006 — Log telemetry dan data sensitif (M6/M8)

Perubahan pada `lib/core/monitoring/telemetry.dart`:

- Helper `_log` hanya mencetak ke `debugPrint` saat `kDebugMode` aktif sehingga build
  release tidak mencetak event/parameter ke logcat.
- `sanitizeParameters` hanya mengizinkan key `screen_name`, `feature`, `action`, `result`;
  key sensitif seperti `email`, `token`, `api_key`, `password`, `secret`, `note`, `title`,
  `body`, `content`, `query`, `user_id`, dan `uid` dibuang.
- Nilai string dipotong maksimal 64 karakter.
- `recordError` hanya menyimpan tipe error (`runtimeType`), bukan pesan error mentah.

**Status:** Diperbaiki dan diuji melalui `test/telemetry_test.dart`.

## SEC-007 — Pesan kegagalan repository masih menyisipkan detail exception (M4/M6)

**Temuan:** `AiRepositoryImpl.askAi` masih membentuk pesan
`NetworkFailure('Gagal memproses pesan AI: $e')`. Jalur umum di datasource sudah
meredaksi error, tetapi detail exception dari lapisan atas masih dapat muncul.

**Dampak:** Rendah; pesan dapat membocorkan detail internal bila exception tak terduga
lolos dari datasource.

**Mitigasi yang disarankan:** Ganti pesan menjadi generik tanpa `$e` dan tambahkan
test negatif untuk lapisan repository.

**Status:** Terbuka (risiko rendah).

## Verifikasi

- `flutter analyze` — `No issues found! (ran in 60.0s)`.
- `flutter test` — `+81: All tests passed!` termasuk `security_test.dart`,
  `telemetry_test.dart`, dan `ai_chat_widget_test.dart`.
- `flutter build appbundle --release --obfuscate --split-debug-info=build/symbols` —
  berhasil menghasilkan `build/app/outputs/bundle/release/app-release.aab` (55.7 MB)
  dan simbol di `build/symbols`.
- Pencarian statis `grep` pada `lib` untuk pola `api_key|secret|password|token` hanya
  menemukan nama key secure storage, daftar blokir telemetry, dan teks dokumentasi.

Bukti screenshot terdapat di README utama dan folder `screenshot/`.
