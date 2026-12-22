import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data.dart';
import '../theme.dart';
import '../widgets.dart';
import 'kelola_widgets.dart';
import '../ikon.dart';

/// Kelola Stok Bahan: tambah, ubah (nama, jumlah, satuan, batas), hapus.
/// Perubahan langsung tampil di layar Stok & Laporan, tersimpan permanen.
class KelolaStokScreen extends StatefulWidget {
  const KelolaStokScreen({super.key, required this.ingredients, required this.onAdd, required this.onChanged, required this.onDelete, this.onSatuanResepBerubah});

  final List<Ingredient> ingredients;
  final ValueChanged<Ingredient> onAdd;
  final VoidCallback onChanged;
  final ValueChanged<Ingredient> onDelete;

  /// Dipanggil bila satuan resep sebuah bahan berubah —
  /// cangkang mengonversi takaran resep semua menu.
  final void Function(Ingredient bahan, String satuanLama)? onSatuanResepBerubah;

  @override
  State<KelolaStokScreen> createState() => _KelolaStokScreenState();
}

/// Angka stok menerima koma atau titik sebagai pemisah desimal.
double? _parseQty(String raw) {
  final cleaned = raw.trim().replaceAll(',', '.');
  return double.tryParse(cleaned);
}

String _qtyText(double v) => stockText(v);

class _KelolaStokScreenState extends State<KelolaStokScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kelola Stok Bahan')),
      body: Column(
        children: [
          Expanded(
            child: widget.ingredients.isEmpty
                ? const EmptyState(message: 'Belum ada bahan.\nKetuk Tambah Bahan untuk membuat yang pertama.', icon: Ikon.inventory_2_outlined)
                : ListView.builder(
                    padding: EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, paddingBawahAman(context)),
                    itemCount: widget.ingredients.length,
                    itemBuilder: (_, i) {
                      final ing = widget.ingredients[i];
                      return AppCard(
                        margin: const EdgeInsets.only(bottom: AppSpacing.md),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(ing.name, style: AppText.body.copyWith(fontWeight: FontWeight.w600)),
                                  Text(
                                    'Sisa ${stockText(ing.stock)} ${ing.unit} · Batas kritis ${stockText(ing.minStock)} ${ing.unit}',
                                    style: AppText.small.copyWith(color: AppColors.muted),
                                  ),
                                ],
                              ),
                            ),
                            StatusChip(
                              label: switch (ing.status) { StockStatus.aman => 'Aman', StockStatus.kritis => 'Kritis', StockStatus.habis => 'Habis' },
                              color: switch (ing.status) { StockStatus.aman => AppColors.accentDark, StockStatus.kritis => AppColors.warning, StockStatus.habis => AppColors.danger },
                            ),
                            IconButton(
                              icon: const Icon(Ikon.edit_outlined, size: 20),
                              color: AppColors.accentDark,
                              onPressed: () => _openEditor(ing),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: SizedBox(
                width: double.infinity,
                child: PrimaryButton(label: 'Tambah Bahan', icon: Ikon.add, onPressed: () => _openEditor(null)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openEditor(Ingredient? ing) async {
    await showIngredientEditor(
      context,
      initial: ing,
      onAdd: widget.onAdd,
      onChanged: widget.onChanged,
      onDelete: widget.onDelete,
      onSatuanResepBerubah: widget.onSatuanResepBerubah,
    );
    if (mounted) setState(() {});
  }
}

/// Formulir bahan bersama — dipakai Kelola Stok DAN layar Stok
/// Bahan langsung (CRUD di tempat, permintaan Adnan 2026-11-14).
/// Formulir dijaga GuardBack: tombol kembali saat ada perubahan
/// memunculkan peringatan dulu, dan sheet tidak tertutup dari
/// ketukan di luar.
Future<void> showIngredientEditor(
  BuildContext context, {
  Ingredient? initial,
  required ValueChanged<Ingredient> onAdd,
  required VoidCallback onChanged,
  required ValueChanged<Ingredient> onDelete,
  void Function(Ingredient bahan, String satuanLama)? onSatuanResepBerubah,
}) async {
  final ing = initial;
  final nameCtrl = TextEditingController(text: ing?.name ?? '');
  final stockCtrl = TextEditingController(text: ing == null ? '' : _qtyText(ing.stock));
  final unitCtrl = TextEditingController(text: ing?.unit ?? 'kg');
  final minCtrl = TextEditingController(text: ing == null ? '' : _qtyText(ing.minStock));
  final maxCtrl = TextEditingController(text: ing == null ? '' : _qtyText(ing.maxStock));
  final costCtrl = TextEditingController(text: ing == null || ing.costPerUnit == 0 ? '' : ThousandsFormatter.format(ing.costPerUnit));
  // Satuan penulisan resep (v0.29.0): bawaan mengikuti
  // satuan stok; untuk kg/liter bisa dipilih gram/ml.
  var satuanResepPilihan = ing?.satuanResep ?? '';
  // Cara isi harga (v0.62.0): per satuan / total harga
  // beli dibagi jumlah stok — sama seperti Barang Masuk.
  var hargaTotal = false;
  String? error;
  String snapshot() => [nameCtrl.text, stockCtrl.text, unitCtrl.text, minCtrl.text, maxCtrl.text, costCtrl.text, satuanResepPilihan, hargaTotal].join('|');
  final awal = snapshot();

  await showAppSheet<void>(
    context: context,
    isScrollControlled: true,
    isDismissible: false,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) {
        final pilihanResep = pilihanSatuanResep(unitCtrl.text.trim());
        // Bahan BARU bersatuan kg/liter: satuan resep
        // bawaannya gram/ml (v0.62.0) — takaran per porsi
        // memang ditulis kecil; bawaan kg membuat klien
        // menulis 5 (maksudnya gram) terbaca 5 kg/porsi.
        // Bahan lama mempertahankan pilihannya.
        final satuanResepEfektif = pilihanResep.contains(satuanResepPilihan)
            ? satuanResepPilihan
            : (pilihanResep.isEmpty ? unitCtrl.text.trim() : (ing == null ? pilihanResep.last : pilihanResep.first));
        return GuardBack(
          dirty: () => snapshot() != awal,
          child: FormSheet(
            title: ing == null ? 'Tambah Bahan' : 'Ubah Bahan',
            showClose: true,
            saveLabel: ing == null ? 'Simpan Bahan' : 'Simpan Perubahan',
            errorText: error,
            onDelete: ing == null
                ? null
                : () async {
                    final ok = await showConfirmDelete(
                      ctx,
                      title: 'Hapus Bahan',
                      message: 'Bahan "${ing.name}" akan dihapus dari daftar stok.',
                    );
                    if (ok) {
                      onDelete(ing);
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    }
                  },
            onSave: () async {
              final name = nameCtrl.text.trim();
              final unit = unitCtrl.text.trim();
              final stock = _parseQty(stockCtrl.text);
              final min = _parseQty(minCtrl.text);
              final max = _parseQty(maxCtrl.text);
              if (name.isEmpty) {
                setSheet(() => error = 'Nama bahan belum diisi.');
                return;
              }
              if (unit.isEmpty) {
                setSheet(() => error = 'Satuan belum diisi (contoh: kg, liter, pcs).');
                return;
              }
              if (stock == null || stock < 0 || min == null || min < 0 || max == null || max <= 0) {
                setSheet(() => error = 'Jumlah, batas kritis, dan stok maksimal harus angka yang benar.');
                return;
              }
              final isianHarga = int.tryParse(costCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
              final cost = hargaTotal ? hargaPerSatuanDariTotal(isianHarga, stock) : isianHarga;
              if (hargaTotal && isianHarga > 0 && cost <= 0) {
                setSheet(() => error = 'Total harga beli perlu jumlah stok lebih dari 0 supaya bisa dibagi per satuan.');
                return;
              }
              if (hargaSatuanJanggal(baru: cost, lama: ing?.costPerUnit ?? 0, unit: unit)) {
                final tetap = await showDialog<bool>(
                  context: ctx,
                  builder: (dctx) => AlertDialog(
                    title: const Text('Harga Kelihatan Janggal'),
                    content: Text(
                      'Harga $name jadi ${rupiah(cost)} per $unit'
                      '${(ing?.costPerUnit ?? 0) > 0 ? ' (sebelumnya ${rupiah(ing!.costPerUnit)} per $unit)' : ''}.\n\n'
                      'Kalau angka yang diisi adalah harga satu pak, pakai pilihan "Total Harga Beli" supaya dibagi jumlah stoknya.',
                    ),
                    actions: [
                      TextButton(onPressed: () => Navigator.of(dctx).pop(false), child: const Text('Periksa Lagi')),
                      FilledButton(onPressed: () => Navigator.of(dctx).pop(true), child: const Text('Tetap Simpan')),
                    ],
                  ),
                );
                if (tetap != true || !ctx.mounted) return;
              }
              if (ing == null) {
                onAdd(Ingredient(name: name, stock: stock, unit: unit, minStock: min, maxStock: max, costPerUnit: cost, satuanResep: satuanResepEfektif));
              } else {
                final satuanLama = ing.satuanResep;
                ing.name = name;
                ing.stock = stock;
                ing.unit = unit;
                ing.minStock = min;
                ing.maxStock = max;
                ing.costPerUnit = cost;
                ing.satuanResep = satuanResepEfektif;
                onChanged();
                if (satuanLama != satuanResepEfektif) onSatuanResepBerubah?.call(ing, satuanLama);
              }
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            children: [
              const FormLabel('Nama Bahan'),
              TextField(controller: nameCtrl, decoration: const InputDecoration(hintText: 'Contoh: Biji Kopi Arabika')),
              const SizedBox(height: AppSpacing.lg),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const FormLabel('Jumlah Stok'),
                        TextField(
                          controller: stockCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                          decoration: const InputDecoration(hintText: '0'),
                          onChanged: (_) => setSheet(() {}),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const FormLabel('Satuan'),
                        TextField(controller: unitCtrl, onChanged: (_) => setSheet(() {}), decoration: const InputDecoration(hintText: 'kg / liter / pcs')),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const FormLabel('Batas Kritis'),
                        TextField(
                          controller: minCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                          decoration: const InputDecoration(hintText: '0'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const FormLabel('Stok Maksimal'),
                        TextField(
                          controller: maxCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                          decoration: const InputDecoration(hintText: '0'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Batas kritis = angka peringatan "stok mau habis". Stok maksimal = patokan bar penuh di layar Stok.',
                style: AppText.caption.copyWith(color: AppColors.muted),
              ),
              if (pilihanResep.length > 1) ...[
                const SizedBox(height: AppSpacing.lg),
                const FormLabel('Satuan Resep — takaran per porsi'),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    for (final p in pilihanResep)
                      AppChip(label: p, selected: satuanResepEfektif == p, onSelected: (_) => setSheet(() => satuanResepPilihan = p)),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Takaran resep per porsi ditulis dalam satuan ini — kopi lebih gampang ditulis 15 gram daripada 0,015 kg. Stok tetap tercatat dalam satuan stok dan dikonversi otomatis. Mengganti pilihan ini menyesuaikan takaran resep yang sudah ada.',
                  style: AppText.caption.copyWith(color: AppColors.muted),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              const FormLabel('Harga Beli'),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  AppChip(label: 'Per Satuan', selected: !hargaTotal, onSelected: (_) => setSheet(() => hargaTotal = false)),
                  AppChip(label: 'Total Harga Beli', selected: hargaTotal, onSelected: (_) => setSheet(() => hargaTotal = true)),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: costCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, const ThousandsFormatter()],
                decoration: InputDecoration(
                  prefixText: 'Rp ',
                  hintText: '0',
                  labelText: hargaTotal ? 'Total harga beli semua stok di atas' : 'Harga beli per ${unitCtrl.text.trim().isEmpty ? 'satuan' : unitCtrl.text.trim()}',
                ),
                onChanged: (_) => setSheet(() {}),
              ),
              const SizedBox(height: AppSpacing.sm),
              Builder(builder: (_) {
                final stok = _parseQty(stockCtrl.text) ?? 0;
                final isian = int.tryParse(costCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
                final perSatuan = hargaTotal ? hargaPerSatuanDariTotal(isian, stok) : isian;
                final satuan = unitCtrl.text.trim().isEmpty ? 'satuan' : unitCtrl.text.trim();
                return Text(
                  hargaTotal
                      ? (perSatuan > 0
                          ? 'Terhitung ${rupiah(perSatuan)} per $satuan — angka ini yang jadi dasar HPP.'
                          : 'Isi total harga satu pak/nota, nanti dibagi jumlah stok jadi harga per $satuan.')
                      : 'Harga beli terakhir bahan ini per $satuan — dasar hitung HPP (modal) menu dari resep. Boleh kosong. Beli satu pak? Pakai "Total Harga Beli".',
                  style: AppText.caption.copyWith(color: AppColors.muted),
                );
              }),
            ],
          ),
        );
      },
    ),
  );
  disposeControllersLater([nameCtrl, stockCtrl, unitCtrl, minCtrl, maxCtrl, costCtrl]);
}
