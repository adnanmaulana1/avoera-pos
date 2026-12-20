
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../foto_sinkron.dart';
import '../media_store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'kelola_widgets.dart' show FormLabel;
import '../ikon.dart';

/// Halaman Profil Usaha (permintaan Adnan 2026-11-14): data usaha
/// diedit di halaman sendiri — Pengaturan cukup menampilkan kartu
/// profilnya. Simpan sekaligus untuk nama, alamat, telepon.
class ProfilUsahaScreen extends StatefulWidget {
  const ProfilUsahaScreen({
    super.key,
    required this.nama,
    required this.alamat,
    required this.telepon,
    required this.onSave,
    required this.fotoPath,
    this.fotoUrl,
    required this.onSaveFoto,
  });
  final String nama;
  final String alamat;
  final String telepon;
  final void Function(String nama, String alamat, String telepon) onSave;

  /// Foto/logo usaha (berkas lokal) + penyimpannya. Foto disimpan
  /// SEGERA saat dipilih (seperti ganti foto profil di aplikasi
  /// lain) — tidak menunggu tombol Simpan Profil.
  final String? fotoPath;

  /// Alamat logo di awan (v0.58.0).
  final String? fotoUrl;
  final ValueChanged<String?> onSaveFoto;

  @override
  State<ProfilUsahaScreen> createState() => _ProfilUsahaScreenState();
}

class _ProfilUsahaScreenState extends State<ProfilUsahaScreen> {
  late String? _fotoPath = widget.fotoPath;

  /// Logo baru saja dihapus di halaman ini: URL awan lama
  /// tidak boleh tampil lagi walau objeknya belum terhapus.
  bool _logoDihapus = false;
  late final _namaCtrl = TextEditingController(text: widget.nama);
  late final _alamatCtrl = TextEditingController(text: widget.alamat);
  late final _teleponCtrl = TextEditingController(text: widget.telepon);
  String? _error;

  @override
  void dispose() {
    _namaCtrl.dispose();
    _alamatCtrl.dispose();
    _teleponCtrl.dispose();
    super.dispose();
  }

  Future<void> _pilihFoto() async {
    final sumber = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Ikon.photo_camera_outlined),
              title: const Text('Ambil dari Kamera'),
              onTap: () => Navigator.of(ctx).pop('kamera'),
            ),
            ListTile(
              leading: const Icon(Ikon.photo_library_outlined),
              title: const Text('Pilih dari Galeri'),
              onTap: () => Navigator.of(ctx).pop('galeri'),
            ),
            if (_fotoPath != null || (widget.fotoUrl != null && !_logoDihapus))
              ListTile(
                leading: Icon(Ikon.delete_outline, color: AppColors.danger),
                title: Text('Hapus Foto', style: TextStyle(color: AppColors.danger)),
                onTap: () => Navigator.of(ctx).pop('hapus'),
              ),
          ],
        ),
      ),
    );
    if (sumber == null) return;
    if (sumber == 'hapus') {
      setState(() {
        _fotoPath = null;
        _logoDihapus = true;
      });
      widget.onSaveFoto(null);
      return;
    }
    try {
      final x = await ImagePicker().pickImage(
        source: sumber == 'kamera' ? ImageSource.camera : ImageSource.gallery,
        maxWidth: 900,
        imageQuality: 82,
      );
      if (x == null) return;
      final permanen = await simpanFotoProfil(x.path);
      if (!mounted) return;
      setState(() {
        _fotoPath = permanen;
        _logoDihapus = false;
      });
      widget.onSaveFoto(permanen);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Tidak bisa membuka kamera/galeri di perangkat ini.')));
      }
    }
  }

  bool get _berubah => _namaCtrl.text != widget.nama || _alamatCtrl.text != widget.alamat || _teleponCtrl.text != widget.telepon;

  void _simpan() {
    if (_namaCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Nama usaha wajib diisi.');
      return;
    }
    widget.onSave(_namaCtrl.text.trim(), _alamatCtrl.text.trim(), _teleponCtrl.text.trim());
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profil usaha disimpan.')));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return GuardBack(
      dirty: () => _berubah,
      child: Scaffold(
        appBar: AppBar(title: const Text('Profil Usaha')),
        body: ListView(
          padding: EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, paddingBawahAman(context)),
          children: [
            Center(child: _PemilihFoto(path: _fotoPath, url: _logoDihapus ? null : widget.fotoUrl, onPilih: _pilihFoto)),
            const SizedBox(height: AppSpacing.sm),
            Center(
              child: Text('Ketuk foto untuk mengganti logo usaha.', style: AppText.caption.copyWith(color: AppColors.muted)),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(widget.nama, textAlign: TextAlign.center, style: AppText.title),
            Text('Profil ini tampil di Beranda, struk, dan laporan.', textAlign: TextAlign.center, style: AppText.caption.copyWith(color: AppColors.muted)),
            const SizedBox(height: AppSpacing.xl),
            // Kolom berikon depan (perbarui UI v0.14.1): ikon
            // Lucide redup di kiri kolom — halaman terasa
            // dirancang, bukan formulir mentah.
            const FormLabel('Nama Usaha'),
            TextField(
              controller: _namaCtrl,
              decoration: InputDecoration(
                hintText: 'cth. Kopi Senja',
                prefixIcon: Icon(Ikon.store_outlined, size: 20, color: AppColors.muted),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            const FormLabel('Alamat Usaha'),
            TextField(
              controller: _alamatCtrl,
              decoration: InputDecoration(
                hintText: 'cth. Jl. Merdeka No. 10',
                prefixIcon: Icon(Ikon.pin_outlined, size: 20, color: AppColors.muted),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            const FormLabel('Telepon / WhatsApp'),
            TextField(
              controller: _teleponCtrl,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                hintText: 'cth. 0812-3456-7890',
                prefixIcon: Icon(Ikon.phone_outlined, size: 20, color: AppColors.muted),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.md),
              Text(_error!, style: AppText.small.copyWith(color: AppColors.danger, fontWeight: FontWeight.w600)),
            ],
            const SizedBox(height: AppSpacing.xl),
            PrimaryButton(label: 'Simpan Profil', onPressed: _simpan),
          ],
        ),
      ),
    );
  }
}


/// Foto profil usaha 88px dengan lencana kamera: foto lokal bila
/// ada, selain itu kotak aksen + ikon toko.
class _PemilihFoto extends StatelessWidget {
  const _PemilihFoto({required this.path, this.url, required this.onPilih});
  final String? path;
  final String? url;
  final VoidCallback onPilih;

  @override
  Widget build(BuildContext context) {
    final kosong = Container(
      width: 88,
      height: 88,
      decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(AppRadius.lg)),
      child: Icon(Ikon.storefront, color: AppColors.card, size: 40),
    );
    final isi = FotoAwanTampil(
      kunciCache: kunciCacheLogo(url),
      pathLokal: path,
      url: url,
      fallback: kosong,
      width: 88,
      height: 88,
      radius: AppRadius.lg,
    );
    return GestureDetector(
      onTap: onPilih,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Bingkai halus memisahkan foto dari latar halaman.
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: AppColors.border),
            ),
            child: isi,
          ),
          Positioned(
            right: -4,
            bottom: -4,
            child: Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: AppColors.card,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.border),
              ),
              child: Icon(Ikon.photo_camera_outlined, size: 16, color: AppColors.accentDark),
            ),
          ),
        ],
      ),
    );
  }
}
