import 'package:flutter/material.dart';

import '../data.dart';
import '../export.dart';
import '../theme.dart';
import '../widgets.dart';
import 'laporan_bersama.dart';

/// Laporan Arus Stok (update besar v0.11.0): rekap pergerakan
/// bahan per periode dari riwayat mutasi gudang — masuk,
/// terpakai penjualan, penyesuaian opname & edit manual.
/// Riwayat mutasi tersimpan lokal (maks 800 peristiwa
/// terakhir) dan tidak terbagi per cabang.
///
/// v0.62.1 (permintaan klien 23 Des): ketuk bahan membuka
/// rincian peristiwanya (kapan + berapa), dan di samping
/// Bersih ada total rupiah bahan masuk + harga rata-rata
/// tertimbang per satuan dari kloter yang harganya
/// tercatat — harga yang sama dipakai HPP, Persediaan,
/// dan Pembelian.
class ArusStokScreen extends StatefulWidget {
  const ArusStokScreen({super.key, required this.mutasi});
  final List<MutasiStok> mutasi;

  @override
  State<ArusStokScreen> createState() => _ArusStokScreenState();
}

class _ArusStokScreenState extends State<ArusStokScreen> {
  RentangPeriode _rentang = rentangBulanIni();

  @override
  Widget build(BuildContext context) {
    final rekap = ringkasArusStok(widget.mutasi, dari: _rentang.dari, sampai: _rentang.sampai);
    final totalMasuk = rekap.fold(0.0, (a, r) => a + r.masuk);
    final totalPakai = rekap.fold(0.0, (a, r) => a + r.terpakai);
    final totalPeristiwa = rekap.fold(0, (a, r) => a + r.peristiwa);

    Future<void> ekspor() {
      final r = StringBuffer()
        ..writeln('Laporan Arus Stok')
        ..writeln('Periode: ${_rentang.label}')
        ..writeln('${rekap.length} bahan bergerak · $totalPeristiwa peristiwa');
      return bukaPratinjauLaporan(
        context,
        judul: 'Laporan Arus Stok',
        ringkasan: r.toString().trim(),
        kepala: const ['Bahan', 'Masuk', 'Terpakai', 'Opname', 'Edit', 'Bersih', 'Total Masuk', 'Rata-rata'],
        baris: [
          for (final b in rekap)
            [
              b.nama,
              teksStok(b.masuk),
              teksStok(b.terpakai),
              teksStokBertanda(b.opname),
              teksStokBertanda(b.edit),
              teksStokBertanda(b.perubahanBersih),
              b.kloterBerharga > 0 ? rupiah(b.totalRupiahMasuk) : 'harga tidak tercatat',
              b.rataRataHarga > 0 ? '${rupiah(b.rataRataHarga)}/${b.satuan}' : '-',
            ],
        ],
        catatan: 'Dari riwayat mutasi gudang di perangkat ini (maks 800 peristiwa terakhir). Satuan mengikuti satuan masing-masing bahan. Total Masuk & Rata-rata dari kloter barang masuk yang harganya tercatat.',
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Laporan Arus Stok'),
        actions: [TombolEkspor(onPressed: ekspor)],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, paddingBawahAman(context)),
        children: [
          PemilihPeriode(onChanged: (r) => setState(() => _rentang = r)),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              Expanded(child: _KartuRingkasan(label: 'Jenis Bahan Bergerak', nilai: '${rekap.length}')),
              const SizedBox(width: AppSpacing.md),
              Expanded(child: _KartuRingkasan(label: 'Peristiwa Tercatat', nilai: '$totalPeristiwa')),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(child: _KartuRingkasan(label: 'Total Masuk (semua satuan)', nilai: teksStok(totalMasuk))),
              const SizedBox(width: AppSpacing.md),
              Expanded(child: _KartuRingkasan(label: 'Total Terpakai Jualan', nilai: teksStok(totalPakai))),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          if (rekap.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
              child: Text('Tidak ada pergerakan stok pada periode ini.', textAlign: TextAlign.center, style: AppText.body.copyWith(color: AppColors.muted)),
            ),
          for (final b in rekap) ...[
            AppCard(
              margin: const EdgeInsets.only(bottom: AppSpacing.md),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => _RincianPeristiwaBahanScreen(
                    rekap: b,
                    peristiwa: rincianPeristiwaBahan(widget.mutasi, b.ingredientId, dari: _rentang.dari, sampai: _rentang.sampai),
                    labelPeriode: _rentang.label,
                  ),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(b.nama, style: AppText.body.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink))),
                      StatusChip(label: '${b.peristiwa} peristiwa', color: AppColors.muted),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.lg,
                    runSpacing: AppSpacing.xs,
                    children: [
                      _Mini(label: 'Masuk', nilai: '${teksStok(b.masuk)} ${b.satuan}'),
                      _Mini(label: 'Terpakai', nilai: '${teksStok(b.terpakai)} ${b.satuan}'),
                      _Mini(label: 'Opname', nilai: '${teksStokBertanda(b.opname)} ${b.satuan}'),
                      _Mini(label: 'Edit', nilai: '${teksStokBertanda(b.edit)} ${b.satuan}'),
                      _Mini(label: 'Bersih', nilai: '${teksStokBertanda(b.perubahanBersih)} ${b.satuan}', tebal: true),
                      // Total rupiah + rata-rata kloter di
                      // samping Bersih (permintaan klien
                      // 23 Des), terus terang bila sebagian
                      // kloter harganya tidak tercatat.
                      if (b.kloterTotal > 0)
                        _Mini(
                          label: 'Total Masuk',
                          nilai: b.kloterBerharga > 0 ? rupiah(b.totalRupiahMasuk) : 'harga tidak tercatat',
                          tebal: true,
                        ),
                      if (b.rataRataHarga > 0) _Mini(label: 'Rata-rata', nilai: '${rupiah(b.rataRataHarga)}/${b.satuan}', tebal: true),
                      if (b.kloterBerharga > 0 && b.kloterBerharga < b.kloterTotal)
                        _Mini(label: 'Harga tercatat', nilai: 'dari ${b.kloterBerharga} dari ${b.kloterTotal} kloter'),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text('Ketuk untuk rincian peristiwa', style: AppText.caption.copyWith(color: AppColors.muted)),
                ],
              ),
            ),
          ],
          Text(
            'Catatan: dari riwayat mutasi gudang di perangkat ini — barang masuk, potongan penjualan otomatis, opname, dan edit manual. Riwayat menyimpan maksimal 800 peristiwa terakhir dan tidak terbagi per cabang.',
            style: AppText.caption.copyWith(color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}

class _KartuRingkasan extends StatelessWidget {
  const _KartuRingkasan({required this.label, required this.nilai});
  final String label;
  final String nilai;

  @override
  Widget build(BuildContext context) {
    final _ = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppText.caption.copyWith(color: AppColors.muted)),
          const SizedBox(height: AppSpacing.xs),
          Text(nilai, style: AppText.number.copyWith(color: AppColors.ink)),
        ],
      ),
    );
  }
}

class _Mini extends StatelessWidget {
  const _Mini({required this.label, required this.nilai, this.tebal = false});
  final String label;
  final String nilai;
  final bool tebal;

  @override
  Widget build(BuildContext context) {
    final _ = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppText.caption.copyWith(color: AppColors.muted)),
        Text(nilai, style: AppText.small.copyWith(fontWeight: tebal ? FontWeight.w800 : FontWeight.w600, color: AppColors.ink)),
      ],
    );
  }
}


/// Rincian peristiwa satu bahan (v0.62.1): kapan, jenis,
/// berapa jumlahnya, catatan, dan harga kloter untuk
/// barang masuk. Urut terbaru dulu.
class _RincianPeristiwaBahanScreen extends StatelessWidget {
  const _RincianPeristiwaBahanScreen({required this.rekap, required this.peristiwa, required this.labelPeriode});
  final RekapArusStok rekap;
  final List<MutasiStok> peristiwa;
  final String labelPeriode;

  String _labelJenis(String jenis) => switch (jenis) {
        'masuk' => 'Barang Masuk',
        'jual' => 'Terpakai Penjualan',
        'opname' => 'Opname',
        'reset' => 'Reset Penjualan',
        'reset-stok' => 'Reset Stok',
        _ => 'Edit Manual',
      };

  String _waktu(DateTime t) {
    final jam = t.hour.toString().padLeft(2, '0');
    final menit = t.minute.toString().padLeft(2, '0');
    return '${labelTgl(t)} · $jam.$menit';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Peristiwa ${rekap.nama}')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, paddingBawahAman(context)),
        children: [
          Text(labelPeriode, style: AppText.small.copyWith(color: AppColors.muted)),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.lg,
            runSpacing: AppSpacing.xs,
            children: [
              _Mini(label: 'Masuk', nilai: '${teksStok(rekap.masuk)} ${rekap.satuan}'),
              _Mini(label: 'Bersih', nilai: '${teksStokBertanda(rekap.perubahanBersih)} ${rekap.satuan}', tebal: true),
              if (rekap.kloterBerharga > 0) _Mini(label: 'Total Masuk', nilai: rupiah(rekap.totalRupiahMasuk), tebal: true),
              if (rekap.rataRataHarga > 0) _Mini(label: 'Rata-rata', nilai: '${rupiah(rekap.rataRataHarga)}/${rekap.satuan}', tebal: true),
              if (rekap.kloterBerharga > 0 && rekap.kloterBerharga < rekap.kloterTotal)
                _Mini(label: 'Harga tercatat', nilai: 'dari ${rekap.kloterBerharga} dari ${rekap.kloterTotal} kloter'),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          if (peristiwa.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
              child: Text('Tidak ada peristiwa pada periode ini.', textAlign: TextAlign.center, style: AppText.body.copyWith(color: AppColors.muted)),
            ),
          for (final m in peristiwa)
            AppCard(
              margin: const EdgeInsets.only(bottom: AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(_labelJenis(m.jenis), style: AppText.body.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink))),
                      Text('${teksStokBertanda(m.jumlah)} ${m.satuan}', style: AppText.body.copyWith(fontWeight: FontWeight.w800, color: AppColors.ink)),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(_waktu(m.waktu), style: AppText.small.copyWith(color: AppColors.muted)),
                  if (m.catatan.isNotEmpty) Text(m.catatan, style: AppText.small.copyWith(color: AppColors.muted)),
                  if (m.jenis == 'masuk')
                    Text(
                      hargaKloterTotal(m) != null
                          ? 'Harga kloter ${rupiah(hargaKloterTotal(m)!)}${m.hargaSatuan != null ? ' · ${rupiah(m.hargaSatuan!)}/${m.satuan}' : ''}'
                          : 'harga tidak tercatat',
                      style: AppText.small.copyWith(fontWeight: FontWeight.w600, color: AppColors.ink),
                    ),
                  Text('Stok sesudah: ${teksStok(m.stokSesudah)} ${m.satuan}', style: AppText.caption.copyWith(color: AppColors.muted)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
