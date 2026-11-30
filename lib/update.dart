import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

import 'theme.dart';
import 'widgets.dart';
import 'package:avoera_pos/ikon.dart';

/// Pembaruan dari dalam aplikasi (diminta Adnan 2026-11-15
/// 22:02). Android TIDAK mengizinkan aplikasi memasang pembaruan
/// diam-diam di luar Play Store — yang bisa dilakukan: aplikasi
/// mengecek versi terbaru di server, mengunduh APK-nya sendiri,
/// lalu membuka pemasang Android; pengguna menekan "Pasang"
/// satu kali. Alurnya:
///
/// 1. Aplikasi membaca [urlInfoUpdate] (version.json di repo
///    GitHub publik avoera-releases, diterbitkan Muse sesudah
///    tiap build rilis Codemagic selesai). Sejak v0.10.10
///    berkas pembaruan TIDAK lagi tinggal di server Adnan —
///    keputusan Adnan 2026-11-15: servernya sering kena
///    suspend, pembaruan tidak boleh ikut mati.
/// 2. Nomor build terbaru > nomor build aplikasi → dialog
///    tawaran muncul SENDIRI sekali per versi (v0.10.12,
///    permintaan Adnan: jangan menunggu pengguna sadar /
///    membuka Pengaturan) + banner di Beranda + pemberitahuan
///    tersimpan.
/// 3. Ketuk Perbarui / banner → dialog unduh berprogress →
///    pemasang Android dibuka lewat kanal native
///    'avoera/installer' (MainActivity + FileProvider). Izin
///    "pasang aplikasi tidak dikenal" belum ada → sisi
///    Android membuka halaman izinya dan dialog memandu
///    memasang ulang tanpa unduh ulang.
const urlInfoUpdate = 'https://raw.githubusercontent.com/adnanmaulana1/avoera-releases/main/version.json';

/// Info rilis terbaru sebagaimana tertulis di version.json:
/// {kode, nama, urlApk, urlApk32, catatan}.
class InfoUpdate {
  InfoUpdate({required this.kode, required this.nama, required this.urlApk, this.catatan = '', this.urlApk32 = ''});

  /// Nomor build (angka sesudah '+' pada versi).
  final int kode;

  /// Nama versi tampil, mis. '0.10.8'.
  final String nama;

  /// APK utama — sejak v0.10.13 ini berkas KHUSUS arm64
  /// (±25 MB), bukan lagi universal 61 MB.
  final String urlApk;

  /// APK untuk HP 32-bit lama (armeabi-v7a). Kosong = tidak
  /// diterbitkan; perangkat 32-bit jatuh ke [urlApk].
  final String urlApk32;
  final String catatan;

  factory InfoUpdate.fromJson(Map<String, dynamic> j) => InfoUpdate(
        kode: (j['kode'] as num).toInt(),
        nama: j['nama'] as String,
        urlApk: j['urlApk'] as String,
        catatan: j['catatan'] as String? ?? '',
        urlApk32: j['urlApk32'] as String? ?? '',
      );
}

/// Alamat APK yang cocok untuk mesin perangkat ini
/// (v0.10.13 — unduhan ringan per jenis HP): HP 32-bit memakai
/// berkas 32-bit bila diterbitkan; sisanya berkas utama
/// (arm64). Perangkat lain (mis. emulator x86) juga jatuh ke
/// berkas utama.
String urlApkUntukPerangkat(InfoUpdate info, Abi abi) {
  if (abi == Abi.androidArm && info.urlApk32.isNotEmpty) return info.urlApk32;
  return info.urlApk;
}

/// Jahitan uji: pengambil teks HTTP bisa diganti di tes.
typedef AmbilTeks = Future<String?> Function(Uri url);

/// Jahitan uji: penentu folder tujuan unduhan APK bisa
/// diganti di tes. Bawaannya folder cache aplikasi
/// (path_provider) — lihat catatan di [unduhApk].
typedef AmbilFolderUnduh = Future<Directory> Function();

Future<String?> _ambilTeksHttp(Uri url) async {
  final client = HttpClient();
  try {
    final req = await client.getUrl(url);
    final resp = await req.close();
    if (resp.statusCode != 200) return null;
    return await resp.transform(utf8.decoder).join();
  } catch (_) {
    return null;
  } finally {
    client.close();
  }
}

/// Ambil info rilis terbaru dari server. Null = tidak bisa
/// diperiksa (offline / server bermasalah / isi rusak) — itu
/// BUKAN berarti tidak ada pembaruan.
Future<InfoUpdate?> ambilInfoUpdate({AmbilTeks? ambil, Uri? url}) async {
  final teks = await (ambil ?? _ambilTeksHttp)(url ?? Uri.parse(urlInfoUpdate));
  if (teks == null) return null;
  try {
    return InfoUpdate.fromJson(jsonDecode(teks) as Map<String, dynamic>);
  } catch (_) {
    return null;
  }
}

/// Unduh APK ke folder CACHE aplikasi (path_provider =
/// context.cacheDir di Android; FileProvider melayani dari
/// sana lewat akar `<cache-path>`). [onProgres] menerima 0..1,
/// atau null bila ukuran unduhan tak diketahui. Mengembalikan
/// null bila unduhan gagal.
///
/// Folder tujuan TIDAK BOLEH Directory.systemTemp
/// (v0.10.19): di Android folder itu adalah CODE cache
/// (…/code_cache) dan FileProvider di HP Adnan (HyperOS)
/// TETAP menolak berkas dari sana — pesan PROVIDER yang sama
/// pada uji v0.10.18 — walau `<code-cache-path>` sudah
/// terdaftar di file_paths.xml sejak v0.10.17 (terverifikasi
/// ada di dalam APK terbit). Berkas dipindah ke folder cache
/// biasa; sisi native juga punya cadangan menyalin ke
/// cacheDir bila jalur berkas ditolak.
Future<File?> unduhApk(InfoUpdate info, {required void Function(double?) onProgres, HttpClient? client, AmbilFolderUnduh? ambilFolder}) async {
  final c = client ?? HttpClient();
  try {
    final req = await c.getUrl(Uri.parse(urlApkUntukPerangkat(info, Abi.current())));
    final resp = await req.close();
    if (resp.statusCode != 200) return null;
    final folder = await (ambilFolder ?? getTemporaryDirectory)();
    final file = File('${folder.path}/avoera-${info.kode}.apk');
    final total = resp.contentLength;
    var diterima = 0;
    final sink = file.openWrite();
    await for (final potong in resp) {
      sink.add(potong);
      diterima += potong.length;
      onProgres(total > 0 ? diterima / total : null);
    }
    await sink.close();
    // Utuh? (v0.10.15) Aliran yang putus di tengah tanpa
    // melempar bisa meninggalkan APK terpotong yang lolos
    // sebagai "selesai" — pemasang lalu gagal tanpa sebab
    // jelas. Ukuran wajib sama dengan yang dijanjikan server
    // dan berkas wajib diawali tanda ZIP 'PK' (APK = ZIP).
    if (total > 0 && diterima != total) {
      await file.delete().catchError((_) => file);
      return null;
    }
    final kepala = await file.openRead(0, 2).first;
    if (kepala.length < 2 || kepala[0] != 0x50 || kepala[1] != 0x4B) {
      await file.delete().catchError((_) => file);
      return null;
    }
    return file;
  } catch (_) {
    return null;
  } finally {
    if (client == null) c.close();
  }
}

/// Ukuran berkas ramah baca: '512 KB', '24,7 MB'.
String formatUkuran(int b) {
  if (b < 0) return '…';
  if (b < 1000) return '$b B';
  if (b < 1000000) return '${(b / 1000).toStringAsFixed(0)} KB';
  return '${(b / 1000000).toStringAsFixed(1).replaceAll('.', ',')} MB';
}

/// Kecepatan unduh ramah baca: '1,5 MB/dtk'.
String formatKecepatan(int perDetik) => '${formatUkuran(perDetik)}/dtk';

/// Sisa waktu ramah baca: '±45 dtk', '±2 mnt'.
String formatSisaWaktu(int detik) {
  if (detik < 0) return '…';
  if (detik < 60) return '±$detik dtk';
  return '±${(detik / 60).ceil()} mnt';
}

/// Keadaan unduhan dari mesin unduh latar Android
/// (v0.28.0) — cermin peta yang dikirim sisi Kotlin.
class StatusUnduh {
  const StatusUnduh({required this.fase, required this.diterima, required this.total, required this.kecepatan, required this.kode, this.path, this.pesan});

  /// 'menganggur' | 'mengunduh' | 'selesai' | 'gagal' | 'batal'
  final String fase;
  final int diterima;
  final int total;
  final int kecepatan;
  final int kode;
  final String? path;
  final String? pesan;

  double? get persen => total > 0 ? diterima / total : null;

  factory StatusUnduh.dariPeta(Map<dynamic, dynamic> p) => StatusUnduh(
        fase: p['fase'] as String? ?? 'menganggur',
        diterima: (p['diterima'] as num?)?.toInt() ?? 0,
        total: (p['total'] as num?)?.toInt() ?? -1,
        kecepatan: (p['kecepatan'] as num?)?.toInt() ?? 0,
        kode: (p['kode'] as num?)?.toInt() ?? -1,
        path: p['path'] as String?,
        pesan: p['pesan'] as String?,
      );
}

/// Jembatan ke mesin unduh latar Android (v0.28.0 —
/// LayananUnduhUpdate di sisi Kotlin): unduhan PARALEL
/// 4 jalur dengan notifikasi progres, berjalan sebagai
/// layanan latar depan sehingga aplikasi boleh ditutup.
/// Kanal tidak tersedia (tes / bukan Android) → pemanggil
/// jatuh ke pengunduh Dart lama [unduhApk]. Semua panggilan
/// DIBATASI WAKTU: kanal yang tidak menjawab tidak boleh
/// membuat dialog menunggu selamanya.
class MesinUnduhNative {
  static const _kanal = MethodChannel('avoera/update');
  static const _peristiwa = EventChannel('avoera/update-events');

  Stream<StatusUnduh> get arus => _peristiwa.receiveBroadcastStream().map((e) => StatusUnduh.dariPeta(e as Map));

  /// Status terakhir dari sisi Android; null bila kanal
  /// tidak menjawab dalam 3 detik / tidak terpasang.
  Future<StatusUnduh?> status() async {
    try {
      final hasil = await _kanal.invokeMethod<dynamic>('status').timeout(const Duration(seconds: 3));
      return hasil is Map ? StatusUnduh.dariPeta(hasil) : null;
    } catch (_) {
      return null;
    }
  }

  /// True hanya bila sisi Android BENAR menjawab mulai —
  /// jawaban kosong / lewat 5 detik (kanal tidak terpasang,
  /// mis. di tes) dibaca sebagai tidak tersedia.
  Future<bool> mulai(String url, int kode) async {
    try {
      final hasil = await _kanal.invokeMethod('mulai', {'url': url, 'kode': kode}).timeout(const Duration(seconds: 5));
      return hasil == true;
    } catch (_) {
      return false;
    }
  }

  Future<void> batal() async {
    try {
      await _kanal.invokeMethod('batal').timeout(const Duration(seconds: 2));
    } catch (_) {
      // Kanal hilang: tidak ada yang perlu dibatalkan.
    }
  }
}

const _kanalPasang = MethodChannel('avoera/installer');

/// Minta Android membuka pemasang untuk APK ini (pengguna
/// tetap menekan "Pasang" di jendela sistem — itu aturan
/// Android). Hasilnya (v0.10.12):
/// - 'dibuka': jendela pemasang tampil.
/// - 'perlu-izin': izin "pasang aplikasi tidak dikenal" belum
///   diberikan; sisi Android SUDAH membuka halaman izinya —
///   pengguna mengaktifkan sekali, lalu memasang ulang.
/// - 'gagal': kanal tidak tersedia / gagal lain, mis. saat
///   berjalan di tes atau di luar Android.
/// - `gagal|<kode>: <pesan>`: sisi Android melaporkan langkah
///   yang gagal + pengecualiannya (v0.10.15 — versi lama
///   menelan pesan ini sehingga kegagalan pemasang di HP
///   Adnan tidak pernah ketahuan sebabnya; kini dialog
///   menampilkannya).
/// (Jawaban bool dari sisi Android lama diperlakukan sebagai
/// 'dibuka' bila true.)
Future<String> pasangApk(File file) async {
  try {
    final hasil = await _kanalPasang.invokeMethod<dynamic>('install', {'path': file.path});
    if (hasil == 'perlu-izin') return 'perlu-izin';
    if (hasil == 'dibuka' || hasil == true) return 'dibuka';
    return 'gagal';
  } on PlatformException catch (e) {
    return 'gagal|${e.code}: ${e.message ?? '(tanpa pesan)'}';
  } catch (_) {
    return 'gagal';
  }
}

/// Apakah versi ini perlu DITAWARKAN OTOMATIS lewat dialog
/// saat aplikasi dibuka (permintaan Adnan 2026-11-16 00:43:
/// pembaruan harus muncul sendiri, jangan menunggu pengguna
/// membuka Pengaturan / menyadari banner). Sekali per versi:
/// [kodeTawaranTerakhir] = kode tertinggi yang sudah pernah
/// ditawarkan otomatis; rilis yang lebih baru ditawarkan lagi.
bool perluTawaranUpdate({required int kodeTersedia, required int buildSaatIni, required int kodeTawaranTerakhir}) {
  return kodeTersedia > buildSaatIni && kodeTersedia > kodeTawaranTerakhir;
}

/// Banner pembaruan di puncak Beranda.
class BannerUpdate extends StatelessWidget {
  const BannerUpdate({super.key, required this.info, required this.onTap});

  final InfoUpdate info;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(AppRadius.sm)),
            child: const Icon(Ikon.system_update_alt, color: Colors.white, size: 22),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Ada versi baru — v${info.nama}', style: AppText.body.copyWith(fontWeight: FontWeight.w700)),
                Text(
                  info.catatan.isNotEmpty ? info.catatan : 'Ketuk untuk memperbarui aplikasi.',
                  style: AppText.caption.copyWith(color: AppColors.muted),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Icon(Ikon.chevron_right, size: 20, color: AppColors.muted),
        ],
      ),
    );
  }
}

/// Dialog unduh APK dengan penunjuk kemajuan. Sesudah unduhan
/// selesai, pemasang Android langsung diminta membuka.
///
/// v0.28.0 (diminta Adnan: unduhan harus paralel, memakai
/// notifikasi, dan bisa berjalan di latar belakang): tanpa
/// jahitan uji, dialog ini menggerakkan MESIN UNDUH LATAR
/// Android ([MesinUnduhNative] → LayananUnduhUpdate) —
/// unduhan 4 jalur paralel yang bisa dilanjutkan, notifikasi
/// progres sistem, dan layanan latar depan sehingga dialog
/// boleh ditutup & aplikasi boleh dimatikan di tengah
/// unduhan. Kanal native tidak tersedia → jatuh ke
/// pengunduh Dart lama di bawah ini.
///
/// Tiga ujung (v0.10.12 — dialog lama cuma bisa bilang "gagal,
/// coba dari Pengaturan", yang dikeluhkan Adnan):
/// - pemasang terbuka → dialog menutup;
/// - izin pasang belum ada → penjelasan + tombol 'Pasang'
///   untuk mencoba lagi SESUDAH pengguna mengaktifkan izin
///   (berkas yang sama, tanpa mengunduh ulang);
/// - gagal lain → pesan + 'Coba Lagi' (juga tanpa unduh ulang).
class DialogUnduhUpdate extends StatefulWidget {
  const DialogUnduhUpdate({super.key, required this.info, this.unduhFn, this.pasangFn});

  final InfoUpdate info;

  /// Jahitan uji: pengganti pengunduh / pemasang bawaan.
  final Future<File?> Function(InfoUpdate info, void Function(double?) onProgres)? unduhFn;
  final Future<String> Function(File file)? pasangFn;

  @override
  State<DialogUnduhUpdate> createState() => _DialogUnduhUpdateState();
}

class _DialogUnduhUpdateState extends State<DialogUnduhUpdate> {
  double? _progres;
  File? _file;

  /// 'unduh' | 'unduh-gagal' | 'izin' | 'gagal'
  String _fase = 'unduh';

  /// Alasan gagal asli dari sisi Android (v0.10.15), ditampilkan
  /// kecil di fase 'gagal' supaya terbaca di tangkapan layar.
  String? _detailGagal;

  /// Mode mesin unduh latar (v0.28.0): true sesudah layanan
  /// Android berhasil dimulai. Mode ini dialog BOLEH ditutup
  /// di tengah unduhan — unduhannya jalan terus di latar.
  bool _modeNative = false;
  StatusUnduh? _statusNative;
  StreamSubscription<StatusUnduh>? _langganan;
  bool _selesaiDitangani = false;
  final MesinUnduhNative _mesin = MesinUnduhNative();

  @override
  void initState() {
    super.initState();
    // Jahitan uji terpasang → jalur lama persis seperti
    // sebelumnya. Tanpa jahitan → mesin unduh latar dulu,
    // jatuh ke jalur lama bila kanalnya tidak tersedia.
    if (widget.unduhFn != null) {
      _jalankan();
    } else {
      _jalankanNative();
    }
  }

  @override
  void dispose() {
    _langganan?.cancel();
    super.dispose();
  }

  /// Jalur mesin unduh latar (v0.28.0): minta izin
  /// notifikasi, sambungkan ke aliran status, lalu mulai
  /// (atau sambung ke unduhan versi ini yang sudah jalan /
  /// sudah selesai dari notifikasi).
  Future<void> _jalankanNative() async {
    // Izin notifikasi diminta SAMBIL JALAN, tidak ditunggu:
    // unduhan tidak boleh bergantung pada jawaban izin
    // (tanpa izin pun layanan tetap jalan, hanya
    // notifikasinya yang tidak tampil di Android 13+).
    unawaited(Permission.notification.request().catchError((_) => PermissionStatus.denied));
    try {
      final awal = await _mesin.status();
      _langganan = _mesin.arus.listen(_terimaStatus, onError: (_) {});
      if (awal != null && awal.kode == widget.info.kode && awal.fase == 'selesai' && awal.path != null) {
        _file = File(awal.path!);
        _selesaiDitangani = true;
        await _cobaPasang();
        return;
      }
      if (awal == null || awal.kode != widget.info.kode || awal.fase != 'mengunduh') {
        final ok = await _mesin.mulai(urlApkUntukPerangkat(widget.info, Abi.current()), widget.info.kode);
        if (!ok) throw StateError('mesin unduh tidak menjawab');
      }
      if (mounted) setState(() => _modeNative = true);
    } catch (_) {
      // Batalkan langganan TANPA menunggu jawabannya:
      // pembatalan EventChannel meminta balasan sisi
      // platform — menunggunya bisa menggantung jalur
      // cadangan ini tepat saat ia dibutuhkan.
      final langganan = _langganan;
      if (langganan != null) unawaited(langganan.cancel());
      _langganan = null;
      await _jalankan();
    }
  }

  void _terimaStatus(StatusUnduh s) {
    if (!mounted || s.kode != widget.info.kode) return;
    switch (s.fase) {
      case 'mengunduh':
        setState(() {
          _modeNative = true;
          _statusNative = s;
          _progres = s.persen;
        });
      case 'selesai':
        if (_selesaiDitangani || s.path == null) return;
        _selesaiDitangani = true;
        _file = File(s.path!);
        _cobaPasang();
      case 'gagal':
        setState(() {
          _fase = 'unduh-gagal';
          _detailGagal = s.pesan;
        });
      case 'batal':
        Navigator.of(context).pop();
    }
  }

  Future<void> _jalankan() async {
    final unduh = widget.unduhFn ?? (InfoUpdate i, void Function(double?) cb) => unduhApk(i, onProgres: cb);
    final file = await unduh(widget.info, (p) {
      if (mounted) setState(() => _progres = p);
    });
    if (!mounted) return;
    if (file == null) {
      setState(() => _fase = 'unduh-gagal');
      return;
    }
    _file = file;
    await _cobaPasang();
  }

  Future<void> _cobaPasang() async {
    final pasang = widget.pasangFn ?? pasangApk;
    final hasil = await pasang(_file!);
    if (!mounted) return;
    switch (hasil) {
      case 'dibuka':
        Navigator.of(context).pop();
      case 'perlu-izin':
        setState(() => _fase = 'izin');
      default:
        setState(() {
          _fase = 'gagal';
          _detailGagal = hasil.startsWith('gagal|') ? hasil.substring(6) : null;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    // Mode native: dialog boleh ditutup kapan pun —
    // unduhannya jalan terus di latar belakang. Mode lama:
    // dialog terkunci selama mengunduh (perilaku lama).
    return PopScope(
      canPop: _modeNative || _fase != 'unduh',
      child: AlertDialog(
        title: Text('Memperbarui ke v${widget.info.nama}'),
        content: switch (_fase) {
          'unduh-gagal' => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Unduhan gagal. Periksa koneksi internet, lalu coba lagi.', style: AppText.body),
                if (_detailGagal != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(_detailGagal!, style: AppText.caption.copyWith(color: AppColors.muted)),
                ],
              ],
            ),
          'izin' => Text(
              'Unduhan selesai. Android meminta izin sekali saja agar Avorea boleh memasang pembaruannya sendiri — halaman izin sudah dibuka. Aktifkan "Izinkan dari sumber ini", kembali ke sini, lalu ketuk Pasang.',
              style: AppText.body,
            ),
          'gagal' => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Unduhan selesai, tetapi pemasang tidak bisa dibuka.', style: AppText.body),
                if (_detailGagal != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(_detailGagal!, style: AppText.caption.copyWith(color: AppColors.muted)),
                ],
              ],
            ),
          _ => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _progres == null ? 'Mengunduh…' : 'Mengunduh… ${(_progres! * 100).round()}%',
                  style: AppText.body,
                ),
                const SizedBox(height: AppSpacing.md),
                LinearProgressIndicator(value: _progres),
                if (_modeNative && _statusNative != null && _statusNative!.total > 0) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    '${formatUkuran(_statusNative!.diterima)} dari ${formatUkuran(_statusNative!.total)}'
                    '${_statusNative!.kecepatan > 0 ? ' · ${formatKecepatan(_statusNative!.kecepatan)} · sisa ${formatSisaWaktu(((_statusNative!.total - _statusNative!.diterima) / _statusNative!.kecepatan).round())}' : ''}',
                    style: AppText.caption.copyWith(color: AppColors.muted),
                  ),
                ],
                const SizedBox(height: AppSpacing.sm),
                Text(
                  _modeNative
                      ? 'Unduhan berjalan di latar belakang — aplikasi boleh ditutup, progresnya juga tampil di notifikasi. Sesudah selesai, tekan "Pasang" di jendela Android.'
                      : 'Sesudah unduhan selesai, tekan "Pasang" di jendela Android.',
                  style: AppText.caption.copyWith(color: AppColors.muted),
                ),
              ],
            ),
        },
        actions: [
          if (_fase == 'unduh' && _modeNative) ...[
            TextButton(
              onPressed: () async {
                await _mesin.batal();
                if (context.mounted) Navigator.of(context).pop();
              },
              child: const Text('Batalkan'),
            ),
            TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Tutup')),
          ],
          if (_fase == 'unduh-gagal') ...[
            TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Tutup')),
            if (_modeNative)
              FilledButton(
                onPressed: () {
                  setState(() {
                    _fase = 'unduh';
                    _detailGagal = null;
                    _selesaiDitangani = false;
                  });
                  _jalankanNative();
                },
                child: const Text('Coba Lagi'),
              ),
          ],
          if (_fase == 'izin' || _fase == 'gagal') ...[
            TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Tutup')),
            FilledButton(onPressed: _cobaPasang, child: Text(_fase == 'izin' ? 'Pasang' : 'Coba Lagi')),
          ],
        ],
      ),
    );
  }
}
