import 'package:flutter/material.dart';

import '../data.dart';
import '../export.dart';
import '../ikon.dart';
import '../theme.dart';
import '../widgets.dart';
import 'laporan_bersama.dart';

/// Laporan Penjualan per Kategori + per Faktur (v0.62.0,
/// permintaan klien pilot 22 Des meniru contoh PDF
/// mereka: kepala nama usaha/alamat/telepon/periode,
/// kategori → menu + varian, terjual, total, subtotal
/// kategori, total penjualan). Nilai uang format rupiah.

String _dua(int n) => n.toString().padLeft(2, '0');
String _jam(DateTime t) => '${_dua(t.hour)}:${_dua(t.minute)}';

/// Kepala dokumen laporan: nama usaha, alamat, telepon,
/// periode — persis susunan contoh klien.
String _kepalaUsaha({
  required String namaUsaha,
  required String alamatUsaha,
  required String teleponUsaha,
  required String judul,
  required String periode,
}) {
  final b = StringBuffer()
    ..writeln(namaUsaha)
    ..writeln(alamatUsaha)
    ..writeln('Nomor Telepon: $teleponUsaha')
    ..writeln(judul)
    ..write('Periode: $periode');
  return b.toString();
}

class _KepalaLayar extends StatelessWidget {
  const _KepalaLayar({required this.namaUsaha, required this.alamatUsaha, required this.teleponUsaha, required this.periode});
  final String namaUsaha;
  final String alamatUsaha;
  final String teleponUsaha;
  final String periode;

  @override
  Widget build(BuildContext context) {
    final _ = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(namaUsaha, style: AppText.subtitle.copyWith(fontWeight: FontWeight.w800, color: AppColors.ink)),
        if (alamatUsaha.isNotEmpty) Text(alamatUsaha, style: AppText.caption.copyWith(color: AppColors.muted)),
        if (teleponUsaha.isNotEmpty) Text('Nomor Telepon: $teleponUsaha', style: AppText.caption.copyWith(color: AppColors.muted)),
        Text('Periode: $periode', style: AppText.caption.copyWith(color: AppColors.muted)),
      ],
    );
  }
}

/// Penjualan per kategori menu: kategori → baris
/// menu/varian (terjual, total), subtotal kategori,
/// total penjualan. Hanya transaksi Lunas.
class LaporanPerKategoriScreen extends StatefulWidget {
  const LaporanPerKategoriScreen({
    super.key,
    required this.transactions,
    required this.menus,
    required this.branchId,
    required this.namaUsaha,
    required this.alamatUsaha,
    required this.teleponUsaha,
  });
  final List<TxRecord> transactions;
  final List<MenuItem> menus;
  final String branchId;
  final String namaUsaha;
  final String alamatUsaha;
  final String teleponUsaha;

  @override
  State<LaporanPerKategoriScreen> createState() => _LaporanPerKategoriScreenState();
}

class _LaporanPerKategoriScreenState extends State<LaporanPerKategoriScreen> {
  RentangPeriode _rentang = rentangBulanIni();

  @override
  Widget build(BuildContext context) {
    final hasil = ringkasPenjualanPerKategori(
      transactions: widget.transactions,
      menus: widget.menus,
      branchId: widget.branchId,
      dari: _rentang.dari,
      sampai: _rentang.sampai,
    );

    Future<void> ekspor() {
      final r = StringBuffer(
        _kepalaUsaha(
          namaUsaha: widget.namaUsaha,
          alamatUsaha: widget.alamatUsaha,
          teleponUsaha: widget.teleponUsaha,
          judul: 'Laporan Penjualan Perkategori',
          periode: _rentang.label,
        ),
      );
      for (final k in hasil.kelompok) {
        r.writeln('\n${k.kategori}');
        for (final b in k.baris) {
          r.writeln('• ${b.label}: ${b.terjual} terjual — ${rupiah(b.total)}');
        }
        r.writeln('Subtotal ${k.kategori}: ${k.terjual} terjual — ${rupiah(k.subtotal)}');
      }
      r.write('\nTotal Penjualan: ${hasil.totalTerjual} terjual — ${rupiah(hasil.totalPenjualan)}');
      return bukaPratinjauLaporan(
        context,
        judul: 'Laporan Penjualan Perkategori',
        ringkasan: r.toString(),
        kepala: const ['Kategori / Nama', 'Terjual', 'Total'],
        baris: [
          for (final k in hasil.kelompok) ...[
            [k.kategori, '', ''],
            for (final b in k.baris) [b.label, '${b.terjual}', rupiah(b.total)],
            ['Subtotal ${k.kategori}', '${k.terjual}', rupiah(k.subtotal)],
          ],
          ['Total Penjualan', '${hasil.totalTerjual}', rupiah(hasil.totalPenjualan)],
        ],
        catatan: 'Hanya transaksi lunas. Varian tampil sebagai baris sendiri.',
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Penjualan per Kategori'),
        actions: [TombolEkspor(onPressed: ekspor)],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, paddingBawahAman(context)),
        children: [
          PemilihPeriode(onChanged: (r) => setState(() => _rentang = r)),
          const SizedBox(height: AppSpacing.lg),
          _KepalaLayar(
            namaUsaha: widget.namaUsaha,
            alamatUsaha: widget.alamatUsaha,
            teleponUsaha: widget.teleponUsaha,
            periode: _rentang.label,
          ),
          const SizedBox(height: AppSpacing.md),
          KartuHero(
            label: 'Total Penjualan · ${_rentang.label}',
            nilai: rupiah(hasil.totalPenjualan),
            keterangan: '${hasil.totalTerjual} item terjual · ${hasil.jumlahTransaksi} transaksi lunas · ${hasil.kelompok.length} kategori',
          ),
          const SizedBox(height: AppSpacing.lg),
          if (hasil.kelompok.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
              child: Text(
                'Tidak ada penjualan lunas pada periode ini.',
                textAlign: TextAlign.center,
                style: AppText.body.copyWith(color: AppColors.muted),
              ),
            ),
          for (final k in hasil.kelompok) ...[
            JudulSeksi(ikon: Ikon.layers_outlined, teks: k.kategori),
            const SizedBox(height: AppSpacing.sm),
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
              child: Column(
                children: [
                  for (var i = 0; i < k.baris.length; i++) ...[
                    if (i > 0) const GarisTipis(),
                    BarisNilai(
                      label: k.baris[i].label,
                      catatan: '${k.baris[i].terjual} terjual',
                      nilai: rupiah(k.baris[i].total),
                    ),
                  ],
                  const GarisTipis(),
                  BarisNilai(
                    label: 'Subtotal ${k.kategori}',
                    catatan: '${k.terjual} terjual',
                    nilai: rupiah(k.subtotal),
                    tebal: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
        ],
      ),
    );
  }
}

/// Penjualan per faktur: daftar transaksi per nomor
/// faktur dalam periode (waktu, kasir, item ringkas,
/// metode, status, total), urut waktu.
class LaporanPerFakturScreen extends StatefulWidget {
  const LaporanPerFakturScreen({
    super.key,
    required this.transactions,
    required this.branchId,
    required this.namaUsaha,
    required this.alamatUsaha,
    required this.teleponUsaha,
  });
  final List<TxRecord> transactions;
  final String branchId;
  final String namaUsaha;
  final String alamatUsaha;
  final String teleponUsaha;

  @override
  State<LaporanPerFakturScreen> createState() => _LaporanPerFakturScreenState();
}

class _LaporanPerFakturScreenState extends State<LaporanPerFakturScreen> {
  RentangPeriode _rentang = rentangBulanIni();

  String _itemRingkas(TxRecord t) {
    if (t.lines.isEmpty) return '${t.items} item';
    return t.lines.map((l) => '${l.qty}× ${l.nama}${l.keterangan.isEmpty ? '' : ' (${l.keterangan})'}').join('; ');
  }

  @override
  Widget build(BuildContext context) {
    final hasil = daftarFakturPenjualan(
      transactions: widget.transactions,
      branchId: widget.branchId,
      dari: _rentang.dari,
      sampai: _rentang.sampai,
    );
    final daftar = hasil.daftar;

    Future<void> ekspor() {
      final r = StringBuffer(
        _kepalaUsaha(
          namaUsaha: widget.namaUsaha,
          alamatUsaha: widget.alamatUsaha,
          teleponUsaha: widget.teleponUsaha,
          judul: 'Laporan Penjualan per Faktur',
          periode: _rentang.label,
        ),
      );
      for (final t in daftar) {
        r.writeln('\n• ${labelTgl(t.at)} ${_jam(t.at)} · ${t.id} · ${t.method} · ${t.status} — ${rupiah(t.total)}');
      }
      r.write('\nTotal Lunas: ${rupiah(hasil.totalLunas)} (${hasil.jumlahLunas} faktur lunas dari ${daftar.length} faktur)');
      return bukaPratinjauLaporan(
        context,
        judul: 'Laporan Penjualan per Faktur',
        ringkasan: r.toString(),
        kepala: const ['Faktur', 'Waktu', 'Kasir', 'Item', 'Metode', 'Status', 'Total'],
        baris: [
          for (final t in daftar)
            [t.id, '${labelTgl(t.at)} ${_jam(t.at)}', t.namaKasir.isEmpty ? '-' : t.namaKasir, _itemRingkas(t), t.method, t.status, rupiah(t.total)],
          ['TOTAL LUNAS', '', '', '', '', '${hasil.jumlahLunas} faktur', rupiah(hasil.totalLunas)],
        ],
        catatan: 'Semua status tampil; total hanya menjumlah faktur lunas.',
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Penjualan per Faktur'),
        actions: [TombolEkspor(onPressed: ekspor)],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, paddingBawahAman(context)),
        children: [
          PemilihPeriode(onChanged: (r) => setState(() => _rentang = r)),
          const SizedBox(height: AppSpacing.lg),
          _KepalaLayar(
            namaUsaha: widget.namaUsaha,
            alamatUsaha: widget.alamatUsaha,
            teleponUsaha: widget.teleponUsaha,
            periode: _rentang.label,
          ),
          const SizedBox(height: AppSpacing.md),
          KartuHero(
            label: 'Total Lunas · ${_rentang.label}',
            nilai: rupiah(hasil.totalLunas),
            keterangan: '${hasil.jumlahLunas} faktur lunas dari ${daftar.length} faktur pada periode ini',
          ),
          const SizedBox(height: AppSpacing.lg),
          if (daftar.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
              child: Text(
                'Tidak ada faktur pada periode ini.',
                textAlign: TextAlign.center,
                style: AppText.body.copyWith(color: AppColors.muted),
              ),
            )
          else
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
              child: Column(
                children: [
                  for (var i = 0; i < daftar.length; i++) ...[
                    if (i > 0) const GarisTipis(),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${daftar[i].id} · ${labelTgl(daftar[i].at)} ${_jam(daftar[i].at)}',
                                  style: AppText.body.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink),
                                ),
                                Text(
                                  [
                                    if (daftar[i].namaKasir.isNotEmpty) 'Kasir ${daftar[i].namaKasir}',
                                    _itemRingkas(daftar[i]),
                                    daftar[i].method,
                                    daftar[i].status,
                                  ].join(' · '),
                                  style: AppText.caption.copyWith(color: AppColors.muted),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Text(
                            rupiah(daftar[i].total),
                            style: AppText.body.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}
