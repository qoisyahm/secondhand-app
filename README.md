# Secondhand v1 (Flutter · Android + iOS)

Port 1:1 dari aplikasi Kotlin `WorkSpace/SecondHand` ke Flutter, supaya bisa jalan di **Android dan iOS** dengan satu kode.
Backend **tidak berubah**: Supabase project yang sama (`vqqfojsoaqapeqkxckkv`), tabel/RPC/RLS/Storage dari `SecondHand/supabase/migrations/001`–`008`.
Akun, barang, chat, dan pesanan yang sudah ada langsung terbaca di sini.

## Jalankan

```bash
flutter pub get
flutter run                      # HP Android lewat USB / simulator iOS
flutter build apk --release      # APK Android, diteken kunci yang sama dengan versi Kotlin
flutter build ipa                # iOS (wajib di Mac + Xcode + akun Apple Developer)
```

- **ID aplikasi sama dengan versi Kotlin:** Android `id.secondhand.app`, iOS `id.secondhand.app`. Versi `0.4.0+4`, lebih tinggi dari Kotlin (0.3.0, kode 3),
  dan diteken `android/secondhand-release.jks` + `android/keystore.properties` (tidak ikut git), jadi APK Flutter **terpasang sebagai update** di atas versi Kotlin.
  Setelah update, pengguna perlu masuk ulang sekali karena penyimpanan sesinya berbeda.
- **Admin:** masuk lewat form biasa, `admin@secondhand.demo` / `Admin#Secondhand26`, lalu langsung diarahkan ke aplikasi admin.
- **Akun uji transaksi:** penjual `uji.v03@secondhand.demo` / `Ujicoba2026` (@uji.tiga), pembeli `uji.pembeli@secondhand.demo` / `Pembeli2026` (@uji.pembeli).
- Di mesin ini Gradle gagal mengunduh JDK sendiri, jadi build dengan `JAVA_HOME` = JBR Android Studio (`C:\Program Files\Android\Android Studio\jbr`).

## Pembayaran Midtrans (Snap)

Kode ada di `supabase/functions/` (sudah ter-deploy): `midtrans-snap` membuat/memakai ulang transaksi Snap,
`midtrans-webhook` satu-satunya yang mengubah pesanan jadi DIBAYAR (signature atau cek status ke API Midtrans, plus nominal) atau BATAL (expire/cancel/deny),
`midtrans-cancel` dipakai tombol "Batalkan" pesanan non-COD: menutup VA/QRIS di Midtrans dulu, baru membatalkan pesanan
(kalau ternyata sudah dibayar, pesanan malah ditandai lunas). RPC `cancel_order` menolak pesanan yang sudah punya transaksi Midtrans.
Selama `app_config.midtrans_enabled = false`, aplikasi memakai pembayaran simulasi. Cara menyalakan (Sandbox):

1. Daftar di dashboard.sandbox.midtrans.com → Settings → Access Keys → Generate Server Key dengan izin
   **Snap Checkout = Write, Core API = Read, Cancel transaction = Write**, sisanya None.
   Core API Read wajib: notifikasi dari key model baru tidak lolos cek signature, jadi webhook memastikan status lewat `GET /v2/{order_id}/status`.
2. Supabase dashboard → Edge Functions → Secrets → tambah `MIDTRANS_SERVER_KEY` = Server Key tadi.
3. Midtrans dashboard → Settings → Payment → Notification URL:
   `https://vqqfojsoaqapeqkxckkv.supabase.co/functions/v1/midtrans-webhook`
4. Nyalakan: `update app_config set value = 'true' where key = 'midtrans_enabled';`

Production: ganti secret dengan Server Key production dan tambah `MIDTRANS_SNAP_URL` = `https://app.midtrans.com/snap/v1/transactions`.
Matikan lagi kapan saja dengan `midtrans_enabled = 'false'`.

## Struktur

| Folder | Isi | Padanan Kotlin |
| --- | --- | --- |
| `lib/core/tokens.dart` | Warna peran terang/gelap (`Palette`), warna tetap `K`, tipografi `T`, radius | `values/colors.xml`, `values-night`, `themes.xml` |
| `lib/core/theme.dart` | `ThemeData` terang/gelap + tema layar pembuka | `Theme.Secondhand`, `Theme.Secondhand.Dark` |
| `lib/core/ui.dart` | Ikon SVG Lucide, `Pressable`, `Shake`, `PopIn`, `RiseIn`, `CountUp`, `Pulse`, foto/avatar, dialog | `util/Motion.kt`, `util/Art.kt` |
| `lib/data/` | Model, skor kondisi, taksonomi, rekomendasi, **Repo** (Supabase) | `data/*.kt` |
| `lib/ui/` | Semua layar: start, shell (navbar + JUAL), home, search, detail, sell, chat, order, profile, misc, admin, distance (peta OSM) | `ui/**` |
| `assets/icons` | 71 ikon Lucide, dikonversi otomatis dari vector XML Android | `res/drawable/ic_*.xml` |
| `assets/photos` | Logo + 74 foto contoh Unsplash | `res/drawable-nodpi` |
| `assets/fonts` | Archivo Expanded ExtraBold + Inter | `res/font` |

Aturan desain tetap di `SecondHand/DESIGN.md`. Nilai warna, ukuran, jarak, durasi animasi, dan teksnya disalin dari layout & `res/anim` Kotlin.

## Beda yang tidak bisa dihindari

- Widget digambar Flutter sendiri, jadi efek riak saat ditekan, pantulan scroll, dan dialog sistem sedikit berbeda dari Android asli.
- Pemilih foto: Android memakai Photo Picker, sedangkan iOS memakai galeri Photos (`image_picker`).
- Peta jarak di iOS membuka Apple Maps, di Android membuka aplikasi peta bawaan (`geo:`).
- Ikon iOS dibuat dari `store_icon_512.png`. Ukuran 1024 px hasil perbesaran, jadi untuk App Store sebaiknya diganti dengan versi 1024 asli.
