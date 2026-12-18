import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../ikon.dart';
import '../theme.dart';
import '../widgets.dart';

/// Halaman Warna Tema (v0.51.0, permintaan Adnan): atur warna
/// aplikasi per komponen, terpisah mode terang/gelap, dengan
/// pratinjau langsung dan tema siap pakai. Tiap perubahan
/// langsung diteruskan ke shell lewat [onChanged] — seluruh
/// aplikasi berubah saat itu juga, tanpa restart dan tanpa
/// tombol simpan. Warna tersimpan per perangkat (tidak ikut
/// sinkron, sama seperti mode terang/gelap).
class WarnaTemaScreen extends StatefulWidget {
  const WarnaTemaScreen({
    super.key,
    required this.warnaTema,
    required this.gelapEfektif,
    required this.onChanged,
  });

  /// Peta warna saat halaman dibuka: mode → komponen → ARGB.
  final Map<String, Map<String, int>> warnaTema;

  /// Mode efektif aplikasi sekarang; set yang diedit mulai dari sini.
  final bool gelapEfektif;

  final ValueChanged<Map<String, Map<String, int>>> onChanged;

  @override
  State<WarnaTemaScreen> createState() => _WarnaTemaScreenState();
}

class _WarnaTemaScreenState extends State<WarnaTemaScreen> {
  late Map<String, Map<String, int>> _peta;
  late bool _editGelap;

  @override
  void initState() {
    super.initState();
    _peta = _salin(widget.warnaTema);
    _editGelap = widget.gelapEfektif;
  }

  static Map<String, Map<String, int>> _salin(Map<String, Map<String, int>> m) => {
        'terang': Map.of(m['terang'] ?? const {}),
        'gelap': Map.of(m['gelap'] ?? const {}),
      };

  String get _modeEdit => _editGelap ? 'gelap' : 'terang';

  Color _warna(String kunci) => warnaKomponenTema(kunci, gelap: _editGelap, override: _peta);

  void _terapkan(Map<String, Map<String, int>> baru) {
    setState(() => _peta = baru);
    widget.onChanged(_salin(baru));
  }

  void _pilihKomponen(KomponenWarnaTema komponen, Color warna) {
    final baru = _salin(_peta);
    baru[_modeEdit]![komponen.kunci] = warna.toARGB32();
    _terapkan(baru);
  }

  void _bawaanKomponen(KomponenWarnaTema komponen) {
    final baru = _salin(_peta);
    baru[_modeEdit]!.remove(komponen.kunci);
    _terapkan(baru);
  }

  void _bukaPemilih(KomponenWarnaTema komponen) {
    showAppSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _PemilihWarnaSheet(
        komponen: komponen,
        warnaAwal: _warna(komponen.kunci),
        adaKustom: _peta[_modeEdit]!.containsKey(komponen.kunci),
        onPilih: (w) => _pilihKomponen(komponen, w),
        onBawaan: () => _bawaanKomponen(komponen),
      ),
    );
  }

  KomponenWarnaTema _komponen(String kunci) => komponenWarnaTema.firstWhere((k) => k.kunci == kunci);

  /// Rasio kontras WCAG dua warna (1 = sama persis).
  static double _kontras(Color a, Color b) {
    double terang(Color c) {
      double kanal(double v) => v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
      return 0.2126 * kanal(c.r) + 0.7152 * kanal(c.g) + 0.0722 * kanal(c.b);
    }

    final la = terang(a);
    final lb = terang(b);
    final (hi, lo) = la >= lb ? (la, lb) : (lb, la);
    return (hi + 0.05) / (lo + 0.05);
  }

  bool get _teksSulitDibaca => _kontras(_warna('ink'), _warna('bg')) < 3 || _kontras(_warna('ink'), _warna('card')) < 3;

  Future<void> _aturUlang() async {
    final yakin = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Atur Ulang Warna Tema?'),
        content: const Text(
          'Semua warna kustom di mode terang DAN mode gelap dihapus, kembali ke warna bawaan aplikasi.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Atur Ulang')),
        ],
      ),
    );
    if (yakin != true || !mounted) return;
    _terapkan({'terang': {}, 'gelap': {}});
    tampilToast(context, 'Warna tema kembali ke bawaan');
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context); // ikut dibangun ulang saat warna berubah
    final namaPreset = namaPresetWarnaTema(_peta);
    return Scaffold(
      appBar: AppBar(title: const Text('Warna Tema')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, paddingBawahAman(context)),
        children: [
          _pratinjau(),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Ketuk bagian pratinjau untuk mengubah warnanya. Semua perubahan langsung berlaku di seluruh aplikasi.',
            style: AppText.caption.copyWith(color: AppColors.muted),
          ),
          if (_editGelap != widget.gelapEfektif) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Kamu sedang mengedit mode ${_editGelap ? 'gelap' : 'terang'} — tampilan aplikasi berubah saat mode itu aktif.',
              style: AppText.caption.copyWith(color: AppColors.warning, fontWeight: FontWeight.w600),
            ),
          ],
          const SizedBox(height: AppSpacing.xl),
          const SectionTitle('Tema Siap Pakai'),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            height: 92,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: presetWarnaTema.length,
              separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.md),
              itemBuilder: (context, i) {
                final preset = presetWarnaTema[i];
                final terpilih = namaPreset == preset.nama;
                Color titik(String kunci) => warnaKomponenTema(kunci, gelap: false, override: preset.peta);
                return InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  onTap: () => _terapkan(preset.peta),
                  child: Container(
                    width: 104,
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.card,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(
                        color: terpilih ? AppColors.accent : AppColors.border,
                        width: terpilih ? 2 : 1,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            for (final kunci in const ['accent', 'accentSoft', 'ink', 'bg'])
                              Container(
                                width: 15,
                                height: 15,
                                margin: const EdgeInsets.only(right: 3),
                                decoration: BoxDecoration(
                                  color: titik(kunci),
                                  shape: BoxShape.circle,
                                  border: Border.all(color: AppColors.border),
                                ),
                              ),
                          ],
                        ),
                        const Spacer(),
                        Text(preset.nama, style: AppText.body.copyWith(fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          const SectionTitle('Warna per Bagian'),
          const SizedBox(height: AppSpacing.sm),
          FilterChipRow(
            children: [
              AppChip(label: 'Mode Terang', selected: !_editGelap, onSelected: (_) => setState(() => _editGelap = false)),
              AppChip(label: 'Mode Gelap', selected: _editGelap, onSelected: (_) => setState(() => _editGelap = true)),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < komponenWarnaTema.length; i++) ...[
                  if (i > 0) const Divider(height: 1, indent: 68),
                  _barisKomponen(komponenWarnaTema[i]),
                ],
              ],
            ),
          ),
          if (_teksSulitDibaca) ...[
            const SizedBox(height: AppSpacing.md),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Ikon.warning_amber_outlined, size: 18, color: AppColors.warning),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Warna teks terlalu mirip dengan latar atau kartu — tulisan bisa sulit dibaca. Ini hanya peringatan, warna tetap bisa dipakai.',
                    style: AppText.caption.copyWith(color: AppColors.warning, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.xl),
          OutlinedButton.icon(
            onPressed: _aturUlang,
            icon: Icon(Ikon.restart_alt_outlined, size: 20),
            label: const Text('Atur Ulang ke Bawaan'),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Menghapus semua warna kustom di mode terang dan mode gelap.',
            textAlign: TextAlign.center,
            style: AppText.caption.copyWith(color: AppColors.muted),
          ),
        ],
      ),
    );
  }

  Widget _barisKomponen(KomponenWarnaTema komponen) {
    final warna = _warna(komponen.kunci);
    final kustom = _peta[_modeEdit]!.containsKey(komponen.kunci);
    return InkWell(
      onTap: () => _bukaPemilih(komponen),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: warna,
                borderRadius: BorderRadius.circular(AppRadius.sm),
                border: Border.all(color: AppColors.border),
              ),
            ),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(komponen.label, style: AppText.body.copyWith(fontWeight: FontWeight.w600)),
                  Text(komponen.keterangan, style: AppText.caption.copyWith(color: AppColors.muted)),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(
              kustom ? _hex(warna) : 'Bawaan',
              style: AppText.small.copyWith(color: AppColors.muted, fontFeatures: const [FontFeature.tabularFigures()]),
            ),
            const SizedBox(width: AppSpacing.xs),
            Icon(Ikon.chevron_right, size: 20, color: AppColors.muted),
          ],
        ),
      ),
    );
  }

  /// Tiruan mini tampilan asli memakai warna set yang diedit.
  /// Tiap bagian bisa diketuk untuk mengatur komponennya.
  Widget _pratinjau() {
    final bg = _warna('bg');
    final card = _warna('card');
    final ink = _warna('ink');
    final muted = _warna('muted');
    final border = _warna('border');
    final accent = _warna('accent');
    final accentSoft = _warna('accentSoft');
    final warning = _warna('warning');
    final danger = _warna('danger');

    Widget ketuk(String kunci, Widget anak) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _bukaPemilih(_komponen(kunci)),
          child: anak,
        );

    return Container(
      key: const Key('pratinjau-warna-tema'),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Kepala halaman: motif garis aksen + judul + subjudul.
          ketuk(
            'bg',
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.md),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ketuk(
                          'accent',
                          Container(
                            width: 26,
                            height: 4,
                            decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(AppRadius.pill)),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        ketuk('ink', Text('Beranda', style: AppText.pageTitle.copyWith(color: ink))),
                        ketuk('muted', Text('Ringkasan penjualan hari ini', style: AppText.small.copyWith(color: muted))),
                      ],
                    ),
                  ),
                  ketuk('accent', Icon(Ikon.palette_outlined, size: 22, color: accent)),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: ketuk(
              'card',
              Container(
                padding: const EdgeInsets.all(AppSpacing.lg),
                decoration: BoxDecoration(
                  color: card,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: ketuk('ink', Text('Penjualan Hari Ini', style: AppText.subtitle.copyWith(color: ink)))),
                        ketuk(
                          'accentSoft',
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
                            decoration: BoxDecoration(color: accentSoft, borderRadius: BorderRadius.circular(AppRadius.pill)),
                            child: Text('Aktif', style: AppText.caption.copyWith(color: accent, fontWeight: FontWeight.w700)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    ketuk('ink', Text('Rp1.250.000', style: AppText.number.copyWith(color: ink))),
                    ketuk('muted', Text('42 transaksi · rata-rata Rp29.762', style: AppText.caption.copyWith(color: muted))),
                    const SizedBox(height: AppSpacing.md),
                    ketuk('border', Container(height: 1, color: border)),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        ketuk(
                          'accent',
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(AppRadius.pill)),
                            child: const Text(
                              'Semua',
                              style: TextStyle(fontFamily: 'Plus Jakarta Sans', fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        ketuk(
                          'border',
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              color: card,
                              border: Border.all(color: border),
                              borderRadius: BorderRadius.circular(AppRadius.pill),
                            ),
                            child: Text(
                              'Makanan',
                              style: TextStyle(fontFamily: 'Plus Jakarta Sans', fontSize: 13, fontWeight: FontWeight.w600, color: ink),
                            ),
                          ),
                        ),
                        const Spacer(),
                        ketuk('warning', Icon(Ikon.warning_amber_outlined, size: 20, color: warning)),
                        const SizedBox(width: AppSpacing.sm),
                        ketuk('danger', Icon(Ikon.delete_outline, size: 20, color: danger)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: ketuk(
              'accent',
              Container(
                key: const Key('pratinjau-tombol'),
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(AppRadius.md)),
                child: Text('Buka Kasir', style: AppText.subtitle.copyWith(color: card)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _hex(Color warna) => '#${(warna.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

/// Lembar pemilih warna satu komponen: swatch pilihan, slider
/// rona + terang-gelap, isian hex. Semua perubahan langsung
/// diteruskan (aplikasi berubah di belakang lembar).
class _PemilihWarnaSheet extends StatefulWidget {
  const _PemilihWarnaSheet({
    required this.komponen,
    required this.warnaAwal,
    required this.adaKustom,
    required this.onPilih,
    required this.onBawaan,
  });

  final KomponenWarnaTema komponen;
  final Color warnaAwal;
  final bool adaKustom;
  final ValueChanged<Color> onPilih;
  final VoidCallback onBawaan;

  @override
  State<_PemilihWarnaSheet> createState() => _PemilihWarnaSheetState();
}

class _PemilihWarnaSheetState extends State<_PemilihWarnaSheet> {
  late Color _warna;
  late final TextEditingController _hexCtrl;

  /// Swatch pilihan: netral + rona pokok di dua tingkat terang.
  /// Terpilih ditandai cincin aksen, tanpa ikon centang.
  static const _swatch = <int>[
    0xFF111827, 0xFF374151, 0xFF6B7280, 0xFF9CA3AF, 0xFFE5E7EB, 0xFFFFFFFF,
    0xFF991B1B, 0xFFDC2626, 0xFFB3402A, 0xFFEA580C, 0xFFD97706, 0xFFF5B921,
    0xFF65A30D, 0xFF059669, 0xFF047857, 0xFF1E3A2A, 0xFF0F766E, 0xFF0891B2,
    0xFF0369A1, 0xFF1D4ED8, 0xFF4338CA, 0xFF7C3AED, 0xFFA21CAF, 0xFFBE185D,
    0xFF7C4A2D, 0xFFA9713F, 0xFFF7F5EC, 0xFFF3E7D7, 0xFFE0F2FE, 0xFFECFDF5,
  ];

  @override
  void initState() {
    super.initState();
    _warna = widget.warnaAwal;
    _hexCtrl = TextEditingController(text: _hex(_warna).substring(1));
  }

  @override
  void dispose() {
    _hexCtrl.dispose();
    super.dispose();
  }

  void _ganti(Color warna, {bool dariHex = false}) {
    setState(() => _warna = warna);
    if (!dariHex) _hexCtrl.text = _hex(warna).substring(1);
    widget.onPilih(warna);
  }

  void _dariHex(String teks) {
    final bersih = teks.replaceAll('#', '').trim();
    if (bersih.length != 6) return;
    final nilai = int.tryParse(bersih, radix: 16);
    if (nilai == null) return;
    _ganti(Color(0xFF000000 | nilai), dariHex: true);
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final hsl = HSLColor.fromColor(_warna);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.lg + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetHandle(),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: _warna,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(color: AppColors.border),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.komponen.label, style: AppText.title),
                      Text(widget.komponen.keterangan, style: AppText.caption.copyWith(color: AppColors.muted)),
                    ],
                  ),
                ),
                SizedBox(
                  width: 104,
                  child: TextField(
                    controller: _hexCtrl,
                    textCapitalization: TextCapitalization.characters,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9a-fA-F#]')),
                      LengthLimitingTextInputFormatter(7),
                    ],
                    decoration: const InputDecoration(prefixText: '#', isDense: true),
                    onChanged: _dariHex,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final nilai in _swatch)
                  GestureDetector(
                    onTap: () => _ganti(Color(nilai)),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Color(nilai),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _warna.toARGB32() == nilai ? AppColors.accent : AppColors.border,
                          width: _warna.toARGB32() == nilai ? 3 : 1,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            Text('Rona', style: AppText.small.copyWith(fontWeight: FontWeight.w600)),
            Slider(
              value: hsl.hue,
              min: 0,
              max: 360,
              onChanged: (v) {
                // Warna abu (jenuh 0) tidak berubah oleh rona;
                // beri kejenuhan cukup supaya slider terasa hidup.
                final jenuh = hsl.saturation < 0.05 ? 0.55 : hsl.saturation;
                _ganti(HSLColor.fromAHSL(1, v, jenuh, hsl.lightness.clamp(0.08, 0.92)).toColor());
              },
            ),
            Text('Terang – Gelap', style: AppText.small.copyWith(fontWeight: FontWeight.w600)),
            Slider(
              value: hsl.lightness.clamp(0.03, 0.97),
              min: 0.03,
              max: 0.97,
              onChanged: (v) => _ganti(hsl.withLightness(v).toColor()),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                if (widget.adaKustom)
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        widget.onBawaan();
                        Navigator.of(context).pop();
                      },
                      child: const Text('Pakai Bawaan'),
                    ),
                  ),
                if (widget.adaKustom) const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: PrimaryButton(label: 'Selesai', onPressed: () => Navigator.of(context).pop()),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
