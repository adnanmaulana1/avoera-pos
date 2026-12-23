import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:supabase/supabase.dart';

import 'data.dart';

/// Foto produk + logo usaha ikut sinkron antar perangkat
/// (v0.58.0). Sebelumnya foto hanya berkas lokal: yang ikut
/// sinkron cuma alamat berkas di perangkat itu, perangkat
/// lain menerima alamat yang berkasnya tidak ada — tampil
/// ikon. Aturan Adnan: semua data lokal DAN awan, foto
/// adalah data.
///
/// Bentuknya: berkas foto di Supabase Storage bucket
/// `avoera-foto`, path `<kodeUsaha>/<menuId>.jpg` untuk menu
/// dan `<kodeUsaha>/logo.jpg` untuk logo. Baca publik lewat
/// URL; tulis/ubah/hapus terkunci RLS per kode usaha (folder
/// pertama path harus cocok header x-business-key). Alamat
/// yang tersinkron membawa penanda versi `?v=<cap>` — baca
/// publik sesudah timpa/hapus bisa tertahan cache CDN,
/// penanda versi membuat perangkat lain selalu melihat foto
/// terbaru. Berkas lokal tetap cache perangkat ini: tampil
/// dari lokal bila ada, selain itu unduh dari URL ke cache,
/// gagal/offline jadi ikon (dicoba lagi sinkron berikutnya).
/// Unggahan yang gagal (offline) antre lewat penanda
/// fotoKotor/businessPhotoKotor dan jalan sendiri saat
/// sinkron berikutnya — jualan tidak pernah terblokir.

const bucketFoto = 'avoera-foto';

String pathFotoMenu(String kodeUsaha, String menuId) => '$kodeUsaha/$menuId.jpg';
String pathLogoUsaha(String kodeUsaha) => '$kodeUsaha/logo.jpg';

/// URL publik foto + penanda versi anti-cache CDN.
String urlFotoPublik(String supabaseUrl, String path, int versi) {
  var url = supabaseUrl.trim();
  while (url.endsWith('/')) {
    url = url.substring(0, url.length - 1);
  }
  return '$url/storage/v1/object/public/$bucketFoto/$path?v=$versi';
}

/// Penanda versi dari URL foto tersinkron (0 bila tidak ada).
int versiDariUrlFoto(String? url) {
  if (url == null) return 0;
  final v = Uri.tryParse(url)?.queryParameters['v'];
  return int.tryParse(v ?? '') ?? 0;
}

/// Usaha ini siap unggah foto? Butuh alamat + kunci + kode
/// usaha. Belum siap (usaha baru belum sinkron / belum
/// gabung) = foto tetap lokal, unggah menyusul.
bool fotoAwanSiap(AppSettings s) =>
    s.supabaseUrl.trim().isNotEmpty && s.supabaseAnonKey.trim().isNotEmpty && s.businessKey.trim().isNotEmpty;

SupabaseClient _klienFoto(AppSettings s) {
  var url = s.supabaseUrl.trim();
  while (url.endsWith('/')) {
    url = url.substring(0, url.length - 1);
  }
  return SupabaseClient(
    url,
    s.supabaseAnonKey.trim(),
    headers: {'x-business-key': s.businessKey.trim()},
    authOptions: const AuthClientOptions(autoRefreshToken: false),
  );
}

/// Jahitan tes (pola jahitanHapusCloud): bila diisi, dipakai
/// menggantikan panggilan Storage sungguhan. Produksi null.
Future<bool> Function(AppSettings settings, String path, List<int> bytes)? jahitanUnggahFoto;
Future<bool> Function(AppSettings settings, String path)? jahitanHapusFoto;
Future<List<int>?> Function(String url)? jahitanUnduhFoto;

/// Unggah/timpa satu berkas foto. True = mendarat di awan.
/// Gagal apa pun (offline, RLS, timeout) = false, pemanggil
/// membiarkan penanda kotor menyala untuk dicoba lagi.
Future<bool> unggahFotoAwan(AppSettings settings, String path, List<int> bytes) async {
  final jahitan = jahitanUnggahFoto;
  if (jahitan != null) return jahitan(settings, path, bytes);
  if (!fotoAwanSiap(settings)) return false;
  final client = _klienFoto(settings);
  try {
    await client.storage
        .from(bucketFoto)
        .uploadBinary(path, Uint8List.fromList(bytes), fileOptions: const FileOptions(upsert: true, contentType: 'image/jpeg'))
        .timeout(const Duration(seconds: 20));
    return true;
  } catch (_) {
    return false;
  } finally {
    await client.dispose();
  }
}

/// Hapus satu objek foto di awan. True = terhapus (atau
/// memang sudah tidak ada). Gagal = false, antre dicoba lagi.
Future<bool> hapusFotoAwan(AppSettings settings, String path) async {
  final jahitan = jahitanHapusFoto;
  if (jahitan != null) return jahitan(settings, path);
  if (!fotoAwanSiap(settings)) return false;
  final client = _klienFoto(settings);
  try {
    await client.storage.from(bucketFoto).remove([path]).timeout(const Duration(seconds: 20));
    return true;
  } catch (_) {
    return false;
  } finally {
    await client.dispose();
  }
}

/// Unduh foto dari URL publiknya. Null = gagal/offline —
/// tampilan jadi ikon, dicoba lagi nanti.
Future<List<int>?> unduhFotoAwan(String url) async {
  final jahitan = jahitanUnduhFoto;
  if (jahitan != null) return jahitan(url);
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
  try {
    final req = await client.getUrl(Uri.parse(url)).timeout(const Duration(seconds: 15));
    final resp = await req.close().timeout(const Duration(seconds: 15));
    if (resp.statusCode != 200) return null;
    final bytes = <int>[];
    await for (final potong in resp.timeout(const Duration(seconds: 15))) {
      bytes.addAll(potong);
      if (bytes.length > 8 * 1024 * 1024) return null; // foto menu tidak sebesar ini
    }
    return bytes.isEmpty ? null : bytes;
  } catch (_) {
    return null;
  } finally {
    client.close(force: true);
  }
}

// ---------- Cache foto lokal (unduhan perangkat lain) ----------

String? _folderCacheFoto;

/// Siapkan folder cache foto (sekali per jalan aplikasi).
/// Di tes, folder bisa ditunjuk langsung lewat
/// [folderCacheFotoUntukTes].
Future<String?> siapkanFolderCacheFoto() async {
  if (_folderCacheFoto != null) return _folderCacheFoto;
  try {
    final dir = await getApplicationDocumentsDirectory().timeout(const Duration(seconds: 3));
    final folder = Directory('${dir.path}/foto_cache');
    if (!await folder.exists()) await folder.create(recursive: true);
    _folderCacheFoto = folder.path;
  } catch (_) {
    // Lingkungan tanpa folder dokumen (tes) — cache mati,
    // tampilan jatuh ke berkas lokal/ikon seperti biasa.
  }
  return _folderCacheFoto;
}

/// Jahitan tes: tunjuk folder cache foto ke folder sementara.
void folderCacheFotoUntukTes(String? path) => _folderCacheFoto = path;

/// Kunci cache satu foto: menu per versi (ganti foto = kunci
/// baru, cache lama tidak pernah tampil lagi), logo sama.
String kunciCacheFotoMenu(MenuItem m) => 'menu-${m.id}-${versiDariUrlFoto(m.fotoUrl)}';
String kunciCacheLogo(String? url) => 'logo-${versiDariUrlFoto(url)}';

File? _berkasCache(String kunci) {
  final folder = _folderCacheFoto;
  if (folder == null) return null;
  return File('$folder/$kunci.jpg');
}

/// Berkas cache bila sudah ada di perangkat ini.
File? cacheFotoAda(String kunci) {
  final f = _berkasCache(kunci);
  if (f == null) return null;
  try {
    return f.existsSync() && f.lengthSync() > 0 ? f : null;
  } catch (_) {
    return null;
  }
}

Future<File?> simpanCacheFoto(String kunci, List<int> bytes) async {
  await siapkanFolderCacheFoto();
  final f = _berkasCache(kunci);
  if (f == null) return null;
  try {
    // Sinkron: berkas foto kecil (<=900px), dan alur
    // unduh→cache→tampil selesai dalam satu putaran.
    f.writeAsBytesSync(bytes, flush: true);
    return f;
  } catch (_) {
    return null;
  }
}

/// Bersihkan semua cache foto lokal (Keluar dari Usaha /
/// Reset Total): cache unduhan + foto menu + foto profil.
/// Objek di awan TIDAK disentuh di sini.
Future<void> bersihkanCacheFotoLokal() async {
  try {
    final dir = await getApplicationDocumentsDirectory().timeout(const Duration(seconds: 3));
    for (final nama in ['foto_cache', 'menu_foto', 'profil_foto']) {
      final folder = Directory('${dir.path}/$nama');
      if (await folder.exists()) await folder.delete(recursive: true);
    }
  } catch (_) {
    // Berkas sudah tidak ada — abaikan.
  }
  _folderCacheFoto = null;
}

// ---------- Antrean unggah (migrasi + offline) ----------

/// Menu ini menunggu unggah foto? Foto dipilih/diganti di
/// perangkat ini (fotoKotor) ATAU foto lama sebelum v0.58.0
/// (berkas lokal ada, fotoUrl belum ada) — migrasi otomatis
/// supaya foto lama di tablet kafe naik tanpa foto ulang.
/// Alamat asing (berkas tidak ada lokal) tidak diantrekan
/// dan datanya tidak dihapus.
bool menuMenungguUnggahFoto(MenuItem m, bool Function(String path) berkasAda) {
  final path = m.imagePath;
  if (path == null || path.isEmpty) return false;
  if (!berkasAda(path)) return false;
  return m.fotoKotor || (m.fotoUrl == null || m.fotoUrl!.isEmpty);
}

/// Hasil sekali proses antrean foto.
class HasilProsesFoto {
  const HasilProsesFoto({this.terunggah = 0, this.berubah = false});
  final int terunggah;

  /// Ada field menu/logo yang berubah (perlu disimpan +
  /// ditandai kotor supaya ikut sinkron ini juga).
  final bool berubah;
}

/// Proses antrean unggah foto menu + logo. Dipanggil shell
/// SEBELUM sinkron mengunggah data, supaya fotoUrl yang baru
/// terisi ikut terkirim pada sinkron yang sama. Kegagalan
/// per foto tidak menghentikan yang lain; penanda kotor
/// tetap menyala dan dicoba lagi sinkron berikutnya.
Future<HasilProsesFoto> prosesAntreanFoto({
  required AppSettings settings,
  required List<MenuItem> menus,
  bool Function(String path)? berkasAda,
  Future<List<int>?> Function(String path)? bacaBerkas,
  int Function()? capVersi,
}) async {
  if (!fotoAwanSiap(settings)) return const HasilProsesFoto();
  final ada = berkasAda ?? (p) => File(p).existsSync();
  final baca = bacaBerkas ??
      (p) async {
        try {
          return await File(p).readAsBytes();
        } catch (_) {
          return null;
        }
      };
  final cap = capVersi ?? () => DateTime.now().millisecondsSinceEpoch;
  final kode = settings.businessKey.trim();
  var terunggah = 0;
  var berubah = false;
  for (final m in menus) {
    // Foto dihapus di perangkat ini (v0.58.0): penanda kotor
    // menyala tapi berkas lokal sudah kosong — objek awannya
    // dihapus (path-nya tetap, kode+id menu), fotoUrl sudah
    // dikosongkan editor supaya tampilan langsung ikon.
    if (m.fotoKotor && (m.imagePath == null || m.imagePath!.isEmpty)) {
      if (await hapusFotoAwan(settings, pathFotoMenu(kode, m.id))) {
        m.fotoUrl = null;
        m.fotoKotor = false;
        m.diubahPada = DateTime.now();
        berubah = true;
      }
      continue;
    }
    if (!menuMenungguUnggahFoto(m, ada)) continue;
    final bytes = await baca(m.imagePath!);
    if (bytes == null || bytes.isEmpty) continue;
    final path = pathFotoMenu(kode, m.id);
    if (await unggahFotoAwan(settings, path, bytes)) {
      m.fotoUrl = urlFotoPublik(settings.supabaseUrl, path, cap());
      m.fotoKotor = false;
      // Cap ubah (v0.62.1): alamat foto baru tidak kalah
      // dari salinan basi perangkat lain.
      m.diubahPada = DateTime.now();
      terunggah++;
      berubah = true;
    }
  }
  // Logo dihapus: penanda kotor + tanpa berkas lokal.
  if (settings.businessPhotoKotor &&
      (settings.businessPhotoPath == null || settings.businessPhotoPath!.isEmpty)) {
    if (await hapusFotoAwan(settings, pathLogoUsaha(kode))) {
      settings.businessPhotoUrl = null;
      settings.businessPhotoKotor = false;
      settings.diubahPadaBagian['profil'] = DateTime.now().toUtc().toIso8601String();
      berubah = true;
    }
  }
  // Logo usaha: antre bila ditandai kotor, atau migrasi
  // (berkas lokal ada, URL awan belum ada).
  final logoPath = settings.businessPhotoPath;
  final logoMenunggu = logoPath != null &&
      logoPath.isNotEmpty &&
      ada(logoPath) &&
      (settings.businessPhotoKotor || (settings.businessPhotoUrl == null || settings.businessPhotoUrl!.isEmpty));
  if (logoMenunggu) {
    final bytes = await baca(logoPath);
    if (bytes != null && bytes.isNotEmpty) {
      final path = pathLogoUsaha(kode);
      if (await unggahFotoAwan(settings, path, bytes)) {
        settings.businessPhotoUrl = urlFotoPublik(settings.supabaseUrl, path, cap());
        settings.diubahPadaBagian['profil'] = DateTime.now().toUtc().toIso8601String();
        settings.businessPhotoKotor = false;
        terunggah++;
        berubah = true;
      }
    }
  }
  return HasilProsesFoto(terunggah: terunggah, berubah: berubah);
}

// ---------- Tampilan foto (lokal → cache unduhan → ikon) ----------

/// Tampilkan foto dari berkas lokal / cache unduhan URL.
/// Urutan: cache unduhan versi ini → berkas lokal yang ada →
/// unduh dari URL (diam-diam, tidak memblokir) → [fallback].
/// Gagal unduh = fallback, dicoba lagi saat widget dibangun
/// ulang (mis. sesudah sinkron berikutnya).
class FotoAwanTampil extends StatefulWidget {
  const FotoAwanTampil({
    super.key,
    required this.kunciCache,
    required this.pathLokal,
    required this.url,
    required this.fallback,
    this.width,
    this.height,
    this.radius = 0,
    this.fit = BoxFit.cover,
  });

  final String kunciCache;
  final String? pathLokal;
  final String? url;
  final Widget fallback;
  final double? width;
  final double? height;
  final double radius;
  final BoxFit fit;

  @override
  State<FotoAwanTampil> createState() => _FotoAwanTampilState();
}

class _FotoAwanTampilState extends State<FotoAwanTampil> {
  File? _berkas;
  bool _mencoba = false;

  @override
  void initState() {
    super.initState();
    _siapkan();
  }

  @override
  void didUpdateWidget(FotoAwanTampil lama) {
    super.didUpdateWidget(lama);
    if (lama.kunciCache != widget.kunciCache || lama.url != widget.url || lama.pathLokal != widget.pathLokal) {
      _berkas = null;
      _mencoba = false;
      _siapkan();
    }
  }

  File? _lokalAda() {
    final p = widget.pathLokal;
    if (p == null || p.isEmpty) return null;
    final f = File(p);
    try {
      return f.existsSync() && f.lengthSync() > 0 ? f : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> _siapkan() async {
    // Cache unduhan versi ini menang: itu foto terbaru dari
    // awan. Berkas lokal dipakai bila cache belum ada (foto
    // perangkat ini sendiri, atau belum terunduh).
    var f = cacheFotoAda(widget.kunciCache) ?? _lokalAda();
    if (f != null) {
      if (mounted) setState(() => _berkas = f);
      return;
    }
    final url = widget.url;
    if (url == null || url.isEmpty || _mencoba) return;
    _mencoba = true;
    await siapkanFolderCacheFoto();
    f = cacheFotoAda(widget.kunciCache);
    if (f != null) {
      if (mounted) setState(() => _berkas = f);
      return;
    }
    final bytes = await unduhFotoAwan(url);
    if (bytes == null) return; // ikon; dicoba lagi nanti
    final tersimpan = await simpanCacheFoto(widget.kunciCache, bytes);
    if (tersimpan != null && mounted) setState(() => _berkas = tersimpan);
  }

  @override
  Widget build(BuildContext context) {
    final f = _berkas ?? cacheFotoAda(widget.kunciCache) ?? _lokalAda();
    if (f == null) return widget.fallback;
    final gambar = Image.file(
      f,
      width: widget.width,
      height: widget.height,
      fit: widget.fit,
      errorBuilder: (_, _, _) => widget.fallback,
    );
    if (widget.radius <= 0) return gambar;
    return ClipRRect(borderRadius: BorderRadius.circular(widget.radius), child: gambar);
  }
}
