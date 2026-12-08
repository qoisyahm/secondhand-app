import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';

import '../core/ui.dart';
import 'common.dart';

/// Kampus/area yang bisa dipilih (titiknya dipakai menghitung jarak). Port `LocationPicker.PLACES`.
class Place {
  final String name;
  final double lat, lng;
  const Place(this.name, this.lat, this.lng);
}

const places = [
  Place('UI, Depok', -6.3606, 106.8272), Place('Gunadarma, Depok', -6.3530, 106.8410),
  Place('UNJ, Jakarta', -6.1945, 106.8790), Place('UIN, Ciputat', -6.3070, 106.7560),
  Place('Binus, Jakarta', -6.2006, 106.7820), Place('Trisakti, Jakarta', -6.1676, 106.7905),
  Place('IPB, Bogor', -6.5590, 106.7260), Place('ITB, Bandung', -6.8915, 107.6107),
  Place('Unpad, Jatinangor', -6.9262, 107.7745), Place('UGM, Yogyakarta', -7.7713, 110.3775),
  Place('ITS, Surabaya', -7.2819, 112.7948), Place('Unair, Surabaya', -7.2717, 112.7580),
];

/// Lokasi untuk jarak penjual: GPS perkiraan (izin lokasi kasar) atau pilih kampus/area.
/// Yang disimpan ke server hanya titik dibulatkan ±1 km (Repo.setLocation).
Future<void> askLocation(BuildContext context, {VoidCallback? onDone}) async {
  final choice = await showDialog<int>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Atur lokasimu'),
      content: const Text('Dipakai untuk menghitung jarak ke penjual. Kami hanya menyimpan perkiraan (±1 km), bukan lokasi tepat.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, 1), child: const Text('Pilih kampus')),
        TextButton(onPressed: () => Navigator.pop(ctx, 0), child: const Text('Pakai lokasi perkiraan')),
      ],
    ),
  );
  if (!context.mounted || choice == null) return;
  if (choice == 1) return _pickManually(context, onDone);
  try {
    if (!await Geolocator.isLocationServiceEnabled()) {
      if (context.mounted) { snack(context, 'Layanan lokasi mati. Pilih kampus saja ya.'); await _pickManually(context, onDone); }
      return;
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
    if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
      if (context.mounted) await _pickManually(context, onDone);
      return;
    }
    if (context.mounted) snack(context, 'Mencari lokasi…');
    final pos = await Geolocator.getLastKnownPosition() ??
        await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.low, timeLimit: Duration(seconds: 20)));
    // nama area = kampus terdekat dari daftar (hanya label)
    final nearest = (places.toList()..sort((a, b) => Geolocator.distanceBetween(pos.latitude, pos.longitude, a.lat, a.lng)
        .compareTo(Geolocator.distanceBetween(pos.latitude, pos.longitude, b.lat, b.lng)))).first;
    final campus = repo.me().campus;
    repo.setLocation(pos.latitude, pos.longitude, campus.isEmpty ? nearest.name : null);
    if (context.mounted) snack(context, 'Lokasi tersimpan');
    onDone?.call();
  } catch (_) {
    if (context.mounted) await _pickManually(context, onDone);
  }
}

Future<void> _pickManually(BuildContext context, VoidCallback? onDone) async {
  final i = await pickItem(context, 'Kampus / area terdekat', [for (final p in places) p.name]);
  if (i == null) return;
  final p = places[i];
  repo.setLocation(p.lat, p.lng, p.name);
  onDone?.call();
}

/// Pilih kampus dari daftar, atau ketik sendiri (tanpa titik → jarak tidak dihitung).
Future<(String, (double, double)?)?> pickCampus(BuildContext context) async {
  final i = await pickItem(context, 'Kampus / area', [for (final p in places) p.name, 'Lainnya (ketik sendiri)']);
  if (i == null || !context.mounted) return null;
  if (i < places.length) return (places[i].name, (places[i].lat, places[i].lng));
  final t = await promptText(context, 'Kampus lain', hint: 'Nama kampus / kota', ok: 'Pakai');
  final name = t?.trim() ?? '';
  return name.length >= 2 ? (name, null) : null;
}

/// No. HP disimpan "+62…"; di form ditulis tanpa awalan.
String phoneDigits(String? raw) {
  var d = (raw ?? '').replaceAll(RegExp(r'[^0-9]'), '');
  if (d.startsWith('62')) d = d.substring(2);
  if (d.startsWith('0')) d = d.substring(1);
  return d;
}
