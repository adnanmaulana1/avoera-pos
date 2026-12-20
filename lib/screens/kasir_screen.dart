
import 'package:flutter/material.dart';
import '../data.dart';
import '../foto_sinkron.dart';
import '../theme.dart';
import '../widgets.dart';
import 'pembayaran_screen.dart';
import '../ikon.dart';

class KasirScreen extends StatefulWidget {
  const KasirScreen({
    super.key,
    required this.cart,
    required this.menus,
    required this.servicePercent,
    required this.taxPercent,
    this.kitchenEnabled = true,
    required this.onAdd,
    required this.onInc,
    required this.onDec,
    required this.onRemove,
    required this.onCheckout,
    this.promos = const [],
    this.sesiTerbuka = true,
    this.onBukaKasir,
    this.onTutupKasir,
    this.jenisAwal,
    this.promoIdAwal,
    this.onJenisBerubah,
    this.onPromoBerubah,
    this.kategoriList,
    this.onCetakStrukTerakhir,
  });

  final List<CartItem> cart;

  /// Daftar menu dari data tersimpan (bisa berubah lewat Kelola Menu).
  final List<MenuItem> menus;

  /// Persen biaya dari Pengaturan — berlaku langsung di hitungan kasir.
  final int servicePercent;
  final int taxPercent;

  /// Fitur dapur menyala? Menentukan bunyi dialog sesudah bayar:
  /// mati = tidak ada tiket, dialog TIDAK boleh mengaku pesanan
  /// diteruskan ke dapur (laporan Adnan 23:51: dialog lama selalu
  /// mengaku diteruskan walau dapur mati — tiketnya memang tidak
  /// dibuat, tapi tulisannya berbohong).
  final bool kitchenEnabled;
  final void Function(MenuItem menu, String variant, int unitPrice, String note) onAdd;
  final ValueChanged<CartItem> onInc;
  final ValueChanged<CartItem> onDec;
  final ValueChanged<CartItem> onRemove;
  final void Function(String paymentMethod, String orderType, Promo? promo, {int tamu, String namaPelanggan, List<BagianBayar> bagian}) onCheckout;

  /// Cetak struk transaksi yang BARU saja dibayar (v0.33.0,
  /// keluhan klien: di kasir tidak ada fitur cetak struk —
  /// dulu cetak hanya ada jauh di Riwayat → Detail).
  /// Mengembalikan pesan kesalahan, atau null bila terkirim.
  /// Null (callback tidak diberikan) = tombol tidak tampil.
  final Future<String?> Function()? onCetakStrukTerakhir;

  /// Promo yang bisa dipilih kasir (v0.11.0). Pilihan kasir
  /// hidup di state layar ini dan diteruskan ke onCheckout;
  /// besar diskon selalu dihitung hitungDiskonPromo.
  final List<Promo> promos;

  /// Sesi kasir sedang terbuka? Bila TIDAK, pita peringatan
  /// tampil di atas area menu — penjualan TIDAK pernah
  /// diblokir, hanya diingatkan (aturan Adnan). Bawaan true
  /// supaya konstruksi lama (tes) tidak berubah.
  final bool sesiTerbuka;
  final VoidCallback? onBukaKasir;

  /// Tombol "Tutup Kasir" di kepala halaman (v0.42.0,
  /// permintaan Adnan): kasir tidak perlu lagi membuka
  /// halaman Sesi Kasir hanya untuk menutup sesi. Null =
  /// tombol tidak tampil. Hanya tampil saat sesi terbuka.
  final VoidCallback? onTutupKasir;

  /// Draf kasir tersimpan (v0.16.0): jenis + promo dari sesi
  /// aplikasi sebelumnya, dikirim induk sesudah data selesai
  /// dimuat (null = belum siap, jangan terapkan apa pun).
  /// Perubahan pilihan dilaporkan balik lewat dua callback
  /// supaya induk bisa menyimpannya ke disk.
  final String? jenisAwal;
  final String? promoIdAwal;
  final ValueChanged<String>? onJenisBerubah;
  final ValueChanged<String?>? onPromoBerubah;

  /// Daftar kategori efektif dari induk (CRUD kategori
  /// v0.17.0, tanpa 'Semua'); null = pakai bawaan.
  final List<String>? kategoriList;

  @override
  State<KasirScreen> createState() => _KasirScreenState();
}

class _KasirScreenState extends State<KasirScreen> {
  String _category = 'Semua';
  String _query = '';
  String _orderType = 'Dine-in';

  /// Draf tersimpan hanya diterapkan SEKALI (v0.16.0) — sesudah
  /// itu pilihan kasir di sesi ini yang berkuasa. Penerapan bisa
  /// datang dari dua jalan: layar dibuat SESUDAH data termuat
  /// (initState) atau data selesai dimuat saat layar sudah
  /// tampil (didUpdateWidget).
  bool _draftDiterapkan = false;

  void _terapkanDraft() {
    if (_draftDiterapkan || widget.jenisAwal == null) return;
    _draftDiterapkan = true;
    _orderType = widget.jenisAwal!;
    final pid = widget.promoIdAwal;
    if (pid != null) {
      for (final p in widget.promos) {
        if (p.id == pid) {
          _promo = p;
          break;
        }
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _terapkanDraft();
  }

  @override
  void didUpdateWidget(KasirScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    _terapkanDraft();
  }

  /// Promo pilihan kasir untuk pesanan ini (v0.11.0). Direset
  /// sesudah pembayaran berhasil supaya tidak terbawa ke
  /// pelanggan berikutnya.
  Promo? _promo;

  /// Promo pilihan yang MASIH berlaku (ada di daftar & aktif).
  /// Promo yang dihapus/dinonaktifkan pemilik di tengah jalan
  /// berhenti berlaku tanpa kasir sadar ada yang berubah.
  Promo? get _promoBerlaku {
    final p = _promo;
    if (p == null) return null;
    for (final x in widget.promos) {
      if (x.id == p.id && x.aktif) return x;
    }
    return null;
  }

  int get _subtotal => widget.cart.fold(0, (a, c) => a + c.total);
  int get _service => (_subtotal * widget.servicePercent / 100).round();
  int get _tax => (_subtotal * widget.taxPercent / 100).round();
  int get _diskon => hitungDiskonPromo(_promoBerlaku, _subtotal);
  int get _grandTotal => _subtotal + _service + _tax - _diskon;
  int get _itemCount => widget.cart.fold(0, (a, c) => a + c.qty);

  List<MenuItem> get _filtered => widget.menus.where((m) {
        final inCat = _category == 'Semua' || m.category == _category;
        final inQuery = m.name.toLowerCase().contains(_query.toLowerCase());
        return inCat && inQuery;
      }).toList();

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final menuArea = _buildMenuArea();
    if (!wide) {
      return Column(
        children: [
          Expanded(child: menuArea),
          _buildMobileCartBar(),
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: menuArea),
        Container(
          width: 350,
          decoration: BoxDecoration(
            color: AppColors.card,
            border: Border(left: BorderSide(color: AppColors.border)),
          ),
          child: _CartPanel(
            cart: widget.cart,
            orderType: _orderType,
            subtotal: _subtotal,
            service: _service,
            tax: _tax,
            servicePercent: widget.servicePercent,
            taxPercent: widget.taxPercent,
            grandTotal: _grandTotal,
            diskon: _diskon,
            promoNama: _promoBerlaku?.nama ?? '',
            promoKurang: _promoBerlaku != null && _diskon == 0 ? _promoBerlaku!.minBelanja - _subtotal : 0,
            onTapPromo: widget.promos.where((p) => p.aktif).isEmpty ? null : () => _pilihPromo(context, () {}),
            onInc: widget.onInc,
            onDec: widget.onDec,
            onRemove: widget.onRemove,
            onPay: () => _openPayment(context),
          ),
        ),
      ],
    );
  }

  Widget _buildMenuArea() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeader(
            title: 'Kasir',
            subtitle: 'Ketuk menu untuk memilih varian. Ketuk + untuk tambah cepat.',
            // Tombol sesi di kepala halaman (v0.42.0, diubah
            // v0.45.0 jadi tombol yang BERUBAH mengikuti
            // keadaan sesi — permintaan Adnan: "button-nya
            // harusnya berubah"): sesi terbuka → Tutup Kasir;
            // sesi tertutup → Buka Kasir. Kasir selalu tahu
            // keadaan sesi dari satu tempat yang sama.
            trailing: widget.sesiTerbuka
                ? (widget.onTutupKasir != null
                    ? OutlinedButton.icon(
                        onPressed: widget.onTutupKasir,
                        icon: const Icon(Ikon.lock_outlined, size: 18),
                        label: const Text('Tutup Kasir'),
                      )
                    : null)
                : (widget.onBukaKasir != null
                    ? OutlinedButton.icon(
                        onPressed: widget.onBukaKasir,
                        icon: const Icon(Ikon.lock_open_outlined, size: 18),
                        label: const Text('Buka Kasir'),
                      )
                    : null),
          ),
          if (!widget.sesiTerbuka) ...[
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(color: AppColors.warningSoft, borderRadius: BorderRadius.circular(AppRadius.md), border: Border.all(color: AppColors.warningBorder)),
              child: Row(
                children: [
                  Icon(Ikon.error_outline, color: AppColors.warning, size: 20),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'Kasir belum dibuka — penjualan tetap tercatat, tapi tidak masuk sesi.',
                      style: AppText.small.copyWith(color: AppColors.warning, fontWeight: FontWeight.w600),
                    ),
                  ),
                  if (widget.onBukaKasir != null) TextButton(onPressed: widget.onBukaKasir, child: const Text('Buka')),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: TextField(
                  onChanged: (v) => setState(() => _query = v),
                  decoration: const InputDecoration(
                    hintText: 'Cari menu…',
                    prefixIcon: Icon(Ikon.search, size: 20),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              SegmentedButton<String>(
                // Tanpa ikon centang pada pilihan aktif (aturan
                // permanen Adnan) — cukup warna dari tema segmented.
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 'Dine-in', label: Text('Dine-in')),
                  ButtonSegment(value: 'Bungkus', label: Text('Bungkus')),
                ],
                selected: {_orderType},
                onSelectionChanged: (s) {
                  setState(() => _orderType = s.first);
                  widget.onJenisBerubah?.call(s.first);
                },
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          FilterChipRow(
            children: [
              for (final c in ['Semua', ...(widget.kategoriList ?? kategoriBawaan)])
                AppChip(
                  label: c,
                  selected: c == _category,
                  onSelected: (_) => setState(() => _category = c),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Expanded(
            child: _filtered.isEmpty
                ? const EmptyState(message: 'Menu tidak ditemukan.\nCoba kata kunci atau kategori lain.', icon: Ikon.search_off_outlined)
                : GridView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 180,
                      // 184: nama menu 2 baris (mis. "Nasi Goreng Kampung")
                      // butuh ruang penuh; di 168 baris keduanya kepotong.
                      mainAxisExtent: 184,
                      crossAxisSpacing: AppSpacing.md,
                      mainAxisSpacing: AppSpacing.md,
                    ),
                    itemCount: _filtered.length,
                    itemBuilder: (_, i) => _MenuCard(
                      item: _filtered[i],
                      onTap: () => _openVariantSheet(_filtered[i]),
                      // Tambah cepat: makanan tidak pakai varian gula.
                      // Menu BERVARIAN tidak ditebak variannya —
                      // tombol + membuka sheet pemilih (v0.40.0).
                      onQuickAdd: () => _filtered[i].bervarian
                          ? _openVariantSheet(_filtered[i])
                          : widget.onAdd(_filtered[i], _filtered[i].isDrink ? 'Reguler · Gula normal' : 'Reguler', _filtered[i].price, ''),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileCartBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.lg),
      decoration: BoxDecoration(color: AppColors.card, border: Border(top: BorderSide(color: AppColors.border))),
      child: Row(
        children: [
          Expanded(
            child: _Denyut(
              pemicu: _itemCount,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('$_itemCount item', style: AppText.small.copyWith(color: AppColors.muted)),
                  AnimatedRupiah(value: _grandTotal, style: AppText.title.copyWith(fontWeight: FontWeight.w800)),
                ],
              ),
            ),
          ),
          PrimaryButton(
            label: 'Lihat Keranjang',
            onPressed: widget.cart.isEmpty ? null : () => _openCartSheet(),
          ),
        ],
      ),
    );
  }

  void _openCartSheet() {
    showAppSheet<void>(
      context: context,
      isScrollControlled: true,
      // WAJIB StatefulBuilder: sheet adalah rute terpisah — tanpa ini
      // isi sheet digambar sekali saat dibuka dan tidak pernah segar
      // lagi, jadi tombol +/−/Hapus mengubah data tapi tampilan diam
      // (bug yang dilaporkan dari HP: keranjang "tidak berfungsi").
      // Angka total juga dihitung ulang di dalam builder ini.
      builder: (_) => StatefulBuilder(
        builder: (sheetCtx, setSheet) => SizedBox(
          height: MediaQuery.sizeOf(sheetCtx).height * 0.78,
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.only(top: AppSpacing.md),
                child: SheetHandle(),
              ),
              Expanded(
                child: _CartPanel(
                  cart: widget.cart,
                  orderType: _orderType,
                  subtotal: _subtotal,
                  service: _service,
                  tax: _tax,
                  servicePercent: widget.servicePercent,
                  taxPercent: widget.taxPercent,
                  grandTotal: _grandTotal,
                  diskon: _diskon,
                  promoNama: _promoBerlaku?.nama ?? '',
                  promoKurang: _promoBerlaku != null && _diskon == 0 ? _promoBerlaku!.minBelanja - _subtotal : 0,
                  onTapPromo: widget.promos.where((p) => p.aktif).isEmpty ? null : () => _pilihPromo(sheetCtx, () => setSheet(() {})),
                  onInc: (c) { widget.onInc(c); setSheet(() {}); },
                  onDec: (c) { widget.onDec(c); setSheet(() {}); },
                  onRemove: (c) { widget.onRemove(c); setSheet(() {}); },
                  onPay: () {
                    Navigator.pop(sheetCtx);
                    _openPayment(context);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openVariantSheet(MenuItem item) async {
    // Varian terpilih untuk menu bervarian (bawaan: varian
    // pertama). Menu biasa tidak memilih apa pun — nilai
    // varian keranjangnya tetap 'Reguler' (v0.40.0: baris
    // ukuran hardcoded 'Besar (+Rp4.000)' DIHAPUS; ukuran
    // sekarang varian asli buatan pemilik).
    VarianMenu? varianPilih = item.bervarian ? item.varian.first : null;
    var sugar = 'Gula normal';
    var qty = 1;
    final noteCtrl = TextEditingController();
    await showAppSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final unit = varianPilih?.harga ?? item.price;
          return Padding(
            padding: EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.md, AppSpacing.xl, AppSpacing.lg + MediaQuery.viewInsetsOf(ctx).bottom),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SheetHandle(),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(child: Text(item.name, style: AppText.title.copyWith(fontWeight: FontWeight.w800))),
                    Text(rupiah(unit), style: AppText.body.copyWith(fontWeight: FontWeight.w700, color: AppColors.accentDark)),
                  ],
                ),
                if (item.bervarian) ...[
                  const SizedBox(height: AppSpacing.lg),
                  Text('Varian', style: AppText.body.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      for (final v in item.varian)
                        AppChip(
                          label: '${v.nama} · ${rupiah(v.harga)}',
                          selected: varianPilih?.id == v.id,
                          onSelected: (_) => setSheet(() => varianPilih = v),
                        ),
                    ],
                  ),
                ],
                if (item.isDrink) ...[
                  const SizedBox(height: AppSpacing.md),
                  Text('Level Gula', style: AppText.body.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.sm,
                    children: [
                      for (final s in ['Gula normal', 'Less sugar', 'Tanpa gula'])
                        AppChip(label: s, selected: sugar == s, onSelected: (_) => setSheet(() => sugar = s)),
                    ],
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: noteCtrl,
                  decoration: const InputDecoration(
                    hintText: 'Catatan, contoh: tidak pedas, es sedikit…',
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Row(
                  children: [
                    QtyButton(icon: Ikon.remove, onPressed: qty > 1 ? () => setSheet(() => qty--) : null),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                      child: Text('$qty', style: AppText.title.copyWith(fontWeight: FontWeight.w800)),
                    ),
                    QtyButton(icon: Ikon.add, onPressed: () => setSheet(() => qty++)),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: PrimaryButton(
                        label: 'Tambah · ${rupiah(unit * qty)}',
                        onPressed: () {
                          // Nama varian mengalir lewat teks
                          // varian keranjang seperti biasa;
                          // minuman menambahkan level gula
                          // sesudah ' · ' (namaVarianDariTeks
                          // membaca bagian pertamanya).
                          final dasar = varianPilih?.nama ?? 'Reguler';
                          final variant = item.isDrink ? '$dasar · $sugar' : dasar;
                          for (var i = 0; i < qty; i++) {
                            widget.onAdd(item, variant, unit, noteCtrl.text.trim());
                          }
                          Navigator.pop(ctx);
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
    disposeControllersLater([noteCtrl]);
  }

  /// Sheet pemilih promo (v0.11.0): daftar promo aktif dengan
  /// besar diskon untuk subtotal SAAT INI + pilihan Tanpa
  /// Promo. [segarkanInduk] menyegarkan sheet keranjang di
  /// belakangnya (di panel lebar tidak perlu — setState layar
  /// ini sudah menggambar ulang panelnya).
  Future<void> _pilihPromo(BuildContext ctx, VoidCallback segarkanInduk) async {
    final aktif = widget.promos.where((p) => p.aktif).toList();
    // Hasil dibungkus record: pop dengan pilihan mengembalikan
    // (dipilih: true, promo: ...) — termasuk 'Tanpa Promo' yang
    // promonya null. Geser-tutup mengembalikan null polos dan
    // TIDAK mengubah pilihan yang sudah ada.
    final hasil = await showAppSheet<({bool dipilih, Promo? promo})>(
      context: ctx,
      isScrollControlled: true,
      builder: (sheetCtx) => Padding(
        padding: EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.md, AppSpacing.xl, AppSpacing.lg + MediaQuery.viewInsetsOf(sheetCtx).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SheetHandle(),
            const SizedBox(height: AppSpacing.md),
            Text('Pilih Promo', style: AppText.title.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: AppSpacing.sm),
            _BarisPilihPromo(
              nama: 'Tanpa Promo',
              keterangan: 'Harga normal',
              nilaiKanan: '',
              terpilih: _promoBerlaku == null,
              onTap: () => Navigator.of(sheetCtx).pop((dipilih: true, promo: null)),
            ),
            for (final p in aktif)
              _BarisPilihPromo(
                nama: p.nama,
                keterangan: p.minBelanja > 0 && _subtotal < p.minBelanja
                    ? 'Min. belanja ${rupiah(p.minBelanja)} · kurang ${rupiah(p.minBelanja - _subtotal)} lagi'
                    : (p.jenis == 'persen' ? 'Diskon ${p.nilai}% dari subtotal' : 'Potongan langsung'),
                nilaiKanan: hitungDiskonPromo(p, _subtotal) > 0 ? '-${rupiah(hitungDiskonPromo(p, _subtotal))}' : '',
                terpilih: _promoBerlaku?.id == p.id,
                onTap: () => Navigator.of(sheetCtx).pop((dipilih: true, promo: p)),
              ),
          ],
        ),
      ),
    );
    if (hasil == null || !hasil.dipilih || !ctx.mounted) return;
    setState(() => _promo = hasil.promo);
    widget.onPromoBerubah?.call(hasil.promo?.id);
    segarkanInduk();
  }

  Future<void> _openPayment(BuildContext context) async {
    // v0.10.1: pembayaran kini HALAMAN penuh (PembayaranScreen),
    // bukan dialog — permintaan Adnan 2026-11-15 (dialog sempit,
    // tombol menimpa kolom saat keyboard naik).
    final hasilBayar = await Navigator.of(context).push<HasilBayar>(
      MaterialPageRoute(
        builder: (_) => PembayaranScreen(
          subtotal: _subtotal,
          service: _service,
          tax: _tax,
          grandTotal: _grandTotal,
          diskon: _diskon,
          promoNama: _promoBerlaku?.nama ?? '',
          servicePercent: widget.servicePercent,
          taxPercent: widget.taxPercent,
          jenisAwal: _orderType,
          items: widget.cart
              .map((c) => BarisBayar(
                    nama: c.menu.name,
                    keterangan: [
                      if (c.variant.isNotEmpty && c.variant != 'Reguler') c.variant,
                      if (c.note.isNotEmpty) c.note,
                    ].join(' · '),
                    qty: c.qty,
                    total: c.total,
                  ))
              .toList(),
        ),
      ),
    );
    if (hasilBayar == null || !context.mounted) return;
    final paidTotal = _grandTotal;
    // Jenis final mengikuti pilihan TERAKHIR kasir — tombol
    // di Kasir atau kartu jenis di halaman Pembayaran,
    // keduanya sinkron (permintaan Adnan 2026-11-17):
    // perubahan di Pembayaran ditulis kembali ke tombol
    // Kasir untuk pesanan berikutnya.
    final jenisFinal = hasilBayar.jenis;
    if (jenisFinal != _orderType) {
      setState(() => _orderType = jenisFinal);
      widget.onJenisBerubah?.call(jenisFinal);
    }
    final orderTypeLabel = jenisFinal == 'Bungkus' ? 'Takeaway' : 'Dine-in';
    widget.onCheckout(hasilBayar.metode, orderTypeLabel, _promoBerlaku, tamu: hasilBayar.tamu, namaPelanggan: hasilBayar.nama, bagian: hasilBayar.bagian);
    // Promo sekali pakai per pesanan: kosongkan pilihan supaya
    // pelanggan berikutnya mulai dari harga normal.
    if (mounted) {
      setState(() => _promo = null);
      widget.onPromoBerubah?.call(null);
    }
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64, height: 64,
              decoration: BoxDecoration(color: AppColors.accentSoft, shape: BoxShape.circle),
              child: Icon(Ikon.check, color: AppColors.accent, size: 36),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text('Pembayaran Berhasil', style: AppText.title.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: AppSpacing.sm),
            Text('Metode: ${hasilBayar.metode} · ${rupiah(paidTotal)}',
                style: TextStyle(color: AppColors.muted)),
            // Kembalian besar di dialog berhasil (v0.36.0):
            // momen kasir menyerahkan uang kembali — angka
            // ini yang dibaca terakhir sebelum dialog ditutup.
            if (hasilBayar.kembalian > 0) ...[
              const SizedBox(height: AppSpacing.md),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
                decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(AppRadius.md)),
                child: Column(
                  children: [
                    Text('Kembalian', style: AppText.small.copyWith(color: Colors.white70, fontWeight: FontWeight.w700)),
                    Text(rupiah(hasilBayar.kembalian), style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.xs),
            Text(widget.kitchenEnabled ? 'Pesanan diteruskan ke dapur.' : 'Transaksi tercatat di laporan.', style: TextStyle(color: AppColors.muted)),
          ],
        ),
        actions: [
          if (widget.onCetakStrukTerakhir != null)
            OutlinedButton.icon(
              onPressed: () async {
                Navigator.pop(ctx);
                final pesan = await widget.onCetakStrukTerakhir!();
                if (!context.mounted) return;
                tampilToast(context, pesan ?? 'Struk terkirim ke printer.', icon: pesan == null ? Ikon.check_circle_outline : Ikon.error_outline);
              },
              icon: const Icon(Ikon.print_outlined, size: 19),
              label: const Text('Cetak Struk'),
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
            ),
          PrimaryButton(
            label: 'Selesai',
            onPressed: () => Navigator.pop(ctx),
          ),
        ],
      ),
    );
  }
}

class _Denyut extends StatefulWidget {
  const _Denyut({required this.pemicu, required this.child});

  /// Nilai yang kenaikannya memicu denyut (mis. jumlah item).
  final int pemicu;
  final Widget child;

  @override
  State<_Denyut> createState() => _DenyutState();
}

class _DenyutState extends State<_Denyut> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 320));

  @override
  void didUpdateWidget(_Denyut old) {
    super.didUpdateWidget(old);
    if (widget.pemicu > old.pemicu) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (_, child) {
        final t = _c.value;
        final skala = 1 + 0.16 * (t == 0 || t == 1 ? 0 : (t < 0.5 ? t * 2 : (1 - t) * 2));
        return Transform.scale(scale: skala, alignment: Alignment.centerLeft, child: child);
      },
    );
  }
}

class _MenuCard extends StatefulWidget {
  const _MenuCard({required this.item, required this.onTap, required this.onQuickAdd});
  final MenuItem item;
  final VoidCallback onTap;
  final VoidCallback onQuickAdd;

  @override
  State<_MenuCard> createState() => _MenuCardState();
}

class _MenuCardState extends State<_MenuCard> {
  int _tekanan = 0;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final adaFoto = (item.imagePath != null && item.imagePath!.isNotEmpty) || (item.fotoUrl != null && item.fotoUrl!.isNotEmpty);
    // Desain v0.6.0 dipertahankan: kartu putih bersih, warna menu
    // sebagai identitas. v0.8.0: menu dengan foto memakai foto
    // sebagai kepala kartu; tombol + berdenyut saat ditekan dan
    // total di bar keranjang ikut bergerak (animasi masuk
    // keranjang yang diminta Adnan).
    return Material(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(AppRadius.md),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.onTap,
        child: Container(
          decoration: cardDecoration(),
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (adaFoto)
                FotoAwanTampil(
                  kunciCache: kunciCacheFotoMenu(item),
                  pathLokal: item.imagePath,
                  url: item.fotoUrl,
                  fallback: _kotakIkon(item),
                  width: double.infinity,
                  height: 62,
                  radius: AppRadius.sm,
                )
              else
                _kotakIkon(item),
              const SizedBox(height: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis,
                        style: AppText.body.copyWith(fontWeight: FontWeight.w600)),
                    const SizedBox(height: AppSpacing.xs),
                    Text(item.category, style: AppText.caption.copyWith(color: AppColors.muted)),
                  ],
                ),
              ),
              Row(
                children: [
                  // Menu bervarian: harga termurah + 'Mulai'
                  // (v0.40.0) — harga pastinya dipilih di sheet.
                  Expanded(
                    child: Text(
                      item.bervarian ? 'Mulai ${rupiah(item.hargaTampil)}' : rupiah(item.price),
                      style: AppText.body.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  _Denyut(
                    pemicu: _tekanan,
                    child: QtyButton(
                      icon: Ikon.add,
                      filled: true,
                      onPressed: () {
                        setState(() => _tekanan++);
                        widget.onQuickAdd();
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _kotakIkon(MenuItem item) => Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: item.color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
        child: Icon(item.icon, color: item.color, size: 22),
      );
}

class _CartPanel extends StatelessWidget {
  const _CartPanel({
    required this.cart,
    required this.orderType,
    required this.subtotal,
    required this.service,
    required this.tax,
    required this.servicePercent,
    required this.taxPercent,
    required this.grandTotal,
    required this.onInc,
    required this.onDec,
    required this.onRemove,
    required this.onPay,
    this.diskon = 0,
    this.promoNama = '',
    this.promoKurang = 0,
    this.onTapPromo,
  });

  final List<CartItem> cart;
  final String orderType;
  final int subtotal, service, tax, grandTotal;
  final int servicePercent, taxPercent;
  final ValueChanged<CartItem> onInc, onDec, onRemove;
  final VoidCallback onPay;

  /// Promo di panel keranjang (v0.11.0): [diskon] yang sedang
  /// berlaku, nama promo terpilih, sisa belanja untuk memenuhi
  /// syaratnya (0 = syarat terpenuhi / tanpa promo), dan aksi
  /// membuka pemilih (null = tidak ada promo aktif sama sekali,
  /// baris promo disembunyikan).
  final int diskon;
  final String promoNama;
  final int promoKurang;
  final VoidCallback? onTapPromo;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.sm),
          child: Row(
            children: [
              Expanded(child: Text('Pesanan', style: AppText.title.copyWith(fontWeight: FontWeight.w800))),
              StatusChip(
                label: orderType,
                color: AppColors.accentDark,
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: cart.isEmpty
              ? const EmptyState(message: 'Keranjang masih kosong.\nKetuk menu untuk menambah.', icon: Ikon.shopping_basket_outlined)
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  itemCount: cart.length,
                  separatorBuilder: (_, _) => const Divider(height: 1, indent: AppSpacing.lg, endIndent: AppSpacing.lg),
                  itemBuilder: (_, i) {
                    final c = cart[i];
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.sm),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(child: Text(c.menu.name, style: const TextStyle(fontWeight: FontWeight.w600))),
                              Text(rupiah(c.total), style: const TextStyle(fontWeight: FontWeight.w700)),
                            ],
                          ),
                          Text(c.variant, style: AppText.small.copyWith(color: AppColors.muted)),
                          if (c.note.isNotEmpty) Text('Catatan: ${c.note}', style: AppText.small.copyWith(color: AppColors.muted, fontStyle: FontStyle.italic)),
                          const SizedBox(height: AppSpacing.xs),
                          Row(
                            children: [
                              QtyButton(icon: Ikon.remove, onPressed: () => onDec(c)),
                              Padding(padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs), child: Text('${c.qty}', style: const TextStyle(fontWeight: FontWeight.w800))),
                              QtyButton(icon: Ikon.add, onPressed: () => onInc(c)),
                              const Spacer(),
                              TextButton.icon(
                                onPressed: () => onRemove(c),
                                style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                                icon: const Icon(Ikon.delete_outline, size: 20),
                                label: const Text('Hapus'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.lg),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: AppColors.border))),
          child: Column(
            children: [
              _row('Subtotal', subtotal),
              _row('Biaya layanan ($servicePercent%)', service),
              _row('Pajak ($taxPercent%)', tax),
              if (onTapPromo != null)
                InkWell(
                  onTap: onTapPromo,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                    child: Row(
                      children: [
                        Icon(Ikon.local_offer_outlined, size: 17, color: AppColors.accentDark),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            promoNama.isEmpty ? 'Pakai Promo' : 'Promo · $promoNama',
                            style: AppText.small.copyWith(color: AppColors.accentDark, fontWeight: FontWeight.w700),
                          ),
                        ),
                        if (promoKurang > 0)
                          Text('kurang ${rupiah(promoKurang)} lagi', style: AppText.caption.copyWith(color: AppColors.warning, fontWeight: FontWeight.w700))
                        else
                          Icon(Ikon.chevron_right, size: 17, color: AppColors.muted),
                      ],
                    ),
                  ),
                ),
              if (diskon > 0)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Diskon promo', style: AppText.small.copyWith(color: AppColors.muted)),
                      Text('-${rupiah(diskon)}', style: AppText.small.copyWith(color: AppColors.accentDark, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              const Divider(),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Total', style: AppText.subtitle.copyWith(fontWeight: FontWeight.w800)),
                  AnimatedRupiah(value: grandTotal, style: AppText.title.copyWith(fontWeight: FontWeight.w800)),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              SizedBox(
                width: double.infinity,
                child: PrimaryButton(
                  label: 'Bayar Sekarang',
                  onPressed: cart.isEmpty ? null : onPay,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _row(String label, int value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: AppText.small.copyWith(color: AppColors.muted)),
            Text(rupiah(value), style: AppText.small),
          ],
        ),
      );
}

/// Satu baris pilihan di sheet pemilih promo kasir.
class _BarisPilihPromo extends StatelessWidget {
  const _BarisPilihPromo({required this.nama, required this.keterangan, required this.nilaiKanan, required this.terpilih, required this.onTap});
  final String nama;
  final String keterangan;
  final String nilaiKanan;
  final bool terpilih;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final _ = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md, horizontal: AppSpacing.sm),
        child: Row(
          children: [
            Icon(terpilih ? Ikon.radio_button_checked : Ikon.radio_button_unchecked, size: 21, color: terpilih ? AppColors.accentDark : AppColors.muted),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(nama, style: AppText.body.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink)),
                  Text(keterangan, style: AppText.caption.copyWith(color: AppColors.muted)),
                ],
              ),
            ),
            if (nilaiKanan.isNotEmpty) Text(nilaiKanan, style: AppText.body.copyWith(fontWeight: FontWeight.w800, color: AppColors.accentDark)),
          ],
        ),
      ),
    );
  }
}
