import 'package:flutter/material.dart';

import '../data.dart';
import '../ikon.dart';
import '../theme.dart';
import '../widgets.dart';
import 'pengaturan_screen.dart' show showHapusCabangDialog;

/// Halaman Cabang (v0.29.0, permintaan Adnan): daftar semua
/// cabang beserta ringkasan penjualannya, pindah cabang
/// aktif, ubah/hapus/tambah cabang, dan tombol Tarik Semua
/// Data — sinkron paksa yang menarik seluruh data terbaru
/// dari awan supaya data antar cabang di perangkat ini
/// mutakhir.
///
/// Daftar cabang & cabang aktif dibaca lewat pengambil
/// (getter) setiap halaman dibangun ulang, BUKAN salinan
/// saat halaman dibuka: daftar di cangkang diganti objeknya
/// saat cabang dihapus/disinkron, jadi salinan akan basi —
/// halaman menyegarkan diri sesudah tiap aksi.
class CabangScreen extends StatefulWidget {
  const CabangScreen({
    super.key,
    required this.ambilBranches,
    required this.ambilActiveBranchId,
    required this.transactions,
    required this.ambilCloudAktif,
    required this.ambilLabelSinkron,
    required this.onSwitchBranch,
    required this.onEditBranch,
    required this.onDeleteBranch,
    required this.onOpenBranchWizard,
    required this.onTarikSemuaData,
    this.bolehKelola = true,
  });

  final List<Branch> Function() ambilBranches;
  final String Function() ambilActiveBranchId;
  final List<TxRecord> transactions;

  /// Sinkron awan menyala & sudah diatur di perangkat ini.
  final bool Function() ambilCloudAktif;

  /// Label sinkron terakhir (mis. "30 Nov 15.40"), boleh
  /// kosong bila belum pernah sinkron.
  final String Function() ambilLabelSinkron;

  final ValueChanged<Branch> onSwitchBranch;
  final Future<void> Function(Branch)? onEditBranch;
  final ValueChanged<Branch>? onDeleteBranch;
  final Future<void> Function() onOpenBranchWizard;

  /// Sinkron paksa menarik semua data (perbarui semua).
  final Future<void> Function() onTarikSemuaData;

  /// Role Owner/Kasir (v0.52.0): false = kasir biasa — lihat
  /// daftar cabang + pindah cabang aktif saja. Tambah/ubah/
  /// hapus cabang, omzet per cabang, dan Tarik Semua Data
  /// (sinkron manual) khusus Owner, disembunyikan.
  final bool bolehKelola;

  @override
  State<CabangScreen> createState() => _CabangScreenState();
}

class _CabangScreenState extends State<CabangScreen> {
  bool _menarik = false;
  bool _baruSelesai = false;

  Future<void> _tarik() async {
    if (_menarik) return;
    setState(() {
      _menarik = true;
      _baruSelesai = false;
    });
    await widget.onTarikSemuaData();
    if (!mounted) return;
    setState(() {
      _menarik = false;
      _baruSelesai = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final branches = widget.ambilBranches();
    final activeBranchId = widget.ambilActiveBranchId();
    final cloudAktif = widget.ambilCloudAktif();
    final labelSinkron = widget.ambilLabelSinkron();
    // Ringkasan penjualan per cabang dari data lokal:
    // jumlah transaksi lunas + omzetnya.
    final jumlahPerCabang = <String, int>{};
    final omzetPerCabang = <String, int>{};
    for (final t in widget.transactions) {
      if (t.status != 'Lunas') continue;
      jumlahPerCabang[t.branchId] = (jumlahPerCabang[t.branchId] ?? 0) + 1;
      omzetPerCabang[t.branchId] = (omzetPerCabang[t.branchId] ?? 0) + t.total;
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Cabang')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, paddingBawahAman(context)),
        children: [
          if (widget.bolehKelola) ...[
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Ikon.cloud_sync_outlined, color: AppColors.accentDark, size: 20),
                    const SizedBox(width: AppSpacing.sm),
                    Text('Sinkron Antar Cabang', style: AppText.body.copyWith(fontWeight: FontWeight.w700)),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Penjualan semua cabang tersimpan di awan. Tarik semua data agar perangkat ini memegang data terbaru dari semua cabang.',
                  style: AppText.small.copyWith(color: AppColors.muted),
                ),
                if (labelSinkron.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text('Sinkron terakhir: $labelSinkron', style: AppText.small.copyWith(color: AppColors.muted)),
                ],
                if (_baruSelesai) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text('Selesai — data semua cabang sudah ditarik.', style: AppText.small.copyWith(color: AppColors.accentDark, fontWeight: FontWeight.w700)),
                ],
                const SizedBox(height: AppSpacing.md),
                PrimaryButton(
                  label: _menarik ? 'Menarik data…' : 'Tarik Semua Data',
                  icon: Ikon.save_alt,
                  onPressed: cloudAktif && !_menarik ? _tarik : null,
                ),
                if (!cloudAktif) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Sinkron awan belum menyala di perangkat ini — nyalakan Cloud Sync di Pengaturan supaya data bisa ditarik.',
                    style: AppText.caption.copyWith(color: AppColors.warning),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          ],
          const SectionTitle('Daftar Cabang'),
          const SizedBox(height: AppSpacing.sm),
          AppCard(
            padding: EdgeInsets.zero,
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                children: [
                  for (final b in branches)
                    ListTile(
                      leading: Icon(Ikon.storefront_outlined, color: AppColors.accentDark),
                      title: Text(b.name, style: AppText.body.copyWith(fontWeight: FontWeight.w600)),
                      subtitle: Text(
                        b.id == activeBranchId
                            ? 'Cabang aktif — penjualan tercatat di sini'
                            : widget.bolehKelola
                                ? '${jumlahPerCabang[b.id] ?? 0} transaksi lunas · omzet ${rupiah(omzetPerCabang[b.id] ?? 0)} — ketuk untuk pindah'
                                : 'Ketuk untuk pindah ke cabang ini',
                        style: AppText.small.copyWith(color: AppColors.muted),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (b.id == activeBranchId) StatusChip(label: 'Aktif', color: AppColors.accent),
                          if (widget.bolehKelola && widget.onEditBranch != null)
                            IconButton(
                              tooltip: 'Ubah cabang',
                              icon: const Icon(Ikon.edit_outlined, size: 20),
                              color: AppColors.accentDark,
                              onPressed: () async {
                                await widget.onEditBranch!(b);
                                if (mounted) setState(() {});
                              },
                            ),
                          if (widget.bolehKelola && widget.onDeleteBranch != null && branches.length > 1 && b.id != activeBranchId)
                            IconButton(
                              tooltip: 'Hapus cabang',
                              icon: const Icon(Ikon.delete_outline, size: 20),
                              color: AppColors.danger,
                              onPressed: () async {
                                if (await showHapusCabangDialog(context, cabang: b)) {
                                  widget.onDeleteBranch!(b);
                                  if (mounted) setState(() {});
                                }
                              },
                            ),
                        ],
                      ),
                      onTap: b.id == activeBranchId
                          ? null
                          : () {
                              widget.onSwitchBranch(b);
                              setState(() {});
                            },
                    ),
                  if (widget.bolehKelola) const Divider(height: 1),
                  if (widget.bolehKelola)
                  ListTile(
                    leading: Icon(Ikon.add_business_outlined, color: AppColors.accentDark),
                    title: Text('Tambah Cabang', style: AppText.body.copyWith(fontWeight: FontWeight.w600)),
                    subtitle: Text('Wizard cabang baru', style: AppText.small.copyWith(color: AppColors.muted)),
                    onTap: () async {
                      await widget.onOpenBranchWizard();
                      if (mounted) setState(() {});
                    },
                  ),
                ],
              ),
            ),
          ),
          if (widget.bolehKelola) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              'Menghapus cabang tidak menghapus transaksinya — riwayat penjualan cabang itu tetap tersimpan dan tetap terbaca di Laporan.',
              style: AppText.caption.copyWith(color: AppColors.muted),
            ),
          ],
        ],
      ),
    );
  }
}
