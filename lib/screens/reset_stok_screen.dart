import 'package:flutter/material.dart';

import '../data.dart';
import '../ikon.dart';
import '../theme.dart';
import '../widgets.dart';

/// Reset Stok (v0.62.2, permintaan klien 23 Des 2026):
/// nolkan semua stok bahan untuk input dari awal, dari
/// Zona Berbahaya Pengaturan. Nama bahan, satuan, harga,
/// dan batas minimum TETAP — yang dinolkan hanya jumlah
/// stoknya, tercatat sebagai mutasi 'reset-stok' per
/// bahan supaya perangkat lain ikut nol. Pratinjau tampil
/// sebelum apa pun berubah, konfirmasi terakhir wajib
/// ketik RESET. Penolnya dikerjakan shell lewat [onReset].
class ResetStokScreen extends StatelessWidget {
  const ResetStokScreen({
    super.key,
    required this.ingredients,
    required this.mutasi,
    required this.onReset,
  });

  /// Semua bahan perangkat ini — dasar pratinjau.
  final List<Ingredient> ingredients;

  /// Riwayat mutasi untuk nilai stok (harga efektif yang
  /// sama dengan laporan lain).
  final List<MutasiStok> mutasi;

  /// Jalankan reset stok; mengembalikan jumlah bahan yang
  /// stoknya dinolkan.
  final int Function() onReset;

  Future<void> _konfirmasiReset(BuildContext context, ({int jumlahBahan, int bahanBerstok, int totalNilai, List<Ingredient> daftar}) r) async {
    final ctrl = TextEditingController();
    final jalan = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) {
          final pas = ctrl.text.trim().toUpperCase() == 'RESET';
          return AlertDialog(
            title: const Text('Reset Stok?'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Stok ${r.bahanBerstok} bahan senilai ${rupiah(r.totalNilai)} akan dinolkan '
                  'di perangkat ini, perangkat lain, dan awan.',
                  style: AppText.small,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Nama bahan, satuan, harga, dan batas minimum tetap — yang dinolkan hanya '
                  'jumlah stoknya, supaya bisa input dari awal. Riwayat mutasi lama tetap ada. '
                  'Keputusan ini tidak bisa dibatalkan.',
                  style: AppText.small,
                ),
                const SizedBox(height: AppSpacing.lg),
                TextField(
                  controller: ctrl,
                  autocorrect: false,
                  decoration: const InputDecoration(
                    labelText: 'Ketik RESET untuk lanjut',
                    hintText: 'RESET',
                  ),
                  onChanged: (_) => setDialog(() {}),
                ),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
              PrimaryButton(
                label: 'Reset Stok',
                backgroundColor: AppColors.danger,
                onPressed: pas ? () => Navigator.of(ctx).pop(true) : null,
              ),
            ],
          );
        },
      ),
    );
    disposeControllersLater([ctrl]);
    if (jalan != true || !context.mounted) return;
    final dinolkan = onReset();
    if (context.mounted) Navigator.of(context).pop(dinolkan);
  }

  @override
  Widget build(BuildContext context) {
    final r = ringkasResetStok(ingredients, mutasi);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Ikon.arrow_back),
          tooltip: 'Kembali',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text('Reset Stok'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Text(
            'Nolkan semua stok bahan untuk input dari awal. Nama bahan tetap ada — '
            'lihat dulu pratinjaunya, tidak ada yang berubah sebelum konfirmasi terakhir.',
            style: AppText.small.copyWith(color: AppColors.muted),
          ),
          const SizedBox(height: AppSpacing.lg),
          const SectionTitle('Yang Akan Dinolkan'),
          const SizedBox(height: AppSpacing.sm),
          AppCard(
            child: r.bahanBerstok == 0
                ? Text(
                    'Semua stok bahan sudah nol. Tidak ada yang perlu direset.',
                    style: AppText.body.copyWith(color: AppColors.muted),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text('${r.bahanBerstok} dari ${r.jumlahBahan} bahan berstok', style: AppText.subtitle),
                          ),
                          Text(rupiah(r.totalNilai), style: AppText.subtitle),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      for (final i in r.daftar)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                          child: Row(
                            children: [
                              Expanded(child: Text(i.name, style: AppText.small)),
                              Text(
                                '${stockText(i.stock)} ${i.unit}',
                                style: AppText.small.copyWith(color: AppColors.muted),
                              ),
                              const SizedBox(width: AppSpacing.lg),
                              Text(
                                rupiah((i.stock * hargaBahanEfektif(i, mutasi)).round()),
                                style: AppText.small.copyWith(fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'Nama bahan, satuan, harga, dan batas minimum tidak berubah. '
                        'Riwayat mutasi lama tetap ada, penolnya tercatat sebagai mutasi reset.',
                        style: AppText.caption.copyWith(color: AppColors.muted),
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: AppSpacing.xl),
          PrimaryButton(
            label: 'Reset Stok',
            backgroundColor: AppColors.danger,
            onPressed: r.bahanBerstok == 0 ? null : () => _konfirmasiReset(context, r),
          ),
        ],
      ),
    );
  }
}
