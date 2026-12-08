import 'package:flutter/material.dart';

import '../data.dart';
import '../ikon.dart';
import '../theme.dart';
import '../widgets.dart';
import 'kelola_widgets.dart';
import 'laporan_bersama.dart';
import 'margin_tipis_screen.dart' show teksPersen;

/// Menu khusus HPP & Margin (v0.26.0, diminta Adnan): pusat
/// hitungan modal & untung SEMUA menu dalam satu tempat —
/// ringkasan + grafik margin per menu, rincian bahan per
/// menu, simulasi perubahan harga (global & per menu), dan
/// pengaturan ambang margin. Halaman ini halaman utama
/// (masuk sidebar & drawer), bukan laporan sekali buka.
class HppMarginScreen extends StatefulWidget {
  const HppMarginScreen({
    super.key,
    required this.menus,
    required this.ingredients,
    required this.transactions,
    required this.branchId,
    required this.batasTipis,
    required this.batasCukup,
    required this.targetMargin,
    required this.onSimpanPengaturan,
    required this.onUbahHarga,
    this.onAturResep,
    this.onBukaResep,
    this.onIsiHargaBahan,
    this.onSimpanBiaya,
    this.onUbahHargaOjol,
    this.onAturResepVarian,
    this.onUbahHargaVarian,
    this.onSimpanBiayaVarian,
    this.onUbahHargaOjolVarian,
  });

  final List<MenuItem> menus;
  final List<Ingredient> ingredients;
  final List<TxRecord> transactions;
  final String branchId;
  final int batasTipis;
  final int batasCukup;
  final int targetMargin;
  final void Function(int batasTipis, int batasCukup, int targetMargin) onSimpanPengaturan;
  final void Function(MenuItem menu, int hargaBaru) onUbahHarga;

  /// Buka editor menu (bagian resep) untuk satu menu —
  /// tombol 'Atur Resep' pada menu yang belum punya resep
  /// (v0.26.1) dan 'Ubah Resep' di lembar rincian menu yang
  /// sudah punya resep (v0.27.1 — Adnan mengetuk rincian
  /// Butterscotch Latte-nya dan tidak menemukan jalan
  /// mengubah resepnya dari sini). Null = tombol tidak tampil.
  final void Function(MenuItem menu)? onAturResep;

  /// Buka halaman Resep Menu (daftar semua menu + status
  /// resepnya). Null = tombol tidak tampil.
  final VoidCallback? onBukaResep;

  /// Isi harga beli satu bahan langsung dari lembar
  /// rincian (v0.28.2 — Adnan mengetuk Americano-nya:
  /// resep ada tapi harga bahan kosong, dan lembarnya
  /// jalan buntu, tidak bisa mengedit apa pun dari sana).
  /// Null = tombol Isi Harga tidak tampil.
  final void Function(Ingredient bahan, int hargaBaru)? onIsiHargaBahan;

  /// Simpan biaya kemasan (dine-in & take-away) + persen
  /// penyusutan sebuah menu dari lembar rincian (v0.30.0).
  /// Null = bagian kemasan tidak bisa diubah dari sini.
  final void Function(MenuItem menu, int kemasanDineIn, int kemasanTakeAway, double persenWaste)? onSimpanBiaya;

  /// Terapkan harga ojol hasil simulasi ke menu (v0.30.0).
  /// Null = tombol pakai harga ojol tidak tampil.
  final void Function(MenuItem menu, int hargaOjol)? onUbahHargaOjol;

  /// Versi per-VARIAN dari callback di atas (v0.40.0):
  /// lembar rincian entri varian mengedit varian itu —
  /// resep, harga, kemasan, dan harga ojolnya. Null =
  /// lembar varian jatuh ke callback tingkat menu.
  final void Function(MenuItem menu, VarianMenu varian)? onAturResepVarian;
  final void Function(MenuItem menu, VarianMenu varian, int hargaBaru)? onUbahHargaVarian;
  final void Function(MenuItem menu, VarianMenu varian, int kemasanDineIn, int kemasanTakeAway, double persenWaste)? onSimpanBiayaVarian;
  final void Function(MenuItem menu, VarianMenu varian, int hargaOjol)? onUbahHargaOjolVarian;

  @override
  State<HppMarginScreen> createState() => _HppMarginScreenState();
}

class _HppMarginScreenState extends State<HppMarginScreen> {
  int _tab = 0; // 0 Ringkasan, 1 Per Menu, 2 Simulasi, 3 Pengaturan
  String _urut = 'tipis';
  bool _saringBelumResep = false;
  double _simHarga = 0;
  double _simBahan = 0;
  late final TextEditingController _tipisCtrl;
  late final TextEditingController _cukupCtrl;
  late final TextEditingController _targetCtrl;
  String? _galatAtur;

  @override
  void initState() {
    super.initState();
    _tipisCtrl = TextEditingController(text: '${widget.batasTipis}');
    _cukupCtrl = TextEditingController(text: '${widget.batasCukup}');
    _targetCtrl = TextEditingController(text: '${widget.targetMargin}');
  }

  @override
  void dispose() {
    _tipisCtrl.dispose();
    _cukupCtrl.dispose();
    _targetCtrl.dispose();
    super.dispose();
  }

  Color _warnaKelas(KelasMargin k) => switch (k) {
        KelasMargin.tipis => AppColors.danger,
        KelasMargin.cukup => AppColors.warning,
        KelasMargin.tebal => AppColors.accentDark,
      };

  String _labelKelas(KelasMargin k) => switch (k) {
        KelasMargin.tipis => 'Tipis',
        KelasMargin.cukup => 'Cukup',
        KelasMargin.tebal => 'Tebal',
      };

  KelasMargin _kelas(double persen) => kelasMargin(persen, batasTipis: widget.batasTipis, batasCukup: widget.batasCukup);

  Map<String, int> get _terjual => jumlahTerjualPerMenu(
        transactions: widget.transactions,
        branchId: widget.branchId,
        dari: DateTime(2000),
        sampai: DateTime.now(),
      );

  @override
  Widget build(BuildContext context) {
    final semua = hitungMarginMenu(menus: widget.menus, ingredients: widget.ingredients);
    final terhitung = semua.where((m) => m.status == StatusMargin.terhitung).toList();
    return ListView(
      padding: EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, paddingBawahAman(context)),
      children: [
        const PageHeader(
          title: 'HPP & Margin',
          subtitle: 'Modal, untung, grafik, dan simulasi harga untuk semua menu',
        ),
        const SizedBox(height: AppSpacing.lg),
        FilterChipRow(
          children: [
            AppChip(label: 'Ringkasan', selected: _tab == 0, onSelected: (_) => setState(() => _tab = 0)),
            AppChip(label: 'Per Menu', selected: _tab == 1, onSelected: (_) => setState(() => _tab = 1)),
            AppChip(label: 'Simulasi', selected: _tab == 2, onSelected: (_) => setState(() => _tab = 2)),
            AppChip(label: 'Pengaturan', selected: _tab == 3, onSelected: (_) => setState(() => _tab = 3)),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        if (widget.menus.isEmpty)
          const EmptyState(message: 'Belum ada menu. Tambah menu dulu dari halaman Produk.', icon: Ikon.inventory_2_outlined)
        else if (_tab == 0)
          _tabRingkasan(semua)
        else if (_tab == 1)
          _tabPerMenu(semua)
        else if (_tab == 2)
          _tabSimulasi(terhitung)
        else
          _tabPengaturan(),
      ],
    );
  }

  // ---------- TAB RINGKASAN ----------
  /// Satu entri PERWAKILAN per menu dari daftar entri margin
  /// (v0.40.0): untuk agregat tingkat menu (rata-rata, laba
  /// kotor, matriks) — wakilnya entri berharga hargaTampil
  /// menu itu (varian termurah; menu biasa entri tunggalnya).
  List<MarginMenu> _perwakilan(List<MarginMenu> semua) {
    final hasil = <MarginMenu>[];
    for (final mn in widget.menus) {
      final entriMenu = semua.where((e) => e.menu.id == mn.id).toList();
      if (entriMenu.isEmpty) continue;
      hasil.add(entriMenu.firstWhere((e) => e.harga == mn.hargaTampil, orElse: () => entriMenu.first));
    }
    return hasil;
  }

  Widget _tabRingkasan(List<MarginMenu> semua) {
    final terhitung = semua.where((m) => m.status == StatusMargin.terhitung).toList();
    // Belum terhitung diringkas per menu (satu baris per
    // menu walau variannya banyak).
    final belum = <MarginMenu>[];
    for (final e in semua.where((m) => m.status != StatusMargin.terhitung)) {
      if (!belum.any((x) => x.menu.id == e.menu.id)) belum.add(e);
    }
    final wakil = _perwakilan(terhitung);
    final terjual = _terjual;
    final rataRata = wakil.isEmpty ? 0.0 : wakil.fold<double>(0, (a, m) => a + m.persen) / wakil.length;
    final jumlahTipis = wakil.where((m) => _kelas(m.persen) == KelasMargin.tipis).length;
    var omzet = 0;
    var hppTotal = 0;
    for (final m in wakil) {
      final q = terjual[m.menu.name] ?? 0;
      omzet += q * m.harga;
      hppTotal += q * m.hpp;
    }
    final laba = omzet - hppTotal;
    final persenLaba = omzet <= 0 ? 0.0 : laba / omzet * 100;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          child: Row(
            children: [
              Expanded(child: _kolomStat('Rata-rata margin', terhitung.isEmpty ? '—' : teksPersen(rataRata))),
              _pemisahStat(),
              Expanded(child: _kolomStat('Menu terhitung', '${wakil.length} dari ${widget.menus.length}')),
              _pemisahStat(),
              Expanded(child: _kolomStat('Margin tipis', '$jumlahTipis menu')),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        KartuHero(
          label: 'Laba kotor dari penjualan tercatat',
          nilai: rupiah(laba),
          keterangan: omzet <= 0
              ? 'Belum ada penjualan tercatat di cabang ini.'
              : 'Omzet ${rupiah(omzet)} · HPP ${rupiah(hppTotal)} · laba ${teksPersen(persenLaba)} dari omzet',
        ),
        if (omzet > 0) ...[
          const SizedBox(height: AppSpacing.md),
          _barKomposisi(hppTotal, laba, omzet),
        ],
        const SizedBox(height: AppSpacing.xl),
        const JudulSeksi(ikon: Ikon.bar_chart_outlined, teks: 'Grafik margin per menu'),
        const SizedBox(height: AppSpacing.xs),
        Text('Dari yang paling tipis ke paling tebal. Merah di bawah ${widget.batasTipis}%, kuning di bawah ${widget.batasCukup}%.', style: AppText.caption.copyWith(color: AppColors.muted)),
        const SizedBox(height: AppSpacing.md),
        if (terhitung.isEmpty)
          Text('Belum ada menu yang bisa dihitung — isi resep & harga beli bahan dulu.', style: AppText.body.copyWith(color: AppColors.muted))
        else
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
            child: Column(
              children: [
                for (var i = 0; i < terhitung.length; i++) ...[
                  if (i > 0) const SizedBox(height: AppSpacing.md),
                  _barMargin(terhitung[i]),
                ],
              ],
            ),
          ),
        if (wakil.length >= 2 && omzet > 0) ...[
          const SizedBox(height: AppSpacing.xl),
          const JudulSeksi(ikon: Ikon.sell_outlined, teks: 'Matriks Menu Engineering'),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Menu dikelompokkan dari margin & jumlah terjualnya. Laris = terjual di atas rata-rata (${teksStok(wakil.fold<double>(0, (a, m) => a + (terjual[m.menu.name] ?? 0)) / wakil.length)} porsi), margin tebal = di atas rata-rata margin (${teksPersen(rataRata)}).',
            style: AppText.caption.copyWith(color: AppColors.muted),
          ),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
            child: Column(
              children: [
                _grupEngineering('Andalan', 'Laris & margin tebal — pertahankan, jadikan andalan promosi', wakil.where((m) => _larisEng(m, terjual, wakil) && m.persen >= rataRata).toList(), terjual),
                const GarisTipis(),
                _grupEngineering('Laris Manis', 'Laris tapi margin tipis — naikkan harga pelan-pelan atau tekan HPP', wakil.where((m) => _larisEng(m, terjual, wakil) && m.persen < rataRata).toList(), terjual),
                const GarisTipis(),
                _grupEngineering('Potensial', 'Margin tebal tapi kurang laris — dorong promosi & penempatan', wakil.where((m) => !_larisEng(m, terjual, wakil) && m.persen >= rataRata).toList(), terjual),
                const GarisTipis(),
                _grupEngineering('Evaluasi', 'Kurang laris & margin tipis — pertimbangkan ganti resep, naikkan harga, atau hapus', wakil.where((m) => !_larisEng(m, terjual, wakil) && m.persen < rataRata).toList(), terjual),
              ],
            ),
          ),
        ],
        if (belum.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xl),
          Row(
            children: [
              const Expanded(child: JudulSeksi(ikon: Ikon.error_outline, teks: 'Belum bisa dihitung')),
              if (widget.onBukaResep != null)
                TextButton(
                  onPressed: widget.onBukaResep,
                  child: const Text('Halaman Resep'),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
            child: Column(
              children: [
                for (var i = 0; i < belum.length; i++) ...[
                  if (i > 0) const GarisTipis(),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(belum[i].menu.name, style: AppText.body.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink)),
                              Text(
                                belum[i].menu.bervarian ? 'Mulai ${rupiah(belum[i].menu.hargaTampil)}' : 'Harga ${rupiah(belum[i].menu.price)}',
                                style: AppText.caption.copyWith(color: AppColors.muted),
                              ),
                            ],
                          ),
                        ),
                        if (belum[i].status == StatusMargin.tanpaResep && (widget.onAturResep != null || widget.onAturResepVarian != null))
                          TextButton(
                            onPressed: () {
                              final e = belum[i];
                              final v = e.varian;
                              if (v != null && widget.onAturResepVarian != null) {
                                widget.onAturResepVarian!(e.menu, v);
                              } else if (widget.onAturResep != null) {
                                widget.onAturResep!(e.menu);
                              }
                            },
                            child: const Text('Atur Resep'),
                          )
                        else
                          StatusChip(
                            label: belum[i].status == StatusMargin.tanpaResep ? 'Belum ada resep' : 'Harga bahan belum diisi',
                            color: belum[i].status == StatusMargin.tanpaResep ? AppColors.muted : AppColors.warning,
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        Text(
          'Catatan: HPP dihitung dari resep × harga beli bahan SAAT INI. Laba kotor memakai jumlah terjual semua waktu di cabang ini, dihargai dengan harga & HPP saat ini.',
          style: AppText.caption.copyWith(color: AppColors.muted),
        ),
      ],
    );
  }

  /// Menu engineering (v0.30.0): "laris" = jumlah terjual
  /// di atas rata-rata menu yang terhitung.
  bool _larisEng(MarginMenu m, Map<String, int> terjual, List<MarginMenu> terhitung) {
    if (terhitung.isEmpty) return false;
    final rata = terhitung.fold<double>(0, (a, x) => a + (terjual[x.menu.name] ?? 0)) / terhitung.length;
    return rata > 0 && (terjual[m.menu.name] ?? 0) >= rata;
  }

  Widget _grupEngineering(String judul, String keterangan, List<MarginMenu> daftar, Map<String, int> terjual) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(judul, style: AppText.body.copyWith(fontWeight: FontWeight.w700))),
              Text('${daftar.length} menu', style: AppText.small.copyWith(color: AppColors.muted)),
            ],
          ),
          Text(keterangan, style: AppText.caption.copyWith(color: AppColors.muted)),
          const SizedBox(height: AppSpacing.xs),
          if (daftar.isEmpty)
            Text('Tidak ada menu di kelompok ini.', style: AppText.small.copyWith(color: AppColors.muted))
          else
            for (final m in daftar)
              Text('• ${m.menu.name} — margin ${teksPersen(m.persen)} · terjual ${terjual[m.menu.name] ?? 0}', style: AppText.small),
        ],
      ),
    );
  }

  Widget _kolomStat(String label, String nilai) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(nilai, style: AppText.pageTitle.copyWith(fontSize: 17)),
        const SizedBox(height: 2),
        Text(label, style: AppText.caption.copyWith(color: AppColors.muted)),
      ],
    );
  }

  Widget _pemisahStat() => Container(width: 1, height: 36, color: AppColors.border);

  Widget _barKomposisi(int hpp, int laba, int omzet) {
    final fracHpp = (hpp / omzet).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          child: Row(
            children: [
              Expanded(flex: (fracHpp * 1000).round(), child: Container(height: 12, color: AppColors.warning)),
              Expanded(flex: ((1 - fracHpp) * 1000).round(), child: Container(height: 12, color: AppColors.accent)),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            _titikLegenda(AppColors.warning, 'HPP ${rupiah(hpp)}'),
            const SizedBox(width: AppSpacing.lg),
            _titikLegenda(AppColors.accent, 'Laba kotor ${rupiah(laba)}'),
          ],
        ),
      ],
    );
  }

  Widget _titikLegenda(Color warna, String teks) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: warna, shape: BoxShape.circle)),
        const SizedBox(width: AppSpacing.xs),
        Text(teks, style: AppText.caption.copyWith(color: AppColors.muted)),
      ],
    );
  }

  Widget _barMargin(MarginMenu m) {
    final warna = _warnaKelas(_kelas(m.persen));
    return Row(
      children: [
        SizedBox(
          width: 104,
          child: Text(m.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.small.copyWith(color: AppColors.ink)),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: Container(
              height: 10,
              color: AppColors.track,
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: (m.persen / 100).clamp(0.0, 1.0),
                child: Container(color: warna),
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        SizedBox(
          width: 46,
          child: Text(teksPersen(m.persen), textAlign: TextAlign.right, style: AppText.small.copyWith(fontWeight: FontWeight.w700, color: warna)),
        ),
      ],
    );
  }

  // ---------- TAB PER MENU ----------
  Widget _tabPerMenu(List<MarginMenu> semua) {
    final terjual = _terjual;
    final jumlahBelumResep = semua.where((m) => m.status == StatusMargin.tanpaResep).length;
    final daftar = _saringBelumResep ? semua.where((m) => m.status == StatusMargin.tanpaResep).toList() : [...semua];
    switch (_urut) {
      case 'tebal':
        daftar.sort((a, b) {
          final ah = a.status == StatusMargin.terhitung;
          final bh = b.status == StatusMargin.terhitung;
          if (ah && bh) return b.persen.compareTo(a.persen);
          if (ah) return -1;
          if (bh) return 1;
          return a.menu.name.compareTo(b.menu.name);
        });
      case 'nama':
        daftar.sort((a, b) => a.label.compareTo(b.label));
      case 'laris':
        daftar.sort((a, b) => (terjual[b.menu.name] ?? 0).compareTo(terjual[a.menu.name] ?? 0));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilterChipRow(
          children: [
            AppChip(label: 'Paling Tipis', selected: _urut == 'tipis', onSelected: (_) => setState(() => _urut = 'tipis')),
            AppChip(label: 'Paling Tebal', selected: _urut == 'tebal', onSelected: (_) => setState(() => _urut = 'tebal')),
            AppChip(label: 'Paling Laris', selected: _urut == 'laris', onSelected: (_) => setState(() => _urut = 'laris')),
            AppChip(label: 'Nama', selected: _urut == 'nama', onSelected: (_) => setState(() => _urut = 'nama')),
            AppChip(label: 'Belum Ada Resep ($jumlahBelumResep)', selected: _saringBelumResep, onSelected: (_) => setState(() => _saringBelumResep = !_saringBelumResep)),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        if (daftar.isEmpty)
          Text(
            _saringBelumResep ? 'Semua menu sudah punya resep.' : 'Belum ada menu.',
            style: AppText.body.copyWith(color: AppColors.muted),
          )
        else
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
          child: Column(
            children: [
              for (var i = 0; i < daftar.length; i++) ...[
                if (i > 0) const GarisTipis(),
                InkWell(
                  onTap: () => _bukaDetail(daftar[i]),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(color: daftar[i].menu.color, borderRadius: BorderRadius.circular(AppRadius.sm)),
                          child: Icon(daftar[i].menu.icon, color: Colors.white, size: 20),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(daftar[i].label, style: AppText.body.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink)),
                              Text(
                                daftar[i].status == StatusMargin.terhitung
                                    ? 'Harga ${rupiah(daftar[i].harga)} · HPP ${rupiah(daftar[i].hpp)} · untung ${rupiah(daftar[i].untung)} · terjual ${terjual[daftar[i].menu.name] ?? 0}'
                                    : 'Harga ${rupiah(daftar[i].harga)} · terjual ${terjual[daftar[i].menu.name] ?? 0}',
                                style: AppText.caption.copyWith(color: AppColors.muted),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        if (daftar[i].status == StatusMargin.terhitung)
                          StatusChip(label: '${teksPersen(daftar[i].persen)} · ${_labelKelas(_kelas(daftar[i].persen))}', color: _warnaKelas(_kelas(daftar[i].persen)))
                        else
                          StatusChip(
                            label: daftar[i].status == StatusMargin.tanpaResep ? 'Belum ada resep' : 'Harga bahan belum diisi',
                            color: daftar[i].status == StatusMargin.tanpaResep ? AppColors.muted : AppColors.warning,
                          ),
                        Icon(Ikon.chevron_right, size: 18, color: AppColors.muted),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text('Ketuk menu untuk melihat rincian bahannya dan mencoba harga baru.', style: AppText.caption.copyWith(color: AppColors.muted)),
      ],
    );
  }

  void _bukaDetail(MarginMenu m) {
    showDetailMarginSheet(
      context,
      margin: m,
      menus: widget.menus,
      ingredients: widget.ingredients,
      targetMargin: widget.targetMargin,
      batasTipis: widget.batasTipis,
      batasCukup: widget.batasCukup,
      onUbahHarga: widget.onUbahHarga,
      onAturResep: widget.onAturResep,
      onIsiHargaBahan: widget.onIsiHargaBahan,
      onSimpanBiaya: widget.onSimpanBiaya,
      onUbahHargaOjol: widget.onUbahHargaOjol,
      onAturResepVarian: widget.onAturResepVarian,
      onUbahHargaVarian: widget.onUbahHargaVarian,
      onSimpanBiayaVarian: widget.onSimpanBiayaVarian,
      onUbahHargaOjolVarian: widget.onUbahHargaOjolVarian,
    );
  }

  // ---------- TAB SIMULASI ----------
  Widget _tabSimulasi(List<MarginMenu> terhitung) {
    final hasil = simulasiMargin(
      menus: widget.menus,
      ingredients: widget.ingredients,
      persenHarga: _simHarga.round(),
      persenBahan: _simBahan.round(),
      batasTipis: widget.batasTipis,
    );
    final rataSekarang = terhitung.isEmpty ? 0.0 : terhitung.fold<double>(0, (a, m) => a + m.persen) / terhitung.length;
    final tipisSekarang = terhitung.where((m) => m.persen < widget.batasTipis).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Geser untuk mencoba: apa yang terjadi kalau harga jual atau harga bahan berubah? Simulasi TIDAK mengubah data apa pun.',
          style: AppText.body.copyWith(color: AppColors.muted),
        ),
        const SizedBox(height: AppSpacing.lg),
        _geserSimulasi(
          label: 'Harga jual',
          nilai: _simHarga,
          onChanged: (v) => setState(() => _simHarga = v),
        ),
        _geserSimulasi(
          label: 'Harga bahan',
          nilai: _simBahan,
          onChanged: (v) => setState(() => _simBahan = v),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: (_simHarga == 0 && _simBahan == 0) ? null : () => setState(() {
              _simHarga = 0;
              _simBahan = 0;
            }),
            child: const Text('Atur Ulang'),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          child: Row(
            children: [
              Expanded(child: _kolomStat('Rata-rata margin', '${teksPersen(rataSekarang)} → ${teksPersen(hasil.rataRataPersen)}')),
              _pemisahStat(),
              Expanded(child: _kolomStat('Menu margin tipis', '$tipisSekarang → ${hasil.jumlahTipis} menu')),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        const JudulSeksi(ikon: Ikon.calculate_outlined, teks: 'Hasil per menu'),
        const SizedBox(height: AppSpacing.md),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
          child: Column(
            children: [
              for (var i = 0; i < hasil.perMenu.length; i++) ...[
                if (i > 0) const GarisTipis(),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(hasil.perMenu[i].label, style: AppText.body.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink)),
                            Text(
                              'Harga ${rupiah(hasil.perMenu[i].hargaBaru)} · HPP ${rupiah(hasil.perMenu[i].hppBaru)}',
                              style: AppText.caption.copyWith(color: AppColors.muted),
                            ),
                          ],
                        ),
                      ),
                      if (hasil.perMenu[i].persenBaru == null)
                        StatusChip(label: 'Belum terhitung', color: AppColors.muted)
                      else
                        StatusChip(
                          label: teksPersen(hasil.perMenu[i].persenBaru!),
                          color: _warnaKelas(_kelas(hasil.perMenu[i].persenBaru!)),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _geserSimulasi({required String label, required double nilai, required ValueChanged<double> onChanged}) {
    final teks = nilai == 0 ? 'tetap' : (nilai > 0 ? '+${nilai.round()}%' : '${nilai.round()}%');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: AppText.body.copyWith(fontWeight: FontWeight.w600, color: AppColors.ink))),
            StatusChip(label: teks, color: nilai == 0 ? AppColors.muted : AppColors.accentDark),
          ],
        ),
        Slider(
          value: nilai,
          min: -50,
          max: 100,
          divisions: 30,
          activeColor: AppColors.accent,
          onChanged: onChanged,
        ),
      ],
    );
  }

  // ---------- TAB PENGATURAN ----------
  Widget _tabPengaturan() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Ambang ini menentukan warna & sebutan margin di semua tempat: di bawah batas tipis = Tipis (merah), di bawah batas cukup = Cukup (kuning), di atasnya = Tebal (hijau). Target margin dipakai tombol harga saran di rincian menu.',
          style: AppText.body.copyWith(color: AppColors.muted),
        ),
        const SizedBox(height: AppSpacing.lg),
        const FormLabel('Batas margin tipis (%)'),
        TextField(
          controller: _tipisCtrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(hintText: '50'),
        ),
        const SizedBox(height: AppSpacing.lg),
        const FormLabel('Batas margin cukup (%)'),
        TextField(
          controller: _cukupCtrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(hintText: '65'),
        ),
        const SizedBox(height: AppSpacing.lg),
        const FormLabel('Target margin untuk saran harga (%)'),
        TextField(
          controller: _targetCtrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(hintText: '65'),
        ),
        if (_galatAtur != null) ...[
          const SizedBox(height: AppSpacing.md),
          Text(_galatAtur!, style: AppText.small.copyWith(color: AppColors.danger)),
        ],
        const SizedBox(height: AppSpacing.xl),
        PrimaryButton(
          label: 'Simpan Pengaturan',
          onPressed: () {
            final tipis = int.tryParse(_tipisCtrl.text.trim());
            final cukup = int.tryParse(_cukupCtrl.text.trim());
            final target = int.tryParse(_targetCtrl.text.trim());
            if (tipis == null || cukup == null || target == null) {
              setState(() => _galatAtur = 'Isi ketiganya dengan angka.');
              return;
            }
            if (tipis < 1 || cukup <= tipis || cukup >= 100) {
              setState(() => _galatAtur = 'Batas cukup harus lebih besar dari batas tipis, dan keduanya di bawah 100.');
              return;
            }
            if (target < 1 || target > 90) {
              setState(() => _galatAtur = 'Target margin harus antara 1 dan 90.');
              return;
            }
            setState(() => _galatAtur = null);
            widget.onSimpanPengaturan(tipis, cukup, target);
            tampilToast(context, 'Pengaturan margin disimpan.', icon: Ikon.check_circle_outline);
          },
        ),
      ],
    );
  }
}

/// Lembar rincian satu menu: rincian bahan pembentuk HPP,
/// margin saat ini, dan simulasi harga per menu lengkap
/// dengan harga saran menurut target margin. Menyimpan
/// harga baru memanggil [onUbahHarga].
void showDetailMarginSheet(
  BuildContext context, {
  required MarginMenu margin,
  required List<MenuItem> menus,
  required List<Ingredient> ingredients,
  required int targetMargin,
  required int batasTipis,
  required int batasCukup,
  required void Function(MenuItem menu, int hargaBaru) onUbahHarga,
  void Function(MenuItem menu)? onAturResep,
  void Function(Ingredient bahan, int hargaBaru)? onIsiHargaBahan,
  void Function(MenuItem menu, int kemasanDineIn, int kemasanTakeAway, double persenWaste)? onSimpanBiaya,
  void Function(MenuItem menu, int hargaOjol)? onUbahHargaOjol,
  void Function(MenuItem menu, VarianMenu varian)? onAturResepVarian,
  void Function(MenuItem menu, VarianMenu varian, int hargaBaru)? onUbahHargaVarian,
  void Function(MenuItem menu, VarianMenu varian, int kemasanDineIn, int kemasanTakeAway, double persenWaste)? onSimpanBiayaVarian,
  void Function(MenuItem menu, VarianMenu varian, int hargaOjol)? onUbahHargaOjolVarian,
}) {
  final menu = margin.menu;
  // Entri varian (v0.40.0): SEMUA angka & simpan di lembar
  // ini milik VARIAN itu — harga, resep, kemasan, waste,
  // harga ojol — bukan tingkat menu.
  final varian = margin.varian;
  final isVarian = varian != null;
  final hargaCtrl = TextEditingController(text: ThousandsFormatter.format(margin.harga));
  // Kemasan & penyusutan (v0.30.0) + simulasi ojol: pengendali
  // hidup selama lembar, dibuang saat lembar ditutup.
  final kemasanDICtrl = TextEditingController(text: (varian?.biayaKemasanDineIn ?? menu.biayaKemasanDineIn) == 0 ? '' : ThousandsFormatter.format(varian?.biayaKemasanDineIn ?? menu.biayaKemasanDineIn));
  final kemasanTACtrl = TextEditingController(text: (varian?.biayaKemasanTakeAway ?? menu.biayaKemasanTakeAway) == 0 ? '' : ThousandsFormatter.format(varian?.biayaKemasanTakeAway ?? menu.biayaKemasanTakeAway));
  final wasteCtrl = TextEditingController(text: (varian?.persenWaste ?? menu.persenWaste) == 0 ? '' : teksStok(varian?.persenWaste ?? menu.persenWaste));
  final komisiCtrl = TextEditingController(text: '20');
  final feeOjolCtrl = TextEditingController(text: '1.000');
  var simOjol = false;
  showAppSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetCtx) => StatefulBuilder(
      builder: (ctx, setSheet) {
        // Hitung ULANG dari daftar terbaru setiap lembar
        // dibangun lagi (v0.28.2): sesudah harga bahan diisi
        // dari lembar ini juga, HPP & margin langsung terbaca
        // tanpa menutup lembar.
        final marginNow = hitungMarginMenu(menus: menus, ingredients: ingredients).firstWhere((m) => m.menu.id == menu.id && m.varian?.id == varian?.id, orElse: () => margin);
        final terhitungNow = marginNow.status == StatusMargin.terhitung;
        final kebutuhanNow = kebutuhanBahan(menu, menus, ingredients: ingredients, namaVarian: varian?.nama);
        final bahanByIdNow = {for (final b in ingredients) b.id: b};
        final hargaBaru = int.tryParse(hargaCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? marginNow.harga;
        final persenBaru = (terhitungNow && hargaBaru > 0) ? (hargaBaru - marginNow.hpp) / hargaBaru * 100 : null;
        final saran = hargaUntukMargin(marginNow.hpp, targetMargin);
        final rincianNow = rincianHppMenu(menu, menus, ingredients, namaVarian: varian?.nama);
        // Buka editor resep yang BENAR: resep varian untuk
        // entri varian, resep menu untuk entri biasa.
        void bukaEditorResep() {
          Navigator.of(ctx).pop();
          final v = varian;
          if (v != null && onAturResepVarian != null) {
            onAturResepVarian(menu, v);
          } else if (onAturResep != null) {
            onAturResep(menu);
          }
        }
        // Simulasi ojol (v0.30.0): dari harga coba di atas —
        // diterima bersih sesudah komisi & biaya tetap, margin
        // bersihnya, dan harga saran agar margin target aman.
        final komisiOjol = double.tryParse(komisiCtrl.text.replaceAll(',', '.')) ?? 20;
        final feeOjol = int.tryParse(feeOjolCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
        final diterimaOjol = hargaBaru * (1 - komisiOjol / 100) - feeOjol;
        final marginOjol = hargaBaru > 0 ? (diterimaOjol - marginNow.hpp) / hargaBaru * 100 : 0.0;
        final sisaOjol = 1 - komisiOjol / 100 - targetMargin / 100;
        final saranOjol = (terhitungNow && sisaOjol > 0) ? (((marginNow.hpp + feeOjol) / sisaOjol) / 500).ceil() * 500 : 0;
        // Catatan rincian bahan dalam SATUAN RESEP (v0.30.0):
        // "18 gram × Rp100.000/kg", bukan "0,018 kg".
        String catatanBahan(MapEntry<String, double> e) {
          final b = bahanByIdNow[e.key];
          if (b == null) return '${teksStok(e.value)} × ${rupiah(0)}';
          final f = faktorResepKeStok(b);
          final q = f > 0 ? e.value / f : e.value;
          return '${teksStok(q)} ${b.satuanResep} × ${rupiah(b.costPerUnit)}/${b.unit}';
        }
        return FormSheet(
          title: margin.label,
          showClose: true,
          saveLabel: 'Simpan Harga',
          onSave: () async {
            if (terhitungNow && hargaBaru > 0 && hargaBaru != marginNow.harga) {
              // Konfirmasi dulu (v0.30.0): harga jual beneran
              // berubah — cegah ketuk tidak sengaja.
              final yakin = await showDialog<bool>(
                context: ctx,
                builder: (dctx) => AlertDialog(
                  title: const Text('Simpan Harga Baru?'),
                  content: Text('Ubah harga jual ${marginNow.label} dari ${rupiah(marginNow.harga)} menjadi ${rupiah(hargaBaru)}?'),
                  actions: [
                    TextButton(onPressed: () => Navigator.of(dctx).pop(false), child: const Text('Batal')),
                    FilledButton(onPressed: () => Navigator.of(dctx).pop(true), child: const Text('Ubah Harga')),
                  ],
                ),
              );
              if (yakin != true) return;
              final v = varian;
              if (v != null && onUbahHargaVarian != null) {
                onUbahHargaVarian(menu, v, hargaBaru);
              } else {
                onUbahHarga(menu, hargaBaru);
              }
            }
            if (ctx.mounted) Navigator.of(ctx).pop();
          },
          children: [
            BarisNilai(label: 'Harga jual sekarang', nilai: rupiah(marginNow.harga)),
            BarisNilai(label: 'HPP per porsi', nilai: terhitungNow ? rupiah(marginNow.hpp) : '—'),
            BarisNilai(
              label: 'Untung per porsi',
              nilai: terhitungNow ? rupiah(marginNow.untung) : '—',
              tebal: true,
              warnaNilai: terhitungNow ? _warnaKelasTeks(kelasMargin(marginNow.persen, batasTipis: batasTipis, batasCukup: batasCukup)) : null,
            ),
            BarisNilai(label: 'Margin sekarang', nilai: terhitungNow ? teksPersen(marginNow.persen) : 'Belum bisa dihitung'),
            const SizedBox(height: AppSpacing.lg),
            const FormLabel('Rincian bahan'),
            if (!terhitungNow) ...[
              Text(
                marginNow.status == StatusMargin.tanpaResep
                    ? 'Menu ini belum punya resep — jadi HPP & marginnya belum bisa dihitung. Isi resepnya lewat tombol di bawah.'
                    : 'Resepnya ada, tapi ada harga beli bahan yang belum diisi. Isi langsung di bawah ini — HPP langsung terhitung, tidak perlu ke Stok Bahan.',
                style: AppText.body.copyWith(color: AppColors.muted),
              ),
              if (marginNow.status == StatusMargin.tanpaResep && (onAturResep != null || (isVarian && onAturResepVarian != null))) ...[
                const SizedBox(height: AppSpacing.lg),
                PrimaryButton(
                  label: 'Atur Resep',
                  icon: Ikon.restaurant_menu_outlined,
                  onPressed: bukaEditorResep,
                ),
              ],
              if (marginNow.status == StatusMargin.hargaBahanKosong) ...[
                const SizedBox(height: AppSpacing.md),
                for (final e in kebutuhanNow.entries)
                  if ((bahanByIdNow[e.key]?.costPerUnit ?? 0) <= 0)
                    Row(
                      children: [
                        Expanded(
                          child: Text('${bahanByIdNow[e.key]?.name ?? 'Bahan'} — harga belum diisi', style: AppText.body),
                        ),
                        if (onIsiHargaBahan != null)
                          TextButton(
                            onPressed: () async {
                              final bahan = bahanByIdNow[e.key];
                              if (bahan == null) return;
                              await _mintaHargaBahan(ctx, bahan, onIsiHargaBahan);
                              setSheet(() {});
                            },
                            child: const Text('Isi Harga'),
                          ),
                      ],
                    ),
                if (onAturResep != null || (isVarian && onAturResepVarian != null))
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: bukaEditorResep,
                      child: const Text('Ubah Resep'),
                    ),
                  ),
              ],
            ]
            else ...[
              for (final e in kebutuhanNow.entries)
                BarisNilai(
                  label: bahanByIdNow[e.key]?.name ?? 'Bahan',
                  catatan: catatanBahan(e),
                  nilai: rupiah((e.value * (bahanByIdNow[e.key]?.costPerUnit ?? 0)).round()),
                ),
              if (rincianNow.susut > 0 || rincianNow.kemasanUtama > 0) ...[
                BarisNilai(label: 'Subtotal bahan', nilai: rupiah(rincianNow.bahan)),
                if (rincianNow.susut > 0) BarisNilai(label: 'Penyusutan bahan (${teksStok(varian?.persenWaste ?? menu.persenWaste)}%)', nilai: rupiah(rincianNow.susut)),
                if (rincianNow.kemasanDineIn > 0) BarisNilai(label: 'Kemasan dine-in', nilai: rupiah(rincianNow.kemasanDineIn)),
                if (rincianNow.kemasanTakeAway > 0) BarisNilai(label: 'Kemasan take-away', nilai: rupiah(rincianNow.kemasanTakeAway)),
                if (rincianNow.kemasanTakeAway > 0 && rincianNow.kemasanDineIn > 0)
                  Text('HPP per porsi di atas memakai kemasan take-away. Dengan dine-in, HPP-nya ${rupiah(rincianNow.hppDineIn)}.', style: AppText.caption.copyWith(color: AppColors.muted)),
              ],
              if (!isVarian && menu.bundle.isNotEmpty)
                Text('Menu paket: HPP dihitung dari bahan komponen-komponennya.', style: AppText.caption.copyWith(color: AppColors.muted)),
              if (onAturResep != null || (isVarian && onAturResepVarian != null))
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: bukaEditorResep,
                    child: const Text('Ubah Resep'),
                  ),
                ),
              if (onSimpanBiaya != null || (isVarian && onSimpanBiayaVarian != null)) ...[
                const SizedBox(height: AppSpacing.lg),
                const FormLabel('Kemasan & penyusutan per porsi'),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Dine-in (Rp)', style: AppText.small.copyWith(color: AppColors.muted)),
                          const SizedBox(height: AppSpacing.xs),
                          TextField(
                            controller: kemasanDICtrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: [ThousandsFormatter()],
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
                          Text('Take-away (Rp)', style: AppText.small.copyWith(color: AppColors.muted)),
                          const SizedBox(height: AppSpacing.xs),
                          TextField(
                            controller: kemasanTACtrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: [ThousandsFormatter()],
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
                          Text('Waste (%)', style: AppText.small.copyWith(color: AppColors.muted)),
                          const SizedBox(height: AppSpacing.xs),
                          TextField(
                            controller: wasteCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(hintText: '0'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Kemasan: cup, lid, sedotan, plastik. Waste: bahan tumpah/rusak, umumnya 0–5% dari biaya bahan.',
                        style: AppText.caption.copyWith(color: AppColors.muted),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        final di = int.tryParse(kemasanDICtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
                        final ta = int.tryParse(kemasanTACtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
                        final w = double.tryParse(wasteCtrl.text.trim().replaceAll(',', '.')) ?? 0;
                        final v = varian;
                        if (v != null && onSimpanBiayaVarian != null) {
                          onSimpanBiayaVarian(menu, v, di, ta, w.clamp(0, 100).toDouble());
                        } else if (onSimpanBiaya != null) {
                          onSimpanBiaya(menu, di, ta, w.clamp(0, 100).toDouble());
                        }
                        setSheet(() {});
                      },
                      child: const Text('Simpan Kemasan'),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              const FormLabel('Coba harga baru'),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextField(
                      controller: hargaCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [ThousandsFormatter()],
                      decoration: const InputDecoration(prefixText: 'Rp '),
                      onChanged: (_) => setSheet(() {}),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      hargaCtrl.text = ThousandsFormatter.format(marginNow.harga);
                      setSheet(() {});
                    },
                    child: const Text('Reset'),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              if (persenBaru != null)
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Margin pada harga ini: ${teksPersen(persenBaru)} (${persenBaru < batasTipis ? 'Tipis' : (persenBaru < batasCukup ? 'Cukup' : 'Tebal')})',
                        style: AppText.body.copyWith(
                          fontWeight: FontWeight.w700,
                          color: _warnaKelasTeks(kelasMargin(persenBaru, batasTipis: batasTipis, batasCukup: batasCukup)),
                        ),
                      ),
                    ),
                  ],
                ),
              if (saran > 0) ...[
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: Text('Harga saran untuk margin $targetMargin%: ${rupiah(saran)}', style: AppText.small.copyWith(color: AppColors.muted)),
                    ),
                    TextButton(
                      onPressed: () {
                        hargaCtrl.text = ThousandsFormatter.format(saran);
                        setSheet(() {});
                      },
                      child: const Text('Pakai'),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              Row(
                children: [
                  Expanded(child: Text('Simulasi Harga Ojol', style: AppText.body.copyWith(fontWeight: FontWeight.w700))),
                  Switch(value: simOjol, onChanged: (v) => setSheet(() => simOjol = v)),
                ],
              ),
              if (simOjol) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Komisi aplikasi (%)', style: AppText.small.copyWith(color: AppColors.muted)),
                          const SizedBox(height: AppSpacing.xs),
                          TextField(
                            controller: komisiCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(hintText: '20'),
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
                          Text('Biaya tetap (Rp)', style: AppText.small.copyWith(color: AppColors.muted)),
                          const SizedBox(height: AppSpacing.xs),
                          TextField(
                            controller: feeOjolCtrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: [ThousandsFormatter()],
                            decoration: const InputDecoration(hintText: '0'),
                            onChanged: (_) => setSheet(() {}),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                BarisNilai(label: 'Diterima bersih dari harga coba', nilai: rupiah(diterimaOjol.round())),
                BarisNilai(
                  label: 'Margin bersih ojol',
                  nilai: teksPersen(marginOjol),
                  tebal: true,
                  warnaNilai: _warnaKelasTeks(kelasMargin(marginOjol, batasTipis: batasTipis, batasCukup: batasCukup)),
                ),
                if (saranOjol > 0)
                  Row(
                    children: [
                      Expanded(
                        child: Text('Harga ojol saran agar margin $targetMargin% aman: ${rupiah(saranOjol)}', style: AppText.small.copyWith(color: AppColors.muted)),
                      ),
                      if (onUbahHargaOjol != null || (isVarian && onUbahHargaOjolVarian != null))
                        TextButton(
                          onPressed: () {
                            final v = varian;
                            if (v != null && onUbahHargaOjolVarian != null) {
                              onUbahHargaOjolVarian(menu, v, saranOjol);
                            } else if (onUbahHargaOjol != null) {
                              onUbahHargaOjol(menu, saranOjol);
                            }
                            setSheet(() {});
                          },
                          child: const Text('Pakai Harga Ojol'),
                        ),
                    ],
                  ),
                if ((varian?.hargaOjol ?? menu.priceOjol) > 0)
                  Text('Harga ojol tersimpan sekarang: ${rupiah(varian?.hargaOjol ?? menu.priceOjol)}', style: AppText.caption.copyWith(color: AppColors.muted)),
                const SizedBox(height: AppSpacing.sm),
              ],
              Text('Tombol Simpan Harga di bawah mengganti harga jual menu ini beneran.', style: AppText.caption.copyWith(color: AppColors.muted)),
            ],
          ],
        );
      },
    ),
  ).whenComplete(() => disposeControllersLater([hargaCtrl, kemasanDICtrl, kemasanTACtrl, wasteCtrl, komisiCtrl, feeOjolCtrl]));
}

/// Minta harga beli satu bahan lewat dialog kecil —
/// dipakai tombol Isi Harga di lembar rincian margin
/// (v0.28.2). Harga tersimpan memanggil [onIsi]; lembar di
/// belakangnya menghitung ulang sendiri.
Future<void> _mintaHargaBahan(BuildContext context, Ingredient bahan, void Function(Ingredient bahan, int hargaBaru) onIsi) async {
  final ctrl = TextEditingController();
  final harga = await showDialog<int>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Harga beli ${bahan.name}'),
      content: TextField(
        controller: ctrl,
        keyboardType: TextInputType.number,
        inputFormatters: [ThousandsFormatter()],
        autofocus: true,
        decoration: InputDecoration(prefixText: 'Rp ', hintText: 'per ${bahan.unit}'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Batal')),
        FilledButton(
          onPressed: () {
            final v = int.tryParse(ctrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
            Navigator.of(ctx).pop(v > 0 ? v : null);
          },
          child: const Text('Simpan'),
        ),
      ],
    ),
  );
  // Buang pengendali SESUDAH dialog tutup (pola yang sama
  // seperti lembar lain) — membuangnya saat dialog dibuat
  // membuat kolomnya rusak 500 mdtk kemudian.
  disposeControllersLater([ctrl]);
  if (harga != null && harga > 0) onIsi(bahan, harga);
}

Color _warnaKelasTeks(KelasMargin k) => switch (k) {
      KelasMargin.tipis => AppColors.danger,
      KelasMargin.cukup => AppColors.warning,
      KelasMargin.tebal => AppColors.accentDark,
    };
