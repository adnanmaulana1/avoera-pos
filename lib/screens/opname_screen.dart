import 'package:flutter/material.dart';

import '../data.dart';
import '../ikon.dart';
import '../theme.dart';
import '../widgets.dart';

/// Satu baris hasil opname sekaligus: bahan + hasil hitung
/// fisik yang diisi pengguna.
class IsiOpname {
  const IsiOpname(this.bahan, this.fisik);
  final Ingredient bahan;
  final double fisik;
}

/// Halaman Opname Sekaligus (v0.32.0, permintaan Adnan):
/// semua bahan tampil dalam satu daftar — isi hasil hitung
/// fisik tiap bahan, selisih (jumlah + rupiah) tampil
/// langsung, simpan sekali untuk semua. Baris yang kosong
/// tidak diubah; baris yang hasilnya sama dengan stok
/// sistem tidak dicatat sebagai mutasi.
class OpnameScreen extends StatefulWidget {
  const OpnameScreen({super.key, required this.ingredients, required this.onSimpan});

  final List<Ingredient> ingredients;

  /// Dipanggil sekali dengan baris yang BERUBAH saja +
  /// catatan bersama, sesudah pengguna mengetuk Simpan.
  final void Function(List<IsiOpname> isi, String catatan) onSimpan;

  @override
  State<OpnameScreen> createState() => _OpnameScreenState();
}

class _OpnameScreenState extends State<OpnameScreen> {
  final Map<String, TextEditingController> _ctrl = {};
  final _catatanCtrl = TextEditingController();
  final _cariCtrl = TextEditingController();
  String _query = '';
  String? _error;

  @override
  void initState() {
    super.initState();
    for (final b in widget.ingredients) {
      _ctrl[b.id] = TextEditingController();
    }
  }

  @override
  void dispose() {
    for (final c in _ctrl.values) {
      c.dispose();
    }
    _catatanCtrl.dispose();
    _cariCtrl.dispose();
    super.dispose();
  }

  double? _parse(String raw) {
    final t = raw.trim();
    if (t.isEmpty) return null;
    return double.tryParse(t.replaceAll(',', '.'));
  }

  bool _tidakValid(Ingredient b) {
    final t = _ctrl[b.id]!.text.trim();
    return t.isNotEmpty && _parse(t) == null;
  }

  double? _selisih(Ingredient b) {
    final f = _parse(_ctrl[b.id]!.text);
    if (f == null) return null;
    return f - b.stock;
  }

  List<IsiOpname> get _berubah => [
        for (final b in widget.ingredients)
          if (_parse(_ctrl[b.id]!.text) != null && (_selisih(b) ?? 0).abs() > 0.0001) IsiOpname(b, _parse(_ctrl[b.id]!.text)!),
      ];

  int get _totalNilai {
    var total = 0.0;
    for (final i in _berubah) {
      total += (i.fisik - i.bahan.stock) * i.bahan.costPerUnit;
    }
    return total.round();
  }

  bool get _adaBerubahTanpaHarga => _berubah.any((i) => i.bahan.costPerUnit <= 0);

  void _simpan() {
    if (widget.ingredients.any(_tidakValid)) {
      setState(() => _error = 'Ada isian yang bukan angka — periksa lagi.');
      return;
    }
    final isi = _berubah;
    if (isi.isEmpty) return;
    widget.onSimpan(isi, _catatanCtrl.text.trim());
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final tampil = [for (final b in widget.ingredients) if (q.isEmpty || b.name.toLowerCase().contains(q)) b];
    final berubah = _berubah;
    final total = _totalNilai;
    return Scaffold(
      appBar: AppBar(title: const Text('Opname Stok')),
      body: widget.ingredients.isEmpty
          ? EmptyState(message: 'Belum ada bahan.\nTambah bahan dulu di Stok Bahan.', icon: Ikon.inventory_2_outlined)
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, AppSpacing.sm),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Isi hasil hitung fisik tiap bahan. Kolom yang dikosongkan tidak diubah.',
                        style: AppText.small.copyWith(color: AppColors.muted),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      TextField(
                        controller: _cariCtrl,
                        decoration: const InputDecoration(prefixIcon: Icon(Ikon.search), hintText: 'Cari bahan…'),
                        onChanged: (v) => setState(() => _query = v),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                    itemCount: tampil.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (ctx, i) => _baris(tampil[i]),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.card,
                    border: Border(top: BorderSide(color: AppColors.border)),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                berubah.isEmpty ? 'Belum ada bahan yang berubah' : '${berubah.length} bahan berubah',
                                style: AppText.body.copyWith(fontWeight: FontWeight.w700),
                              ),
                            ),
                            if (berubah.isNotEmpty)
                              Text(
                                'Total selisih ${total < 0 ? '−' : (total > 0 ? '+' : '')}${rupiah(total.abs())}',
                                style: AppText.body.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: total < 0 ? AppColors.danger : AppColors.accentDark,
                                ),
                              ),
                          ],
                        ),
                        if (_adaBerubahTanpaHarga) ...[
                          const SizedBox(height: 2),
                          Text(
                            'Sebagian bahan berubah belum punya harga — nilai rupiahnya belum ikut terhitung.',
                            style: AppText.caption.copyWith(color: AppColors.muted),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.sm),
                        TextField(
                          controller: _catatanCtrl,
                          decoration: const InputDecoration(hintText: 'Catatan (opsional) — cth. Opname akhir bulan'),
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: AppSpacing.sm),
                          Text(_error!, style: AppText.small.copyWith(color: AppColors.danger)),
                        ],
                        const SizedBox(height: AppSpacing.sm),
                        PrimaryButton(
                          label: 'Simpan Opname',
                          icon: Ikon.fact_check_outlined,
                          onPressed: berubah.isEmpty ? null : _simpan,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _baris(Ingredient b) {
    final selisih = _selisih(b);
    final valid = !_tidakValid(b);
    final nilai = (selisih != null && b.costPerUnit > 0) ? (selisih * b.costPerUnit).round() : null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(b.name, style: AppText.body.copyWith(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(
                      'Sistem: ${stockText(b.stock)} ${b.unit}${b.costPerUnit > 0 ? ' · ${rupiah(b.costPerUnit)}/${b.unit}' : ''}',
                      style: AppText.caption.copyWith(color: AppColors.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              SizedBox(
                width: 118,
                child: TextField(
                  key: ValueKey('fisik-${b.id}'),
                  controller: _ctrl[b.id],
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  textAlign: TextAlign.right,
                  decoration: InputDecoration(hintText: stockText(b.stock), suffixText: b.unit),
                  onChanged: (_) => setState(() => _error = null),
                ),
              ),
            ],
          ),
          if (!valid)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('Bukan angka yang benar.', style: AppText.caption.copyWith(color: AppColors.danger), textAlign: TextAlign.right),
            )
          else if (selisih != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                selisih.abs() <= 0.0001
                    ? 'Pas, tidak ada selisih'
                    : 'Selisih ${selisih > 0 ? '+' : '−'}${stockText(selisih.abs())} ${b.unit}${nilai != null ? ' · ${nilai < 0 ? '−' : '+'}${rupiah(nilai.abs())}' : ''}',
                style: AppText.caption.copyWith(
                  fontWeight: FontWeight.w700,
                  color: selisih.abs() <= 0.0001 ? AppColors.muted : (selisih < 0 ? AppColors.danger : AppColors.accentDark),
                ),
                textAlign: TextAlign.right,
              ),
            ),
        ],
      ),
    );
  }
}
