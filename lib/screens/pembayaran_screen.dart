import 'package:flutter/material.dart';

import '../data.dart';
import '../theme.dart';
import '../widgets.dart';
import '../ikon.dart';

/// Satu baris pesanan yang ditampilkan di halaman Pembayaran
/// (nama, keterangan varian/catatan, jumlah, total baris).
class BarisBayar {
  const BarisBayar({required this.nama, this.keterangan = '', required this.qty, required this.total});

  final String nama;
  final String keterangan;
  final int qty;
  final int total;
}

/// Hasil halaman Pembayaran saat tombol Proses Bayar ditekan:
/// metode terpilih, jumlah tamu yang dicatat kasir (0 = tidak
/// dicatat, untuk Laporan Pengunjung), dan jenis pesanan final
/// ('Dine-in' | 'Bungkus') — jenis bisa diubah di halaman ini
/// dan WAJIB sinkron kembali ke tombol Dine-in/Bungkus di
/// Kasir (permintaan Adnan 2026-11-17). Batal (tombol kembali)
/// mengembalikan null seperti sebelumnya.
typedef HasilBayar = ({String metode, int tamu, String jenis, String nama, List<BagianBayar> bagian, int kembalian});

/// Halaman Pembayaran PENUH (v0.10.1, permintaan Adnan
/// 2026-11-15): dulu dialog melayang — sempit, tombol Proses
/// Bayar menimpa kolom saat keyboard naik. v0.10.2: tampilan
/// diperkaya atas keluhan Adnan "terlalu sederhana" — kartu
/// total emerald besar (bahasa visual yang sama dengan kartu
/// penjualan Beranda), rincian pesanan asli dari keranjang,
/// metode sebagai kartu pilih bergambar, nominal sebagai ubin
/// besar, dan kartu status kembalian/kurang. Perilaku tidak
/// berubah: mengembalikan HasilBayar (metode + tamu + jenis)
/// saat dibayar, null bila dibatalkan (tombol kembali).
class PembayaranScreen extends StatefulWidget {
  const PembayaranScreen({
    super.key,
    required this.subtotal,
    required this.service,
    required this.tax,
    required this.grandTotal,
    required this.servicePercent,
    required this.taxPercent,
    this.items = const [],
    this.diskon = 0,
    this.promoNama = '',
    this.jenisAwal = 'Dine-in',
    this.labelMeja = '',
  });

  final int subtotal;
  final int service;
  final int tax;
  final int grandTotal;
  final int servicePercent;
  final int taxPercent;
  final List<BarisBayar> items;

  /// Diskon promo yang sudah dikurangkan dari [grandTotal]
  /// (v0.11.0; 0 = tanpa promo) + nama promonya untuk baris
  /// rincian di kartu total.
  final int diskon;
  final String promoNama;

  /// Jenis pesanan awal dari tombol Dine-in/Bungkus di Kasir
  /// ('Dine-in' | 'Bungkus'). Bisa diubah di halaman ini dan
  /// hasil akhirnya dikembalikan lewat HasilBayar.
  final String jenisAwal;

  /// Label meja terpilih ('Meja 3'); tidak kosong = pesanan
  /// meja, jenisnya terkunci Dine-in (kartu tampil statis,
  /// tidak bisa diganti Bungkus).
  final String labelMeja;

  @override
  State<PembayaranScreen> createState() => _PembayaranScreenState();
}

class _PembayaranScreenState extends State<PembayaranScreen> {
  String _method = 'Tunai';
  int? _paid;

  /// Jenis pesanan yang sedang dipilih di halaman ini
  /// (diwarisi dari Kasir, bisa diubah di sini).
  late String _jenis = widget.jenisAwal;

  /// Jumlah tamu yang dicatat kasir (0 = tidak dicatat).
  int _tamu = 0;

  /// Nama pelanggan "atas nama" (v0.33.0, permintaan klien
  /// pengganti pemilih meja) — boleh kosong.
  final _namaCtrl = TextEditingController();
  // Kolom nominal & ubin berbagi satu nilai: memilih ubin
  // mengisi kolom (berformat titik), mengetik memperbarui ubin.
  final _amountCtrl = TextEditingController();

  /// Metode yang boleh jadi bagian pembayaran campuran
  /// (Multi, v0.35.0) + kolom & nilai isian per metode.
  static const _metodeBagian = ['Tunai', 'QRIS', 'Transfer Bank', 'E-Wallet'];
  final _bagianCtrl = <String, TextEditingController>{};
  final _bagianNilai = <String, int>{};

  @override
  void initState() {
    super.initState();
    for (final m in _metodeBagian) {
      _bagianCtrl[m] = TextEditingController();
      _bagianNilai[m] = 0;
    }
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _namaCtrl.dispose();
    for (final c in _bagianCtrl.values) {
      c.dispose();
    }
    super.dispose();
  }

  int get _totalBagian => _bagianNilai.values.fold(0, (a, b) => a + b);

  bool get _bisaProses {
    if (_method == 'Tunai') return _paid != null && _paid! >= widget.grandTotal;
    // Campuran hanya boleh diproses bila jumlah bagiannya
    // PAS sama dengan tagihan (tidak kurang, tidak lebih).
    if (_method == 'Multi') return _totalBagian == widget.grandTotal;
    return true;
  }

  /// Daftar bagian campuran yang terisi (> 0) untuk hasil.
  List<BagianBayar> get _bagianTerisi => [
        for (final m in _metodeBagian)
          if ((_bagianNilai[m] ?? 0) > 0) BagianBayar(metode: m, jumlah: _bagianNilai[m]!),
      ];

  void _pilihNominal(int amt) => setState(() {
        _paid = amt;
        _amountCtrl.text = ThousandsFormatter.format(amt);
      });

  @override
  Widget build(BuildContext context) {
    final change = (_paid ?? 0) - widget.grandTotal;
    final totalQty = widget.items.fold<int>(0, (a, b) => a + b.qty);
    return Scaffold(
      appBar: AppBar(title: const Text('Pembayaran')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          // ===== Kartu total: angka terpenting halaman ini =====
          Container(
            padding: const EdgeInsets.all(AppSpacing.xl),
            decoration: BoxDecoration(
              color: AppColors.accent,
              borderRadius: BorderRadius.circular(AppRadius.lg),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Total bayar', style: AppText.body.copyWith(color: Colors.white.withValues(alpha: 0.85), fontWeight: FontWeight.w600)),
                    if (widget.items.isNotEmpty)
                      Text('$totalQty item', style: AppText.small.copyWith(color: Colors.white.withValues(alpha: 0.75))),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(rupiah(widget.grandTotal), style: AppText.display.copyWith(color: Colors.white)),
                const SizedBox(height: AppSpacing.md),
                Divider(color: Colors.white.withValues(alpha: 0.3), height: 1),
                const SizedBox(height: AppSpacing.sm),
                _totalRow('Subtotal', widget.subtotal),
                _totalRow('Biaya layanan (${widget.servicePercent}%)', widget.service),
                _totalRow('Pajak (${widget.taxPercent}%)', widget.tax),
                if (widget.diskon > 0) _totalRow('Diskon${widget.promoNama.isNotEmpty ? ' · ${widget.promoNama}' : ''}', -widget.diskon),
              ],
            ),
          ),
          // ===== Jenis pesanan: sinkron dengan Kasir =====
          const SizedBox(height: AppSpacing.xl),
          Text('Jenis pesanan', style: AppText.subtitle),
          const SizedBox(height: AppSpacing.sm),
          if (widget.labelMeja.isNotEmpty)
            _kartuPilih(
              aktif: true,
              onTap: null,
              isi: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Ikon.table_restaurant_outlined, size: 26, color: AppColors.accentDark),
                  const SizedBox(width: AppSpacing.sm),
                  Text('Dine-in · ${widget.labelMeja}', style: AppText.subtitle.copyWith(fontSize: 14, color: AppColors.accentDark)),
                ],
              ),
            )
          else
            Row(
              children: [
                Expanded(child: _kartuJenis('Dine-in', Ikon.table_restaurant_outlined)),
                const SizedBox(width: AppSpacing.md),
                Expanded(child: _kartuJenis('Bungkus', Ikon.shopping_bag_outlined)),
              ],
            ),
          // ===== Atas nama pelanggan (v0.33.0) =====
          const SizedBox(height: AppSpacing.xl),
          Text('Atas nama', style: AppText.subtitle),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: _namaCtrl,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              hintText: 'Nama pelanggan — boleh kosong',
              prefixIcon: Icon(Ikon.person_outline, size: 20),
            ),
          ),
          // ===== Rincian pesanan dari keranjang =====
          if (widget.items.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xl),
            Text('Rincian pesanan', style: AppText.subtitle),
            const SizedBox(height: AppSpacing.sm),
            AppCard(
              child: Column(
                children: [
                  for (var i = 0; i < widget.items.length; i++) ...[
                    if (i > 0) const Divider(height: AppSpacing.lg),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 2),
                          decoration: BoxDecoration(color: AppColors.accentSoft, borderRadius: BorderRadius.circular(AppRadius.sm)),
                          child: Text('×${widget.items[i].qty}', style: AppText.small.copyWith(color: AppColors.accentDark, fontWeight: FontWeight.w700)),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(widget.items[i].nama, style: AppText.body.copyWith(fontWeight: FontWeight.w600)),
                              if (widget.items[i].keterangan.isNotEmpty)
                                Text(widget.items[i].keterangan, style: AppText.small.copyWith(color: AppColors.muted)),
                            ],
                          ),
                        ),
                        Text(rupiah(widget.items[i].total), style: AppText.body.copyWith(fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
          // ===== Jumlah tamu (untuk Laporan Pengunjung) =====
          const SizedBox(height: AppSpacing.xl),
          Text('Jumlah tamu', style: AppText.subtitle),
          const SizedBox(height: AppSpacing.sm),
          AppCard(
            child: Row(
              children: [
                Icon(Ikon.groups_outlined, color: AppColors.accentDark, size: 24),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_tamu == 0 ? 'Tidak dicatat' : '$_tamu orang', style: AppText.body.copyWith(fontWeight: FontWeight.w700)),
                      Text('Tidak wajib — untuk Laporan Pengunjung', style: AppText.caption.copyWith(color: AppColors.muted)),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Ikon.remove),
                  color: AppColors.accentDark,
                  onPressed: _tamu > 0 ? () => setState(() => _tamu--) : null,
                ),
                IconButton(
                  icon: const Icon(Ikon.add),
                  color: AppColors.accentDark,
                  onPressed: _tamu < 99 ? () => setState(() => _tamu++) : null,
                ),
              ],
            ),
          ),
          // ===== Metode pembayaran: kartu pilih =====
          const SizedBox(height: AppSpacing.xl),
          Text('Metode pembayaran', style: AppText.subtitle),
          const SizedBox(height: AppSpacing.sm),
          // Lima metode (v0.34.0 + v0.35.0): Tunai, QRIS,
          // Transfer Bank, E-Wallet diperlakukan sama — cukup
          // dipilih, tanpa panel tambahan (QRIS pun tanpa
          // gambar QR contoh). Multi membuka rincian campuran
          // di bawah. Hutang dihapus atas kata Adnan.
          Row(
            children: [
              Expanded(child: _kartuMetode('Tunai', Ikon.payments_outlined)),
              const SizedBox(width: AppSpacing.md),
              Expanded(child: _kartuMetode('QRIS', Ikon.qr_code_2)),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(child: _kartuMetode('Transfer Bank', Ikon.account_balance_outlined)),
              const SizedBox(width: AppSpacing.md),
              Expanded(child: _kartuMetode('E-Wallet', Ikon.account_balance_wallet_outlined)),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(child: _kartuMetode('Multi', Ikon.layers_outlined)),
            ],
          ),
          if (_method == 'Tunai') ...[
            const SizedBox(height: AppSpacing.xl),
            Text('Uang diterima', style: AppText.subtitle),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(child: _ubinNominal(widget.grandTotal, 'Uang pas', caption: rupiah(widget.grandTotal))),
                const SizedBox(width: AppSpacing.md),
                Expanded(child: _ubinNominal(50000, rupiah(50000))),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(child: _ubinNominal(100000, rupiah(100000))),
                const SizedBox(width: AppSpacing.md),
                Expanded(child: _ubinNominal(200000, rupiah(200000))),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _amountCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: const [ThousandsFormatter()],
              decoration: const InputDecoration(prefixText: 'Rp ', hintText: 'atau ketik nominal sendiri'),
              onChanged: (v) => setState(() => _paid = int.tryParse(v.replaceAll('.', ''))),
            ),
            if (_paid != null) ...[
              const SizedBox(height: AppSpacing.md),
              if (_paid! < widget.grandTotal)
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.warningSoft,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(color: AppColors.warningBorder),
                  ),
                  child: Row(
                    children: [
                      Icon(Ikon.error_outline, color: AppColors.warning, size: 20),
                      const SizedBox(width: AppSpacing.sm),
                      Text('Masih kurang ${rupiah(widget.grandTotal - _paid!)}', style: AppText.body.copyWith(color: AppColors.warning, fontWeight: FontWeight.w700)),
                    ],
                  ),
                )
              else
                // Kembalian dibuat SANGAT kelihatan (v0.36.0,
                // kata Adnan): pita emerald penuh, angka besar
                // putih — angka terpenting sesudah pelanggan
                // menyerahkan uang, jangan sampai kasir salah
                // baca. Kanan: uang yang diterima.
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
                  decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(AppRadius.md)),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Kembalian', style: AppText.small.copyWith(color: Colors.white70, fontWeight: FontWeight.w700)),
                            Text(rupiah(change), style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800)),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text('Diterima', style: AppText.small.copyWith(color: Colors.white70, fontWeight: FontWeight.w700)),
                          Text(rupiah(_paid!), style: AppText.body.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ],
                  ),
                ),
            ],
          ],
          // ===== Rincian campuran (Multi, v0.35.0) =====
          if (_method == 'Multi') ...[
            const SizedBox(height: AppSpacing.xl),
            Text('Rincian campuran', style: AppText.subtitle),
            const SizedBox(height: AppSpacing.xs),
            Text('Isi berapa dibayar lewat tiap cara. Jumlahnya harus pas sama dengan total tagihan.', style: AppText.small.copyWith(color: AppColors.muted)),
            const SizedBox(height: AppSpacing.sm),
            AppCard(
              child: Column(
                children: [
                  for (var i = 0; i < _metodeBagian.length; i++) ...[
                    if (i > 0) const Divider(height: AppSpacing.lg),
                    Row(
                      children: [
                        Expanded(child: Text(_metodeBagian[i], style: AppText.body.copyWith(fontWeight: FontWeight.w600))),
                        SizedBox(
                          width: 150,
                          child: TextField(
                            key: ValueKey('bagian-${_metodeBagian[i]}'),
                            controller: _bagianCtrl[_metodeBagian[i]],
                            keyboardType: TextInputType.number,
                            inputFormatters: const [ThousandsFormatter()],
                            textAlign: TextAlign.right,
                            decoration: const InputDecoration(prefixText: 'Rp ', hintText: '0'),
                            onChanged: (v) => setState(() => _bagianNilai[_metodeBagian[i]] = int.tryParse(v.replaceAll('.', '')) ?? 0),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const Divider(height: AppSpacing.lg),
                  Row(
                    children: [
                      const Expanded(child: Text('Jumlah bagian', style: AppText.body)),
                      Text('${rupiah(_totalBagian)} dari ${rupiah(widget.grandTotal)}', style: AppText.body.copyWith(fontWeight: FontWeight.w700)),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  if (_totalBagian < widget.grandTotal)
                    Text('Masih kurang ${rupiah(widget.grandTotal - _totalBagian)}.', style: AppText.small.copyWith(color: AppColors.warning, fontWeight: FontWeight.w700))
                  else if (_totalBagian > widget.grandTotal)
                    Text('Kelebihan ${rupiah(_totalBagian - widget.grandTotal)} — kurangi salah satu isian.', style: AppText.small.copyWith(color: AppColors.warning, fontWeight: FontWeight.w700))
                  else
                    Text('Pas. Sudah bisa diproses.', style: AppText.small.copyWith(color: AppColors.accentDark, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          ],
          // Metode selain Tunai & Multi tidak menampilkan
          // panel apa pun (v0.34.0): gambar QR contoh dihapus
          // atas kata Adnan — cukup dipilih lalu Proses Bayar.
          const SizedBox(height: AppSpacing.lg),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_method == 'Tunai' && _paid == null) ...[
                Text('Pilih nominal atau ketik jumlah uang diterima.', style: AppText.small.copyWith(color: AppColors.muted)),
                const SizedBox(height: AppSpacing.sm),
              ],
              PrimaryButton(
                label: 'Proses Bayar',
                onPressed: _bisaProses ? () => Navigator.of(context).pop((metode: _method, tamu: _tamu, jenis: _jenis, nama: _namaCtrl.text.trim(), bagian: _method == 'Multi' ? _bagianTerisi : const <BagianBayar>[], kembalian: _method == 'Tunai' && _paid != null && _paid! > widget.grandTotal ? _paid! - widget.grandTotal : 0)) : null,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Baris rincian di dalam kartu total (di atas latar emerald).
  Widget _totalRow(String label, int value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: AppText.small.copyWith(color: Colors.white.withValues(alpha: 0.8))),
            Text(rupiah(value), style: AppText.small.copyWith(color: Colors.white, fontWeight: FontWeight.w600)),
          ],
        ),
      );

  /// SATU sistem kartu tombol pilih (perbaikan Adnan 2026-11-16
  /// + update identitas v0.12.0): metode bayar dan ubin nominal
  /// memakai rangka yang sama persis — tinggi tetap 76, radius
  /// sama, perlakuan terpilih sama. Terpilih TIDAK lagi diisi
  /// pastel: cukup garis aksen 2px + isi berwarna aksen di atas
  /// permukaan kartu. Tanpa ikon centang (aturan permanen).
  Widget _kartuPilih({required bool aktif, required VoidCallback? onTap, required Widget isi, bool redup = false}) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: onTap,
        child: Container(
          height: 76,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: redup ? AppColors.track : AppColors.card,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: aktif ? AppColors.accent : AppColors.border, width: aktif ? 2 : 1),
          ),
          child: isi,
        ),
      ),
    );
  }

  /// Kartu pilih jenis pesanan (Dine-in/Bungkus) — rangka
  /// [_kartuPilih] yang sama dengan kartu metode.
  Widget _kartuJenis(String jenis, IconData icon) {
    final aktif = _jenis == jenis;
    return _kartuPilih(
      aktif: aktif,
      onTap: () => setState(() => _jenis = jenis),
      isi: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 26, color: aktif ? AppColors.accentDark : AppColors.muted),
          const SizedBox(height: 6),
          Text(jenis, style: AppText.subtitle.copyWith(fontSize: 14, color: aktif ? AppColors.accentDark : AppColors.ink)),
        ],
      ),
    );
  }

  /// Kartu pilih metode (Tunai/QRIS) — rangka [_kartuPilih].
  Widget _kartuMetode(String method, IconData icon) {
    final aktif = _method == method;
    return _kartuPilih(
      aktif: aktif,
      onTap: () => setState(() => _method = method),
      isi: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 26, color: aktif ? AppColors.accentDark : AppColors.muted),
          const SizedBox(height: 6),
          Text(method, style: AppText.subtitle.copyWith(fontSize: 13, color: aktif ? AppColors.accentDark : AppColors.ink)),
        ],
      ),
    );
  }

  /// Ubin nominal — rangka [_kartuPilih] yang sama dengan kartu
  /// metode; nominal di bawah total (selain Uang pas) redup & mati.
  Widget _ubinNominal(int amt, String label, {String? caption}) {
    final aktif = _paid == amt;
    final bisa = amt >= widget.grandTotal;
    return _kartuPilih(
      aktif: aktif,
      redup: !bisa,
      onTap: bisa ? () => _pilihNominal(amt) : null,
      isi: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: AppText.subtitle.copyWith(fontSize: 14, color: !bisa ? AppColors.muted : (aktif ? AppColors.accentDark : AppColors.ink))),
          if (caption != null)
            Text(caption, style: AppText.caption.copyWith(color: aktif ? AppColors.accentDark : AppColors.muted)),
        ],
      ),
    );
  }
}
