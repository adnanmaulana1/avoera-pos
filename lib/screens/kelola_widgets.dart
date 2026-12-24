import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data.dart';
import '../theme.dart';
import '../widgets.dart';
import '../ikon.dart';

/// Label kecil tebal di atas kolom isian formulir kelola.
class FormLabel extends StatelessWidget {
  const FormLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Text(text, style: AppText.small.copyWith(fontWeight: FontWeight.w700)),
    );
  }
}

/// Kerangka isi sheet formulir kelola: gagang, judul, isi, tombol simpan,
/// dan (bila mengubah data lama) tombol hapus di bawahnya.
class FormSheet extends StatelessWidget {
  const FormSheet({
    super.key,
    required this.title,
    required this.children,
    required this.onSave,
    this.saveLabel = 'Simpan',
    this.onDelete,
    this.errorText,
    this.showClose = false,
  });

  final String title;
  final List<Widget> children;
  final VoidCallback onSave;
  final String saveLabel;
  final VoidCallback? onDelete;
  final String? errorText;

  /// Tombol X di kanan judul (permintaan Adnan 2026-11-15 untuk
  /// sheet Gudang). Sheet editor panjang TIDAK mengaktifkannya:
  /// sheet itu dijaga GuardBack supaya isian tidak hilang senyap.
  final bool showClose;

  @override
  Widget build(BuildContext context) {
    // WAJIB dibatasi tingginya: tanpa ini, formulir yang lebih
    // tinggi dari layar (mis. editor menu + foto) membuat tombol
    // bawah jatuh DI LUAR layar dan tidak bisa diketuk — isi harus
    // bergulir di dalam sheet.
    //
    // Tombol Simpan/Hapus DIPASANG TETAP di luar area gulir
    // (perbaikan 2026-11-15): formulir menu kini panjang (resep +
    // bundle) dan tombol yang ikut bergulir bisa berhenti beberapa
    // piksel di luar tepi bawah layar — tidak terjangkau ketukan.
    // Judul + isi bergulir di atas, tombol selalu terlihat.
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.xl,
          AppSpacing.md,
          AppSpacing.xl,
          AppSpacing.lg + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SheetHandle(),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(child: Text(title, style: AppText.title.copyWith(fontWeight: FontWeight.w800))),
                if (showClose)
                  IconButton(
                    // maybePop, BUKAN pop: pop() paksa menembus
                    // PopScope GuardBack (dialog buang perubahan
                    // tidak muncul); maybePop menanyakannya dulu.
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Ikon.close),
                    tooltip: 'Tutup',
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: children,
                ),
              ),
            ),
            if (errorText != null) ...[
              const SizedBox(height: AppSpacing.md),
              Text(errorText!, style: AppText.small.copyWith(color: AppColors.danger, fontWeight: FontWeight.w600)),
            ],
            const SizedBox(height: AppSpacing.xl),
            SizedBox(
              width: double.infinity,
              child: PrimaryButton(label: saveLabel, onPressed: onSave),
            ),
            if (onDelete != null)
              Center(
                child: TextButton(
                  onPressed: onDelete,
                  style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                  child: const Text('Hapus'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

String _teksTakaran(double v) => stockText(v);

/// Dialog minta takaran bahan (dipakai editor resep menu &
/// varian): angka desimal koma diterima, null = batal.
/// Bila [bahan] diberikan, dialog menunjukkan konversi ke
/// satuan stok + biaya per porsi secara langsung dan
/// memperingatkan takaran besar dalam kg/liter (v0.62.0:
/// klien menulis 5 maksudnya gram, terbaca 5 kg/porsi
/// karena satuan resep bahannya kg).
Future<double?> tanyaTakaranResep(BuildContext context, String judul, double awalQty, {Ingredient? bahan}) async {
  final ctrl = TextEditingController(text: awalQty == 0 ? '' : _teksTakaran(awalQty));
  final hasil = await showDialog<double>(
    context: context,
    builder: (dctx) => StatefulBuilder(
      builder: (dctx, setDialog) {
        final qty = double.tryParse(ctrl.text.replaceAll(',', '.')) ?? 0;
        final b = bahan;
        final keStok = b == null ? qty : qty * faktorResepKeStok(b);
        final biaya = b == null ? 0 : (keStok * b.costPerUnit).round();
        final janggal = b != null && takaranResepJanggal(b, qty);
        return AlertDialog(
          title: Text(judul),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: ctrl,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                decoration: InputDecoration(hintText: '0', suffixText: b?.satuanResep),
                onChanged: (_) => setDialog(() {}),
                onSubmitted: (v) => Navigator.of(dctx).pop(double.tryParse(v.replaceAll(',', '.'))),
              ),
              if (b != null && qty > 0) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  '${_teksTakaran(qty)} ${b.satuanResep} per porsi'
                  '${b.satuanResep != b.unit ? ' = ${_teksTakaran(keStok)} ${b.unit} stok' : ''}'
                  '${b.costPerUnit > 0 ? ' · biaya ${rupiah(biaya)}/porsi' : ' · harga beli bahan belum diisi'}',
                  style: AppText.small.copyWith(color: AppColors.muted),
                ),
                if (janggal) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Takaran ini besar untuk satu porsi (${_teksTakaran(qty)} ${b.satuanResep}). Kalau maksudnya gram/ml, ubah satuan resep bahan ini di Stok Bahan jadi ${b.satuanResep == 'kg' ? 'gram' : 'ml'} dulu.',
                    style: AppText.small.copyWith(color: AppColors.danger, fontWeight: FontWeight.w600),
                  ),
                ],
              ],
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(dctx).pop(), child: const Text('Batal')),
            PrimaryButton(label: 'Pakai', onPressed: () => Navigator.of(dctx).pop(double.tryParse(ctrl.text.replaceAll(',', '.')))),
          ],
        );
      },
    ),
  );
  disposeControllersLater([ctrl]);
  return hasil;
}

/// Editor daftar resep BERSAMA (v0.40.0): dipakai editor
/// menu (resep tingkat menu) dan editor varian (resep
/// varian) — satu logika, dua pemakai. Daftar [resep]
/// diubah di tempat; [onBerubah] dipanggil sesudah tiap
/// perubahan supaya sheet induk menggambar ulang.
class EditorResepBahan extends StatelessWidget {
  const EditorResepBahan({super.key, required this.resep, required this.ingredients, required this.onBerubah});

  final List<RecipeLine> resep;
  final List<Ingredient> ingredients;
  final VoidCallback onBerubah;

  String _namaBahan(String id) => ingredients.where((i) => i.id == id).map((i) => i.name).firstOrNull ?? '(bahan terhapus)';
  String _satuanBahan(String id) => ingredients.where((i) => i.id == id).map((i) => i.satuanResep).firstOrNull ?? '';

  Future<void> _tambah(BuildContext context) async {
    final belum = ingredients.where((i) => !resep.any((r) => r.ingredientId == i.id)).toList();
    if (belum.isEmpty) return;
    final dipilih = await showDialog<Ingredient>(
      context: context,
      builder: (dctx) => AlertDialog(
        title: const Text('Pilih Bahan'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final ing in belum)
                ListTile(
                  title: Text(ing.name),
                  subtitle: Text('per ${ing.unit}'),
                  onTap: () => Navigator.of(dctx).pop(ing),
                ),
            ],
          ),
        ),
      ),
    );
    if (dipilih == null || !context.mounted) return;
    final qty = await tanyaTakaranResep(context, 'Takaran ${dipilih.name} per porsi (${dipilih.satuanResep})', 0, bahan: dipilih);
    if (qty == null || qty <= 0) return;
    resep.add(RecipeLine(ingredientId: dipilih.id, qty: qty));
    onBerubah();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final r in resep)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_namaBahan(r.ingredientId), style: AppText.body.copyWith(fontWeight: FontWeight.w600)),
                      Builder(builder: (_) {
                        final b = ingredients.where((i) => i.id == r.ingredientId).firstOrNull;
                        if (b == null) {
                          return Text(
                            'Bahan ini sudah terhapus — modalnya tidak terhitung di HPP. Hapus baris ini atau ganti bahannya.',
                            style: AppText.caption.copyWith(color: AppColors.danger, fontWeight: FontWeight.w600),
                          );
                        }
                        final keStok = r.qty * faktorResepKeStok(b);
                        final biaya = (keStok * b.costPerUnit).round();
                        final janggal = takaranResepJanggal(b, r.qty);
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${_teksTakaran(r.qty)} ${b.satuanResep}/porsi'
                              '${b.satuanResep != b.unit ? ' = ${_teksTakaran(keStok)} ${b.unit}' : ''}'
                              '${b.costPerUnit > 0 ? ' · ${rupiah(biaya)}/porsi' : ' · harga belum diisi'}',
                              style: AppText.caption.copyWith(color: AppColors.muted),
                            ),
                            if (janggal)
                              Text(
                                'Takaran janggal untuk satu porsi — tidak ikut dihitung HPP. Kalau maksudnya gram/ml, ubah satuan resep bahan ini di Stok Bahan.',
                                style: AppText.caption.copyWith(color: AppColors.danger, fontWeight: FontWeight.w600),
                              ),
                          ],
                        );
                      }),
                    ],
                  ),
                ),
                InkWell(
                  onTap: () async {
                    final bahanBaris = ingredients.where((i) => i.id == r.ingredientId).firstOrNull;
                    final q = await tanyaTakaranResep(context, 'Takaran ${_namaBahan(r.ingredientId)} per porsi (${_satuanBahan(r.ingredientId)})', r.qty, bahan: bahanBaris);
                    if (q != null && q > 0) {
                      r.qty = q;
                      onBerubah();
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
                    decoration: BoxDecoration(color: AppColors.track, borderRadius: BorderRadius.circular(AppRadius.sm)),
                    child: Text('${_teksTakaran(r.qty)} ${_satuanBahan(r.ingredientId)}', style: AppText.small.copyWith(fontWeight: FontWeight.w700)),
                  ),
                ),
                IconButton(
                  icon: const Icon(Ikon.close, size: 18),
                  color: AppColors.danger,
                  tooltip: 'Hapus dari resep',
                  onPressed: () {
                    resep.remove(r);
                    onBerubah();
                  },
                ),
              ],
            ),
          ),
        if (resep.length < ingredients.length)
          OutlinedButton.icon(
            onPressed: () => _tambah(context),
            icon: const Icon(Ikon.add, size: 18),
            label: const Text('Tambah Bahan'),
          ),
      ],
    );
  }
}

/// Konfirmasi hapus yang sama di semua layar kelola.
/// Mengembalikan true bila pengguna benar-benar memilih Hapus.
Future<bool> showConfirmDelete(BuildContext context, {required String title, required String message}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
        PrimaryButton(
          label: 'Hapus',
          backgroundColor: AppColors.danger,
          onPressed: () => Navigator.of(ctx).pop(true),
        ),
      ],
    ),
  );
  return ok ?? false;
}
