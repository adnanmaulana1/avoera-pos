import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data.dart';
import '../export.dart';
import '../ikon.dart';
import '../theme.dart';
import '../widgets.dart';
import 'kelola_widgets.dart';
import 'laba_rugi_screen.dart' show showPengeluaranSheet;
import 'laporan_bersama.dart';

/// Halaman Pemasukan & Pengeluaran (v0.27.0, diminta Adnan):
/// uang masuk dan uang keluar satu periode, dengan
/// pengeluaran TERBAGI DUA — bahan baku (ikut HPP) dan
/// operasional. Pemasukan = penjualan kasir (otomatis dari
/// transaksi lunas) + pemasukan lain yang dicatat manual.
/// Pengeluaran bahan = pembelian lewat Barang Masuk
/// (terbaca dari gudang) + pengeluaran manual kelompok
/// bahan. Catatan manual bisa ditambah/diubah/dihapus dari
/// halaman ini juga.
class KasScreen extends StatefulWidget {
  const KasScreen({
    super.key,
    required this.transactions,
    required this.expenses,
    required this.pemasukan,
    required this.mutasi,
    required this.ingredients,
    required this.branchId,
    required this.branchName,
    required this.onAddExpense,
    required this.onEditExpense,
    required this.onDeleteExpense,
    required this.onAddPemasukan,
    required this.onEditPemasukan,
    required this.onDeletePemasukan,
  });

  final List<TxRecord> transactions;
  final List<Pengeluaran> expenses;
  final List<Pemasukan> pemasukan;
  final List<MutasiStok> mutasi;
  final List<Ingredient> ingredients;
  final String branchId;
  final String branchName;
  final void Function(Pengeluaran) onAddExpense;
  final void Function(Pengeluaran) onEditExpense;
  final void Function(Pengeluaran) onDeleteExpense;
  final void Function(Pemasukan) onAddPemasukan;
  final void Function(Pemasukan) onEditPemasukan;
  final void Function(Pemasukan) onDeletePemasukan;

  @override
  State<KasScreen> createState() => _KasScreenState();
}

class _KasScreenState extends State<KasScreen> {
  RentangPeriode _rentang = rentangBulanIni();

  bool _diCabang(String b) => b.isEmpty || b == widget.branchId;
  bool _diRentang(DateTime t) {
    final awal = DateTime(_rentang.dari.year, _rentang.dari.month, _rentang.dari.day);
    final akhir = DateTime(_rentang.sampai.year, _rentang.sampai.month, _rentang.sampai.day).add(const Duration(days: 1));
    return !t.isBefore(awal) && t.isBefore(akhir);
  }

  @override
  Widget build(BuildContext context) {
    final penjualan = widget.transactions.where((t) => t.status == 'Lunas' && _diCabang(t.branchId) && _diRentang(t.at)).fold<int>(0, (a, t) => a + t.total);
    final masukLainList = widget.pemasukan.where((p) => _diCabang(p.branchId) && _diRentang(p.tanggal)).toList()..sort((a, b) => b.tanggal.compareTo(a.tanggal));
    final masukLain = masukLainList.fold<int>(0, (a, p) => a + p.jumlah);
    final totalMasuk = penjualan + masukLain;

    final hargaPokok = petaHargaEfektif(widget.ingredients, widget.mutasi);
    final hargaPerNama = <String, int>{for (final i in widget.ingredients) i.name: hargaPokok[i.id] ?? i.costPerUnit};
    var beliBahan = 0;
    for (final m in widget.mutasi) {
      if (m.jenis != 'masuk' || !_diRentang(m.waktu)) continue;
      // Harga kloter tercatat menang (v0.62.1) — sama
      // dengan Laporan Pembelian & Arus Stok.
      beliBahan += hargaKloterTotal(m) ?? (m.jumlah * (hargaPokok[m.ingredientId] ?? hargaPerNama[m.namaBahan] ?? 0)).round();
    }
    final keluarBahanList = widget.expenses.where((e) => e.kelompok == 'bahan' && _diCabang(e.branchId) && _diRentang(e.tanggal)).toList()..sort((a, b) => b.tanggal.compareTo(a.tanggal));
    final keluarOpsList = widget.expenses.where((e) => e.kelompok != 'bahan' && _diCabang(e.branchId) && _diRentang(e.tanggal)).toList()..sort((a, b) => b.tanggal.compareTo(a.tanggal));
    final keluarBahan = keluarBahanList.fold<int>(0, (a, e) => a + e.jumlah);
    final keluarOps = keluarOpsList.fold<int>(0, (a, e) => a + e.jumlah);
    final totalKeluar = beliBahan + keluarBahan + keluarOps;
    final selisih = totalMasuk - totalKeluar;

    Future<void> ekspor() {
      final r = StringBuffer()
        ..writeln('Pemasukan & Pengeluaran — ${widget.branchName}')
        ..writeln('Periode: ${_rentang.label}')
        ..writeln('Pemasukan: ${rupiah(totalMasuk)} (penjualan ${rupiah(penjualan)} + lain-lain ${rupiah(masukLain)})')
        ..writeln('Pengeluaran Bahan Baku: ${rupiah(beliBahan + keluarBahan)} (beli bahan ${rupiah(beliBahan)} + manual ${rupiah(keluarBahan)})')
        ..writeln('Pengeluaran Operasional: ${rupiah(keluarOps)}')
        ..writeln('Selisih: ${rupiah(selisih)}');
      return bukaPratinjauLaporan(
        context,
        judul: 'Pemasukan & Pengeluaran',
        ringkasan: r.toString().trim(),
        kepala: const ['Komponen', 'Jumlah'],
        baris: [
          ['Penjualan dari kasir', rupiah(penjualan)],
          ['Pemasukan lain', rupiah(masukLain)],
          ['Pembelian bahan (Barang Masuk)', rupiah(beliBahan)],
          ['Pengeluaran bahan manual', rupiah(keluarBahan)],
          ['Pengeluaran operasional', rupiah(keluarOps)],
          ['Selisih', rupiah(selisih)],
        ],
        catatan: 'Pembelian bahan dihitung dari Barang Masuk gudang dengan harga beli bahan saat ini. Pengeluaran bahan manual hanya mencatat uang keluar, tidak mengubah stok.',
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pemasukan & Pengeluaran'),
        actions: [TombolEkspor(onPressed: ekspor)],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, paddingBawahAman(context)),
        children: [
          PemilihPeriode(onChanged: (r) => setState(() => _rentang = r)),
          const SizedBox(height: AppSpacing.lg),
          KartuHero(
            label: 'Selisih periode ini — ${widget.branchName}',
            nilai: rupiah(selisih),
            keterangan: 'Masuk ${rupiah(totalMasuk)} · Keluar ${rupiah(totalKeluar)}',
          ),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            child: Row(
              children: [
                Expanded(child: _kolomStat('Pemasukan', rupiah(totalMasuk))),
                _pemisahStat(),
                Expanded(child: _kolomStat('Bahan Baku', rupiah(beliBahan + keluarBahan))),
                _pemisahStat(),
                Expanded(child: _kolomStat('Operasional', rupiah(keluarOps))),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          const JudulSeksi(ikon: Ikon.arrow_downward_outlined, teks: 'Pemasukan'),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
            child: Column(
              children: [
                BarisNilai(label: 'Penjualan dari kasir', catatan: 'Otomatis dari transaksi lunas', nilai: rupiah(penjualan)),
                for (final p in masukLainList) ...[
                  const GarisTipis(),
                  InkWell(
                    onTap: () async {
                      await showPemasukanSheet(context, awal: p, branchId: widget.branchId, onSimpan: widget.onEditPemasukan, onHapus: widget.onDeletePemasukan);
                      if (mounted) setState(() {});
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(p.keterangan.isEmpty ? 'Pemasukan lain' : p.keterangan, style: AppText.body.copyWith(fontWeight: FontWeight.w600, color: AppColors.ink)),
                                Text(labelTgl(p.tanggal), style: AppText.caption.copyWith(color: AppColors.muted)),
                              ],
                            ),
                          ),
                          Text(rupiah(p.jumlah), style: AppText.body.copyWith(fontWeight: FontWeight.w700, color: AppColors.accentDark)),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          PrimaryButton(
            label: 'Tambah Pemasukan',
            icon: Ikon.add,
            onPressed: () async {
              await showPemasukanSheet(context, branchId: widget.branchId, onSimpan: widget.onAddPemasukan);
              if (mounted) setState(() {});
            },
          ),
          const SizedBox(height: AppSpacing.xl),
          const JudulSeksi(ikon: Ikon.shopping_bag_outlined, teks: 'Pengeluaran Bahan Baku (HPP)'),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
            child: Column(
              children: [
                BarisNilai(label: 'Pembelian bahan (Barang Masuk)', catatan: 'Terbaca dari gudang · harga bahan saat ini · stok ikut naik', nilai: rupiah(beliBahan)),
                for (final e in keluarBahanList) ...[_barisPengeluaran(e)],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          PrimaryButton(
            label: 'Tambah Pengeluaran Bahan',
            icon: Ikon.add,
            onPressed: () async {
              await showPengeluaranSheet(context, branchId: widget.branchId, kelompokAwal: 'bahan', onSimpan: widget.onAddExpense);
              if (mounted) setState(() {});
            },
          ),
          const SizedBox(height: AppSpacing.xl),
          const JudulSeksi(ikon: Ikon.storefront_outlined, teks: 'Pengeluaran Operasional'),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
            child: Column(
              children: [
                if (keluarOpsList.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                    child: Text('Belum ada pengeluaran operasional pada periode ini.', style: AppText.body.copyWith(color: AppColors.muted)),
                  )
                else
                  for (var i = 0; i < keluarOpsList.length; i++) ...[
                    if (i > 0) const GarisTipis(),
                    _isiBarisPengeluaran(keluarOpsList[i]),
                  ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          PrimaryButton(
            label: 'Tambah Pengeluaran Operasional',
            icon: Ikon.add,
            onPressed: () async {
              await showPengeluaranSheet(context, branchId: widget.branchId, kelompokAwal: 'operasional', onSimpan: widget.onAddExpense);
              if (mounted) setState(() {});
            },
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Catatan: pembelian bahan lewat Barang Masuk menaikkan stok gudang. Pengeluaran bahan yang dicatat manual di sini hanya mencatat uang keluar — stok tidak berubah. Pembagian bahan vs operasional juga tampil di Laporan Laba Rugi.',
            style: AppText.caption.copyWith(color: AppColors.muted),
          ),
        ],
      ),
    );
  }

  Widget _barisPengeluaran(Pengeluaran e) {
    return Column(
      children: [
        const GarisTipis(),
        _isiBarisPengeluaran(e),
      ],
    );
  }

  Widget _isiBarisPengeluaran(Pengeluaran e) {
    return InkWell(
      onTap: () async {
        await showPengeluaranSheet(context, awal: e, branchId: widget.branchId, onSimpan: widget.onEditExpense, onHapus: widget.onDeleteExpense);
        if (mounted) setState(() {});
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(e.keterangan.isEmpty ? e.kategori : e.keterangan, style: AppText.body.copyWith(fontWeight: FontWeight.w600, color: AppColors.ink)),
                  Text(
                    [e.kategori, labelTgl(e.tanggal), if (e.dicatatOleh.isNotEmpty) 'dicatat ${e.dicatatOleh}'].join(' · '),
                    style: AppText.caption.copyWith(color: AppColors.muted),
                  ),
                ],
              ),
            ),
            Text(rupiah(e.jumlah), style: AppText.body.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink)),
            const SizedBox(width: AppSpacing.xs),
            Icon(Ikon.chevron_right, size: 18, color: AppColors.muted),
          ],
        ),
      ),
    );
  }

  Widget _kolomStat(String label, String nilai) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(nilai, style: AppText.subtitle.copyWith(fontWeight: FontWeight.w800, color: AppColors.ink), maxLines: 1, overflow: TextOverflow.ellipsis),
        const SizedBox(height: 2),
        Text(label, style: AppText.caption.copyWith(color: AppColors.muted)),
      ],
    );
  }

  Widget _pemisahStat() {
    return Container(width: 1, height: 40, color: AppColors.border, margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md));
  }
}


/// Halaman Pengeluaran (v0.57.0, permintaan Adnan): kasir
/// bisa mencatat pengeluaran sendiri (mis. beli bahan
/// mendadak pakai uang laci) tanpa membuka halaman Kas
/// penuh — pemasukan dan ekspor tetap khusus Owner di
/// Pemasukan & Pengeluaran. Daftar dibaca lewat [ambilExpenses]
/// supaya selalu yang terbaru sesudah tambah/edit/hapus.
class PengeluaranScreen extends StatefulWidget {
  const PengeluaranScreen({
    super.key,
    required this.ambilExpenses,
    required this.branchId,
    required this.branchName,
    required this.onAddExpense,
    required this.onEditExpense,
    required this.onDeleteExpense,
  });

  final List<Pengeluaran> Function() ambilExpenses;
  final String branchId;
  final String branchName;
  final void Function(Pengeluaran) onAddExpense;
  final void Function(Pengeluaran) onEditExpense;
  final void Function(Pengeluaran) onDeleteExpense;

  @override
  State<PengeluaranScreen> createState() => _PengeluaranScreenState();
}

class _PengeluaranScreenState extends State<PengeluaranScreen> {
  RentangPeriode _rentang = rentangBulanIni();

  bool _diCabang(String b) => b.isEmpty || b == widget.branchId;
  bool _diRentang(DateTime t) {
    final awal = DateTime(_rentang.dari.year, _rentang.dari.month, _rentang.dari.day);
    final akhir = DateTime(_rentang.sampai.year, _rentang.sampai.month, _rentang.sampai.day).add(const Duration(days: 1));
    return !t.isBefore(awal) && t.isBefore(akhir);
  }

  @override
  Widget build(BuildContext context) {
    final semua = widget.ambilExpenses().where((e) => _diCabang(e.branchId) && _diRentang(e.tanggal)).toList()
      ..sort((a, b) => b.tanggal.compareTo(a.tanggal));
    final bahan = semua.where((e) => e.kelompok == 'bahan').toList();
    final ops = semua.where((e) => e.kelompok != 'bahan').toList();
    final totalBahan = bahan.fold<int>(0, (a, e) => a + e.jumlah);
    final totalOps = ops.fold<int>(0, (a, e) => a + e.jumlah);

    return Scaffold(
      appBar: AppBar(title: const Text('Pengeluaran')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, paddingBawahAman(context)),
        children: [
          PemilihPeriode(onChanged: (r) => setState(() => _rentang = r)),
          const SizedBox(height: AppSpacing.lg),
          KartuHero(
            label: 'Pengeluaran periode ini — ${widget.branchName}',
            nilai: rupiah(totalBahan + totalOps),
            keterangan: 'Bahan baku ${rupiah(totalBahan)} · Operasional ${rupiah(totalOps)}',
          ),
          const SizedBox(height: AppSpacing.xl),
          const JudulSeksi(ikon: Ikon.shopping_bag_outlined, teks: 'Pengeluaran Bahan Baku (HPP)'),
          const SizedBox(height: AppSpacing.md),
          _daftar(bahan, 'Belum ada pengeluaran bahan baku pada periode ini.'),
          const SizedBox(height: AppSpacing.md),
          PrimaryButton(
            label: 'Tambah Pengeluaran Bahan',
            icon: Ikon.add,
            onPressed: () async {
              await showPengeluaranSheet(context, branchId: widget.branchId, kelompokAwal: 'bahan', onSimpan: widget.onAddExpense);
              if (mounted) setState(() {});
            },
          ),
          const SizedBox(height: AppSpacing.xl),
          const JudulSeksi(ikon: Ikon.storefront_outlined, teks: 'Pengeluaran Operasional'),
          const SizedBox(height: AppSpacing.md),
          _daftar(ops, 'Belum ada pengeluaran operasional pada periode ini.'),
          const SizedBox(height: AppSpacing.md),
          PrimaryButton(
            label: 'Tambah Pengeluaran Operasional',
            icon: Ikon.add,
            onPressed: () async {
              await showPengeluaranSheet(context, branchId: widget.branchId, kelompokAwal: 'operasional', onSimpan: widget.onAddExpense);
              if (mounted) setState(() {});
            },
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Catatan: pengeluaran yang dicatat di sini ikut mengurangi uang yang seharusnya di laci saat Tutup Kasir dan tampil di laporan Owner. Nama pencatatnya ikut tercatat.',
            style: AppText.caption.copyWith(color: AppColors.muted),
          ),
        ],
      ),
    );
  }

  Widget _daftar(List<Pengeluaran> list, String kosong) {
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
      child: Column(
        children: [
          if (list.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
              child: Text(kosong, style: AppText.body.copyWith(color: AppColors.muted)),
            )
          else
            for (var i = 0; i < list.length; i++) ...[
              if (i > 0) const GarisTipis(),
              _baris(list[i]),
            ],
        ],
      ),
    );
  }

  Widget _baris(Pengeluaran e) {
    return InkWell(
      onTap: () async {
        await showPengeluaranSheet(context, awal: e, branchId: widget.branchId, onSimpan: widget.onEditExpense, onHapus: widget.onDeleteExpense);
        if (mounted) setState(() {});
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(e.keterangan.isEmpty ? e.kategori : e.keterangan, style: AppText.body.copyWith(fontWeight: FontWeight.w600, color: AppColors.ink)),
                  Text(
                    [e.kategori, labelTgl(e.tanggal), if (e.dicatatOleh.isNotEmpty) 'dicatat ${e.dicatatOleh}'].join(' · '),
                    style: AppText.caption.copyWith(color: AppColors.muted),
                  ),
                ],
              ),
            ),
            Text(rupiah(e.jumlah), style: AppText.body.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink)),
            const SizedBox(width: AppSpacing.xs),
            Icon(Ikon.chevron_right, size: 18, color: AppColors.muted),
          ],
        ),
      ),
    );
  }
}

/// Lembar catat pemasukan selain penjualan: tanggal,
/// jumlah, keterangan. Simpan memanggil [onSimpan];
/// [onHapus] (bila ada) menawarkan hapus saat mengedit.
Future<void> showPemasukanSheet(
  BuildContext context, {
  Pemasukan? awal,
  required String branchId,
  required void Function(Pemasukan) onSimpan,
  void Function(Pemasukan)? onHapus,
}) async {
  final a = awal;
  var tanggal = a?.tanggal ?? DateTime.now();
  final ketCtrl = TextEditingController(text: a?.keterangan ?? '');
  final jumlahCtrl = TextEditingController(text: a == null ? '' : ThousandsFormatter.format(a.jumlah));
  String? error;
  await showAppSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) {
        return FormSheet(
          title: a == null ? 'Tambah Pemasukan' : 'Edit Pemasukan',
          showClose: true,
          saveLabel: a == null ? 'Simpan Pemasukan' : 'Simpan Perubahan',
          errorText: error,
          onDelete: a != null && onHapus != null
              ? () async {
                  final ok = await showConfirmDelete(
                    ctx,
                    title: 'Hapus Pemasukan',
                    message: 'Catatan pemasukan sebesar ${rupiah(a.jumlah)} akan dihapus.',
                  );
                  if (ok && ctx.mounted) {
                    onHapus(a);
                    Navigator.of(ctx).pop();
                  }
                }
              : null,
          onSave: () {
            final jumlah = int.tryParse(jumlahCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
            if (jumlah <= 0) return setSheet(() => error = 'Jumlah harus lebih dari 0.');
            onSimpan(Pemasukan(
              id: a?.id,
              tanggal: tanggal,
              keterangan: ketCtrl.text.trim(),
              jumlah: jumlah,
              branchId: a?.branchId ?? branchId,
            ));
            Navigator.of(ctx).pop();
          },
          children: [
            const FormLabel('Tanggal'),
            InkWell(
              borderRadius: BorderRadius.circular(AppRadius.md),
              onTap: () async {
                final pilih = await showDatePicker(
                  context: ctx,
                  initialDate: tanggal,
                  firstDate: DateTime(2023),
                  lastDate: DateTime.now().add(const Duration(days: 365)),
                );
                if (pilih != null) setSheet(() => tanggal = pilih);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
                decoration: BoxDecoration(color: AppColors.card, border: Border.all(color: AppColors.border), borderRadius: BorderRadius.circular(AppRadius.md)),
                child: Row(
                  children: [
                    Icon(Ikon.calendar_month_outlined, size: 18, color: AppColors.muted),
                    const SizedBox(width: AppSpacing.sm),
                    Text(labelTgl(tanggal), style: AppText.body.copyWith(color: AppColors.ink)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            const FormLabel('Jumlah (Rp)'),
            TextField(
              controller: jumlahCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, ThousandsFormatter()],
              decoration: const InputDecoration(prefixText: 'Rp ', hintText: '0'),
            ),
            const SizedBox(height: AppSpacing.md),
            const FormLabel('Keterangan (opsional)'),
            TextField(
              controller: ketCtrl,
              decoration: const InputDecoration(hintText: 'cth. Modal awal, pendapatan lain'),
            ),
          ],
        );
      },
    ),
  );
  disposeControllersLater([ketCtrl, jumlahCtrl]);
}
