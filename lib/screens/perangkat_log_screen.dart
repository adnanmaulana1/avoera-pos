import 'package:flutter/material.dart';

import '../data.dart';
import '../theme.dart';
import '../widgets.dart';
import '../ikon.dart';
import 'laporan_bersama.dart';

/// Perangkat & Log Masuk (v0.55.0, khusus Owner — halaman
/// log sementara permintaan Adnan): perangkat mana saja
/// yang sedang memegang akun kasir (satu akun satu
/// perangkat), riwayat masuk/keluar terakhir, jalan
/// keluar darurat mengeluarkan paksa login yang nyangkut,
/// dan mengganti nama perangkat ini.
class PerangkatLogScreen extends StatefulWidget {
  const PerangkatLogScreen({
    super.key,
    required this.catatan,
    required this.deviceId,
    required this.namaPerangkat,
    required this.onKeluarkan,
    required this.onGantiNamaPerangkat,
    this.akunLoginId,
  });

  /// Semua catatan login (aktif + riwayat), urutan bebas —
  /// halaman ini yang mengurutkan terbaru di atas.
  final List<CatatanLogin> catatan;
  final String deviceId;
  final String namaPerangkat;

  /// Keluarkan paksa satu catatan aktif (cara 'owner').
  final ValueChanged<CatatanLogin> onKeluarkan;

  /// Ganti nama perangkat ini (tersimpan lokal, ikut
  /// tercatat pada login/sesi berikutnya).
  final ValueChanged<String> onGantiNamaPerangkat;

  /// Akun yang sedang login di perangkat ini — catatannya
  /// ditandai dan tidak diberi tombol Keluarkan (keluar
  /// lewat Ganti Kasir seperti biasa).
  final String? akunLoginId;

  @override
  State<PerangkatLogScreen> createState() => _PerangkatLogScreenState();
}

class _PerangkatLogScreenState extends State<PerangkatLogScreen> {
  /// Nama perangkat yang tampil: state lokal supaya
  /// langsung berubah sesudah diganti (parameter widget
  /// halaman yang sudah ter-push tidak ikut diperbarui
  /// shell).
  late String _namaPerangkat = widget.namaPerangkat;

  static String _jam(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  static String _waktu(DateTime t) => '${labelTgl(t)} · ${_jam(t)}';

  /// "terakhir aktif" dalam kata sehari-hari.
  static String _terakhirAktif(DateTime t) {
    final beda = DateTime.now().difference(t);
    if (beda.inMinutes < 2) return 'baru saja';
    if (beda.inMinutes < 60) return '${beda.inMinutes} menit lalu';
    if (beda.inHours < 24) return '${beda.inHours} jam lalu';
    return '${beda.inDays} hari lalu';
  }

  Future<void> _gantiNama() async {
    final ctrl = TextEditingController(text: _namaPerangkat);
    final nama = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nama Perangkat Ini'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Nama ini yang tercatat saat kasir masuk dan membuka/menutup kasir dari perangkat ini. Contoh: Tablet Kasir, HP Owner.',
              style: AppText.small.copyWith(color: AppColors.muted),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: ctrl,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(hintText: 'Mis. Tablet Kasir'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Batal')),
          PrimaryButton(label: 'Simpan', onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim())),
        ],
      ),
    );
    disposeControllersLater([ctrl]);
    if (nama != null && nama.isNotEmpty && nama != _namaPerangkat) {
      widget.onGantiNamaPerangkat(nama);
      if (mounted) setState(() => _namaPerangkat = nama);
    }
  }

  Future<void> _konfirmasiKeluarkan(CatatanLogin c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Keluarkan ${c.namaAkun}?'),
        content: Text(
          'Akun ${c.namaAkun} sedang masuk di ${c.namaPerangkat} sejak ${_waktu(c.masukPada)}. '
          'Mengeluarkannya membuat akun bebas masuk di perangkat lain. '
          'Perangkat itu akan keluar sendiri saat sinkron berikutnya — penjualan yang sedang berjalan tidak dibatalkan.',
          style: AppText.body.copyWith(color: AppColors.ink),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
          PrimaryButton(
            label: 'Keluarkan',
            backgroundColor: AppColors.danger,
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );
    if (ok == true) {
      widget.onKeluarkan(c);
      if (mounted) setState(() {});
    }
  }

  Widget _barisAktif(CatatanLogin c) {
    final perangkatIni = c.deviceId == widget.deviceId;
    final sayaSendiri = perangkatIni && c.akunId == widget.akunLoginId;
    // Catatan Superadmin (v0.56.0) tampil jujur di log,
    // tapi hanya Superadmin sendiri yang bisa
    // mengeluarkannya — Owner tidak mengeluarkan yang di
    // atasnya.
    final bolehKeluarkan = !sayaSendiri && (c.akunId != idSuperadmin || widget.akunLoginId == idSuperadmin);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: AppColors.accentSoft, borderRadius: BorderRadius.circular(AppRadius.sm)),
            child: Icon(Ikon.smartphone, color: AppColors.accentDark, size: 22),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${c.namaAkun} · ${c.namaPerangkat}${perangkatIni ? ' (perangkat ini)' : ''}',
                  style: AppText.body.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Masuk ${_waktu(c.masukPada)} · terakhir aktif ${_terakhirAktif(c.terakhirAktif)}',
                  style: AppText.caption.copyWith(color: AppColors.muted),
                ),
              ],
            ),
          ),
          if (bolehKeluarkan)
            TextButton(
              onPressed: () => _konfirmasiKeluarkan(c),
              style: TextButton.styleFrom(foregroundColor: AppColors.danger),
              child: const Text('Keluarkan'),
            ),
        ],
      ),
    );
  }

  Widget _barisRiwayat(CatatanLogin c) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Ikon.history, size: 20, color: AppColors.muted),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${c.namaAkun} · ${c.namaPerangkat}',
                  style: AppText.body.copyWith(fontWeight: FontWeight.w600, color: AppColors.ink),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  c.aktif
                      ? 'Masuk ${_waktu(c.masukPada)} · masih aktif'
                      : 'Masuk ${_waktu(c.masukPada)} · keluar ${_waktu(c.keluarPada!)} (${c.labelCaraKeluar})',
                  style: AppText.caption.copyWith(color: AppColors.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final _ = Theme.of(context);
    final urut = [...widget.catatan]..sort((a, b) => b.masukPada.compareTo(a.masukPada));
    final aktif = urut.where((c) => c.aktif).toList();
    final riwayat = urut.take(50).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Perangkat & Log Masuk')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, paddingBawahAman(context)),
        children: [
          const JudulSeksi(ikon: Ikon.smartphone, teks: 'Perangkat ini'),
          const SizedBox(height: AppSpacing.sm),
          AppCard(
            padding: EdgeInsets.zero,
            child: Material(
              type: MaterialType.transparency,
              child: ListTile(
                leading: Icon(Ikon.smartphone, color: AppColors.accentDark),
                title: Text(_namaPerangkat, style: AppText.body.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink)),
                subtitle: Text('Ketuk untuk mengganti nama perangkat ini', style: AppText.small.copyWith(color: AppColors.muted)),
                trailing: Icon(Ikon.chevron_right, color: AppColors.muted),
                onTap: _gantiNama,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          const JudulSeksi(ikon: Ikon.person_outline, teks: 'Sedang masuk'),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Satu akun hanya bisa masuk di satu perangkat. Akun yang sedang masuk di perangkat lain tidak bisa masuk di sini sebelum keluar dulu.',
            style: AppText.caption.copyWith(color: AppColors.muted),
          ),
          const SizedBox(height: AppSpacing.md),
          if (aktif.isEmpty)
            const EmptyState(message: 'Belum ada akun yang sedang masuk.\nCatatan muncul sesudah kasir login.', icon: Ikon.person_outline)
          else
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
              child: Column(
                children: [
                  for (var i = 0; i < aktif.length; i++) ...[
                    if (i > 0) const GarisTipis(),
                    _barisAktif(aktif[i]),
                  ],
                ],
              ),
            ),
          const SizedBox(height: AppSpacing.xl),
          const JudulSeksi(ikon: Ikon.history, teks: 'Riwayat masuk & keluar'),
          const SizedBox(height: AppSpacing.sm),
          if (riwayat.isEmpty)
            const EmptyState(message: 'Belum ada riwayat masuk/keluar.', icon: Ikon.history)
          else
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
              child: Column(
                children: [
                  for (var i = 0; i < riwayat.length; i++) ...[
                    if (i > 0) const GarisTipis(),
                    _barisRiwayat(riwayat[i]),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}
