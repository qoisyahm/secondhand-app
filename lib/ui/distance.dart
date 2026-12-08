import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/tokens.dart';
import '../core/ui.dart';
import 'common.dart';
import 'location.dart';

/// Peta statis dari tile OpenStreetMap (tanpa library peta): titik kamu, titik penjual, garis lurus di antaranya,
/// dan lingkaran ±1 km karena lokasi yang disimpan memang perkiraan.
/// Kebijakan tile OSM: User-Agent jelas + atribusi "© OpenStreetMap contributors".
class DistanceMap extends StatefulWidget {
  final (double, double) me, other;
  const DistanceMap({super.key, required this.me, required this.other});
  @override
  State<DistanceMap> createState() => _DistanceMapState();
}

class _DistanceMapState extends State<DistanceMap> {
  static final _tiles = <String, ui.Image>{};
  static final _pending = <String>{};
  static final _http = HttpClient()..userAgent = 'SecondhandApp/0.4 (student marketplace app)';

  void _fetch(String key) {
    if (!_pending.add(key)) return;
    () async {
      try {
        final req = await _http.getUrl(Uri.parse('https://tile.openstreetmap.org/$key.png'));
        final res = await req.close();
        if (res.statusCode != 200) return;
        final bytes = await res.fold<List<int>>([], (a, b) => a..addAll(b));
        final codec = await ui.instantiateImageCodec(Uint8List.fromList(bytes));
        _tiles[key] = (await codec.getNextFrame()).image;
        if (mounted) setState(() {});
      } catch (_) {
      } finally {
        _pending.remove(key);
      }
    }();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, cs) {
        final p = _MapPainter(widget.me, widget.other, _tiles, _fetch, context.c.mist);
        return CustomPaint(size: Size(cs.maxWidth, cs.maxHeight), painter: p);
      });
}

class _MapPainter extends CustomPainter {
  final (double, double) a, b;
  final Map<String, ui.Image> tiles;
  final void Function(String) fetch;
  final Color bg;
  _MapPainter(this.a, this.b, this.tiles, this.fetch, this.bg);

  static double wx(double lng, int z) => (lng + 180) / 360 * 256 * (1 << z);
  static double wy(double lat, int z) {
    final r = lat * math.pi / 180;
    return (1 - math.log(math.tan(r) + 1 / math.cos(r)) / math.pi) / 2 * 256 * (1 << z);
  }
  static double kmPx(double km, int z, double lat) => km * 1000 / (156543.03392 * math.cos(lat * math.pi / 180) / (1 << z));

  @override
  void paint(Canvas c, Size s) {
    c.drawRect(Offset.zero & s, Paint()..color = bg);
    const pad = 56.0;
    // zoom terbesar yang masih memuat kedua titik + lingkaran ±1 km, lalu tengahkan
    var zoom = 3;
    for (var z = 16; z >= 3; z--) {
      final dx = (wx(a.$2, z) - wx(b.$2, z)).abs() + 2 * kmPx(1, z, b.$1);
      final dy = (wy(a.$1, z) - wy(b.$1, z)).abs() + 2 * kmPx(1, z, b.$1);
      if (dx <= s.width - pad && dy <= s.height - pad) { zoom = z; break; }
    }
    final cx = (wx(a.$2, zoom) + wx(b.$2, zoom)) / 2, cy = (wy(a.$1, zoom) + wy(b.$1, zoom)) / 2;
    final ox = cx - s.width / 2, oy = cy - s.height / 2;
    final n = 1 << zoom;
    final paint = Paint()..filterQuality = FilterQuality.medium;
    for (var tx = (ox / 256).floor(); tx <= ((ox + s.width) / 256).floor(); tx++) {
      for (var ty = (oy / 256).floor(); ty <= ((oy + s.height) / 256).floor(); ty++) {
        if (ty < 0 || ty >= n) continue;
        final key = '$zoom/${tx % n}/$ty';
        final img = tiles[key];
        final dst = Rect.fromLTWH(tx * 256 - ox, ty * 256 - oy, 256, 256);
        if (img != null) {
          c.drawImageRect(img, Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()), dst, paint);
        } else {
          Future.microtask(() => fetch(key));
        }
      }
    }
    final ax = wx(a.$2, zoom) - ox, ay = wy(a.$1, zoom) - oy;
    final bx = wx(b.$2, zoom) - ox, by = wy(b.$1, zoom) - oy;
    final r = kmPx(1, zoom, b.$1);
    c.drawCircle(Offset(bx, by), r, Paint()..color = const Color(0x334338CA));
    c.drawCircle(Offset(bx, by), r, Paint()..color = const Color(0x994338CA)..style = PaintingStyle.stroke..strokeWidth = 1.5);
    // garis putus-putus
    final line = Paint()..color = K.ink..strokeWidth = 3..strokeCap = StrokeCap.round;
    final len = math.sqrt(math.pow(bx - ax, 2) + math.pow(by - ay, 2));
    if (len > 0) {
      final ux = (bx - ax) / len, uy = (by - ay) / len;
      for (var d = 0.0; d < len; d += 17) {
        final e = math.min(d + 10, len);
        c.drawLine(Offset(ax + ux * d, ay + uy * d), Offset(ax + ux * e, ay + uy * e), line);
      }
    }
    void dot(double x, double y, Color col) {
      c.drawCircle(Offset(x, y), 9, Paint()..color = K.white);
      c.drawCircle(Offset(x, y), 6, Paint()..color = col);
    }
    dot(ax, ay, K.ink);
    dot(bx, by, K.accent);
    _tag(c, 'Kamu', ax, ay);
    _tag(c, 'Penjual', bx, by);
    // atribusi
    final tp = TextPainter(text: const TextSpan(text: '© OpenStreetMap contributors',
        style: TextStyle(fontFamily: 'Inter', fontSize: 10, color: K.slate)), textDirection: TextDirection.ltr)..layout();
    c.drawRect(Rect.fromLTWH(s.width - tp.width - 10, s.height - 16, tp.width + 10, 16), Paint()..color = const Color(0xCCFFFFFF));
    tp.paint(c, Offset(s.width - tp.width - 5, s.height - 14));
  }

  void _tag(Canvas c, String text, double x, double y) {
    final tp = TextPainter(text: TextSpan(text: text,
        style: const TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600, fontSize: 12, color: K.ink)), textDirection: TextDirection.ltr)..layout();
    final w = tp.width + 14;
    final rect = RRect.fromRectAndRadius(Rect.fromLTWH(x - w / 2, y - 36, w, 22), const Radius.circular(11));
    c.drawRRect(rect, Paint()..color = const Color(0xF2FFFFFF));
    tp.paint(c, Offset(x - tp.width / 2, y - 36 + (22 - tp.height) / 2));
  }

  @override
  bool shouldRepaint(_MapPainter o) => true;
}

/// Sheet "seberapa jauh dari kamu": peta + angka jarak + buka di aplikasi peta.
Future<void> distanceSheet(BuildContext context, String sellerId) {
  final seller = repo.user(sellerId);
  final me = repo.me();
  return sheet(context, (ctx) {
    final c = ctx.c;
    final hasBoth = me.lat != 0 && seller.lat != 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Jarak ke @${seller.username}', style: T.title(c.ink)),
        if (hasBoth) ...[
          const SizedBox(height: 4),
          Text(repo.distanceLabel(sellerId), style: T.archivo(c.ink, 30).copyWith(letterSpacing: -0.6)),
          const SizedBox(height: 4),
          Text('Garis lurus dari lokasimu ke ${seller.campus.isEmpty ? 'area penjual' : seller.campus}. Lokasi keduanya perkiraan ±1 km, bukan alamat tepat.',
              style: T.caption(c.steel)),
          const SizedBox(height: 16),
          Semantics(
            label: 'Peta: kamu dan penjual berjarak ${repo.distanceLabel(sellerId)}',
            child: ClipRRect(borderRadius: BorderRadius.circular(16),
                child: SizedBox(height: 260, child: DistanceMap(me: (me.lat, me.lng), other: (seller.lat, seller.lng)))),
          ),
          const SizedBox(height: 14),
          Btn('Buka di aplikasi peta', outline: true, onTap: () {
            final label = Uri.encodeComponent(seller.campus.isEmpty ? 'Area penjual' : seller.campus);
            final uri = Platform.isIOS
                ? Uri.parse('https://maps.apple.com/?ll=${seller.lat},${seller.lng}&q=$label')
                : Uri.parse('geo:${seller.lat},${seller.lng}?q=${seller.lat},${seller.lng}($label)');
            launchUrl(uri, mode: LaunchMode.externalApplication);
          }),
        ] else ...[
          const SizedBox(height: 8),
          Text(me.lat == 0 ? 'Lokasimu belum diatur, jadi jaraknya belum bisa dihitung.' : 'Penjual belum mengatur lokasinya.', style: T.body(c.slate)),
          if (me.lat == 0) ...[
            const SizedBox(height: 16),
            Btn('Atur lokasiku', onTap: () {
              Navigator.pop(ctx);
              askLocation(context, onDone: () { if (context.mounted) distanceSheet(context, sellerId); });
            }),
          ],
        ],
      ]),
    );
  });
}
