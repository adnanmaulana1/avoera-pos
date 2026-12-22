import 'package:flutter/material.dart';

import '../data.dart';
import '../export.dart';
import '../ikon.dart';
import '../theme.dart';
import '../widgets.dart';

const _bulanSingkat = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];

String _labelTgl(DateTime d) => '${d.day} ${_bulanSingkat[d.month - 1]} ${d.year}';

/// Reset Penjualan (v0.61.0, permintaan klien pilot 21 Des
/// 2026): hapus transaksi dalam rentang tanggal pilihan dari
/// Zona Berbahaya Pengaturan. Pratinjau jumlah + total per
/// status tampil sebelum apa pun terhapus, ada tawaran
/// ekspor dulu, dan konfirmasi terakhir wajib ketik RESET.
/// Penghapusan sesungguhnya (lokal + penanda anti-bangkit +
/// pengembalian stok) dikerjakan shell lewat [onReset].
class ResetPenjualanScreen extends StatefulWidget {
  const ResetPenjualanScreen({super.key, required this.transactions, required this.onReset});

  /// Semua transaksi perangkat ini (semua cabang) — dasar
  /// pratinjau. Reset berlaku untuk semua cabang.
  final List<TxRecord> transactions;

  /// Jalankan reset rentang inklusif [dari]–[sampai];
  /// mengembalikan jumlah transaksi yang terhapus.
  final int Function(DateTime dari, DateTime sampai) onReset;

  @override
  State<ResetPenjualanScreen> createState() => _ResetPenjualanScreenState();
}

class _ResetPenjualanScreenState extends State<ResetPenjualanScreen> {
  // Bawaan: bulan ini sampai hari ini — rentang yang paling
  // sering mau dibersihkan, dan pratinjau tetap menjaga
  // sebelum apa pun terhapus.
  late DateTime _dari;
  late DateTime _sampai;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _dari = DateTime(now.year, now.month, 1);
    _sampai = DateTime(now.year, now.month, now.day);
  }

  Future<void> _pilih({required bool dari}) async {
    final now = DateTime.now();
    final hasil = await showDatePicker(
      context: context,
      initialDate: dari ? _dari : _sampai,
      firstDate: DateTime(2025),
      lastDate: DateTime(now.year, now.month, now.day),
    );
    if (hasil == null || !mounted) return;
    setState(() {
      if (dari) {
        _dari = hasil;
        if (_sampai.isBefore(_dari)) _sampai = _dari;
      } else {
        _sampai = hasil;
        if (_dari.isAfter(_sampai)) _dari = _sampai;
      }
    });
  }

  Future<void> _eksporDulu(RingkasanResetPenjualan r) {
    String dua(int n) => n.toString().padLeft(2, '0');
    final daftar = [...r.daftar]..sort((a, b) => a.at.compareTo(b.at));
    final ringkasan = StringBuffer('Laporan Penjualan ${_labelTgl(_dari)} – ${_labelTgl(_sampai)} (${daftar.length} transaksi)\n');
    for (final t in daftar) {
      ringkasan.writeln('• ${t.at.day}/${t.at.month}/${t.at.year} ${dua(t.at.hour)}:${dua(t.at.minute)} · ${t.id} · ${t.method} · ${t.status} — ${rupiah(t.total)}');
    }
    ringkasan.writeln('Total: ${rupiah(r.total)}');
    return bukaPratinjauLaporan(
      context,
      judul: 'Laporan Penjualan',
      ringkasan: ringkasan.toString().trim(),
      kepala: const ['Tanggal', 'Jam', 'ID', 'Metode', 'Status', 'Item', 'Subtotal', 'Biaya Layanan', 'Pajak', 'Total'],
      baris: [
        for (final t in daftar)
          [
            '${t.at.day}/${t.at.month}/${t.at.year}',
            '${dua(t.at.hour)}:${dua(t.at.minute)}',
            t.id,
            t.method,
            t.status,
            '${t.items}',
            rupiah(t.subtotal),
            rupiah(t.service),
            rupiah(t.tax),
            rupiah(t.total),
          ],
      ],
      catatan: 'Total rentang: ${rupiah(r.total)}',
    );
  }

  Future<void> _konfirmasiReset(RingkasanResetPenjualan r) async {
    final ctrl = TextEditingController();
    final jalan = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) {
          final pas = ctrl.text.trim().toUpperCase() == 'RESET';
          return AlertDialog(
            title: const Text('Reset Penjualan?'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${r.jumlah} transaksi tanggal ${_labelTgl(_dari)} sampai ${_labelTgl(_sampai)} '
                  'senilai ${rupiah(r.total)} akan terhapus permanen dari perangkat ini, '
                  'perangkat lain, dan awan.',
                  style: AppText.small,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Stok bahan dari penjualan yang terhapus dikembalikan. Menu, bahan, sesi kasir, '
                  'pengeluaran, dan pengaturan TIDAK ikut terhapus. Keputusan ini tidak bisa dibatalkan.',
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
                label: 'Reset Penjualan',
                backgroundColor: AppColors.danger,
                onPressed: pas ? () => Navigator.of(ctx).pop(true) : null,
              ),
            ],
          );
        },
      ),
    );
    disposeControllersLater([ctrl]);
    if (jalan != true || !mounted) return;
    final terhapus = widget.onReset(_dari, _sampai);
    if (mounted) Navigator.of(context).pop(terhapus);
  }

  Widget _barisTanggal(String label, DateTime tgl, VoidCallback onTap) {
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.md),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
        child: Row(
          children: [
            Icon(Ikon.calendar_month_outlined, size: 20, color: AppColors.accentDark),
            const SizedBox(width: AppSpacing.lg),
            Expanded(child: Text(label, style: AppText.body.copyWith(fontWeight: FontWeight.w600))),
            Text(_labelTgl(tgl), style: AppText.body),
            const SizedBox(width: AppSpacing.sm),
            Icon(Ikon.chevron_right, size: 20, color: AppColors.muted),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = ringkasResetPenjualan(widget.transactions, _dari, _sampai);
    const urutanStatus = ['Lunas', 'Batal', 'Refund', 'Belum bayar'];
    final statusTampil = [
      for (final s in urutanStatus)
        if (r.perStatus.containsKey(s)) s,
      for (final s in r.perStatus.keys)
        if (!urutanStatus.contains(s)) s,
    ];
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Ikon.arrow_back),
          tooltip: 'Kembali',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text('Reset Penjualan'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Text(
            'Hapus transaksi penjualan dalam rentang tanggal pilihan, dari semua cabang. '
            'Lihat dulu pratinjaunya — tidak ada yang terhapus sebelum konfirmasi terakhir.',
            style: AppText.small.copyWith(color: AppColors.muted),
          ),
          const SizedBox(height: AppSpacing.lg),
          const SectionTitle('Rentang Tanggal'),
          const SizedBox(height: AppSpacing.sm),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _barisTanggal('Dari tanggal', _dari, () => _pilih(dari: true)),
                Divider(height: 1, color: AppColors.border),
                _barisTanggal('Sampai tanggal', _sampai, () => _pilih(dari: false)),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          const SectionTitle('Yang Akan Terhapus'),
          const SizedBox(height: AppSpacing.sm),
          AppCard(
            child: r.jumlah == 0
                ? Text(
                    'Tidak ada transaksi pada rentang ini. Pilih rentang lain bila perlu.',
                    style: AppText.body.copyWith(color: AppColors.muted),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text('${r.jumlah} transaksi', style: AppText.subtitle),
                          ),
                          Text(rupiah(r.total), style: AppText.subtitle),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      for (final s in statusTampil)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                          child: Row(
                            children: [
                              Expanded(child: Text(s, style: AppText.small)),
                              Text('${r.perStatus[s]!.jumlah} transaksi', style: AppText.small.copyWith(color: AppColors.muted)),
                              const SizedBox(width: AppSpacing.lg),
                              Text(rupiah(r.perStatus[s]!.total), style: AppText.small.copyWith(fontWeight: FontWeight.w600)),
                            ],
                          ),
                        ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'Stok bahan dari penjualan Lunas yang terhapus dikembalikan ke stok.',
                        style: AppText.caption.copyWith(color: AppColors.muted),
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: AppSpacing.xl),
          PrimaryButton(
            label: 'Ekspor Dulu Sebelum Reset',
            onPressed: r.jumlah == 0 ? null : () => _eksporDulu(r),
          ),
          const SizedBox(height: AppSpacing.md),
          PrimaryButton(
            label: 'Reset Penjualan',
            backgroundColor: AppColors.danger,
            onPressed: r.jumlah == 0 ? null : () => _konfirmasiReset(r),
          ),
        ],
      ),
    );
  }
}
