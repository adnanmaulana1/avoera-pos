import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../data.dart';
import '../sync.dart' show InfoAwan;
import '../theme.dart';
import '../widgets.dart';
import 'kelola_widgets.dart' show FormLabel;
import '../ikon.dart';

/// Hash PIN kasir (tidak pernah menyimpan PIN mentah).
String hashPin(String pin) => sha256.convert(utf8.encode('avoera:$pin')).toString();

/// Alur pembuka untuk pemasangan pertama (permintaan Adnan
/// 2026-11-14): 3 halaman perkenalan bergambar SVG beranimasi,
/// lalu wizard cabang pertama — nama usaha, nama cabang, PIN
/// kasir, dan mode meja. Sesudah selesai aplikasi tidak
/// menampilkannya lagi (penanda onboarded di pengaturan).
class OnboardingFlow extends StatefulWidget {
  const OnboardingFlow({super.key, required this.initial, required this.onDone, this.sebelumSelesai, this.muatInfoAwan});
  final AppSettings initial;
  final ValueChanged<AppSettings> onDone;

  /// Gerbang sinkron (v0.22.0): dipanggil & ditunggu SEBELUM
  /// wizard boleh selesai di mode buat — memastikan data awan
  /// (terutama cabang lama) sudah mendarat, supaya wizard bisa
  /// beralih ke mode pilih dan tidak menimpa apa pun. Null =
  /// tanpa gerbang (tes & mode tanpa awan).
  final Future<void> Function()? sebelumSelesai;

  /// Intip awan untuk mode gabung (v0.31.0): dipanggil sekali
  /// saat wizard dibuka. Bila awan sudah punya cabang, wizard
  /// beralih ke mode GABUNG — memuat seluruh cabang, pengguna
  /// memilih cabang perangkat ini (atau cabang baru), lalu
  /// masuk memakai PIN usaha. Null = tanpa mode gabung (tes
  /// & mode tanpa awan); hasil null = awan kosong/tak terjangkau.
  final Future<InfoAwan?> Function()? muatInfoAwan;

  @override
  State<OnboardingFlow> createState() => _OnboardingFlowState();
}

class _OnboardingFlowState extends State<OnboardingFlow> with SingleTickerProviderStateMixin {
  final _page = PageController();
  late final AnimationController _float;
  int _index = 0;
  bool _wizard = false;

  final _usahaCtrl = TextEditingController();
  final _cabangCtrl = TextEditingController();
  final _pinCtrl = TextEditingController();
  final _pin2Ctrl = TextEditingController();
  bool _tables = true;
  bool _kitchen = true;
  bool _pinTerlihat = false;
  bool _pin2Terlihat = false;
  String? _error;

  /// Mode pilih cabang (v0.21.0): id cabang yang dipilih untuk
  /// perangkat ini. Hanya dipakai bila cabang lama ketemu.
  String? _cabangDipilih;

  // ----- Mode gabung (v0.31.0) -----
  /// Hasil intip awan; null = belum ada / awan kosong /
  /// tidak terjangkau (wizard berjalan seperti biasa).
  InfoAwan? _info;
  bool _infoDicari = false;
  bool _infoSiap = false;
  Future<InfoAwan?>? _probeFuture;

  /// Di mode gabung pengguna memilih "Cabang baru" (outlet
  /// yang memang belum ada di awan).
  bool _cabangBaru = false;

  /// Jeda sesudah 3x PIN usaha salah.
  int _pinGagal = 0;
  bool _pinTerkunci = false;
  Timer? _timerKunci;

  bool get _modeGabung => _info != null && _info!.branches.isNotEmpty;

  /// Id cabang terpilih di daftar AWAN (mode gabung).
  String get _idGabungDipilih {
    final daftar = _info?.branches ?? const <Branch>[];
    if (daftar.isEmpty) return '';
    final pilih = _cabangDipilih;
    if (pilih != null && daftar.any((b) => b.id == pilih)) return pilih;
    return daftar.first.id;
  }

  /// Masuk wizard + mulai intip awan sekali (mode gabung).
  void _masukWizard() {
    setState(() {
      _wizard = true;
      _float.stop();
    });
    if (widget.muatInfoAwan == null || _infoDicari) return;
    _infoDicari = true;
    _probeFuture = widget.muatInfoAwan!();
    _probeFuture!.then((info) {
      if (!mounted) return;
      setState(() {
        _info = info;
        _infoSiap = true;
      });
    }).catchError((_) {
      if (mounted) setState(() => _infoSiap = true);
    });
  }

  /// Cabang lama "ketemu" bila daftar cabang (langsung dari
  /// pengaturan hidup — hasil sinkron awan ikut terbaca) berisi
  /// lebih dari satu cabang: artinya usaha ini sudah punya
  /// cabang, perangkat ini hanya perlu MEMILIH, bukan membuat
  /// dan menimpa (biang kejadian nama cabang tertimpa
  /// 2026-11-17). Usaha baru & sesudah Reset Total daftarnya
  /// satu → mode buat seperti biasa.
  bool get _modePilih => widget.initial.branches.length > 1;

  /// Id cabang terpilih yang sah saat ini: pilihan pengguna
  /// bila masih ada di daftar, selain itu cabang aktif, selain
  /// itu cabang pertama.
  String get _idCabangDipilih {
    final daftar = widget.initial.branches;
    final pilih = _cabangDipilih;
    if (pilih != null && daftar.any((b) => b.id == pilih)) return pilih;
    final aktif = widget.initial.activeBranchId;
    if (daftar.any((b) => b.id == aktif)) return aktif;
    return daftar.first.id;
  }

  static const _pages = <(String, String, String)>[
    ('assets/svg/onboarding_1.svg', 'Kasir Cepat untuk Cafe & Resto', 'Catat pesanan, pilih meja, terima tunai & QRIS. Semua tercatat rapi dan tersimpan di perangkat.'),
    ('assets/svg/onboarding_2.svg', 'Penjualan Terpantau Tiap Hari', 'Beranda menampilkan penjualan asli hari ini, grafik mingguan & bulanan, sampai laporan pajak yang terkumpul.'),
    ('assets/svg/onboarding_3.svg', 'Siap Multi-Cabang', 'Mulai dari satu cabang, tambah cabang kapan saja. Data tersimpan di perangkat dan siap disinkronkan saat online.'),
  ];

  @override
  void initState() {
    super.initState();
    _infoSiap = widget.muatInfoAwan == null;
    _float = AnimationController(vsync: this, duration: const Duration(seconds: 3))..repeat(reverse: true);
    _usahaCtrl.text = widget.initial.businessName;
    _cabangCtrl.text = widget.initial.activeBranch.name;
    _tables = widget.initial.tablesEnabled;
    _kitchen = widget.initial.kitchenEnabled;
    _cabangDipilih = widget.initial.activeBranchId;
  }

  @override
  void didUpdateWidget(OnboardingFlow oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Sinkron awan bisa mendarat SELAGI wizard terbuka (daftar
    // cabang bertambah dari server): pilihan yang sudah tidak
    // ada di daftar dibuang, supaya yang terpilih selalu sah.
    final pilih = _cabangDipilih;
    if (pilih != null && !widget.initial.branches.any((b) => b.id == pilih)) {
      _cabangDipilih = widget.initial.activeBranchId;
    }
  }

  @override
  void dispose() {
    _timerKunci?.cancel();
    _page.dispose();
    _float.dispose();
    _usahaCtrl.dispose();
    _cabangCtrl.dispose();
    _pinCtrl.dispose();
    _pin2Ctrl.dispose();
    super.dispose();
  }

  /// Sedang menunggu gerbang sinkron sebelum selesai.
  bool _menyinkron = false;

  /// Gerbang sinkron sudah dilewati sekali — ketukan kedua
  /// pada tombol selesai tidak mengulang penantian.
  bool _sudahSinkronCek = false;

  Future<void> _finish() async {
    // Intip awan belum selesai tapi wizard keburu diketuk
    // selesai: tunggu dulu hasilnya — mode gabung bisa baru
    // ketahuan di sini, dan melewatkannya berarti menimpa
    // data awan dengan formulir buat-baru.
    if (!_modeGabung && widget.muatInfoAwan != null && !_infoSiap && _probeFuture != null) {
      setState(() {
        _menyinkron = true;
        _error = null;
      });
      try {
        await _probeFuture;
      } catch (_) {
        // Awan tak terjangkau: lanjut dengan data lokal.
      }
      if (!mounted) return;
      setState(() => _menyinkron = false);
      if (_modeGabung) {
        setState(() => _error = 'Usahamu ketemu di awan — pilih cabang untuk perangkat ini dulu, lalu ketuk Mulai Berjualan lagi.');
        return;
      }
    }
    if (_modeGabung) return _finishGabung();
    final usaha = _usahaCtrl.text.trim();
    final cabang = _cabangCtrl.text.trim();
    final pin = _pinCtrl.text.trim();
    if (usaha.isEmpty) return setState(() => _error = 'Nama usaha wajib diisi.');
    // Nama cabang hanya wajib di mode buat; di mode pilih
    // tidak ada nama yang diketik.
    if (!_modePilih && cabang.isEmpty) return setState(() => _error = 'Nama cabang wajib diisi.');
    if (!RegExp(r'^\d{4,6}$').hasMatch(pin)) return setState(() => _error = 'PIN harus 4–6 angka.');
    if (pin != _pin2Ctrl.text.trim()) return setState(() => _error = 'Konfirmasi PIN tidak sama.');
    // GERBANG SINKRON (v0.22.0): di mode buat, sebelum selesai
    // tunggu dulu sinkron pertama mendarat. Kalau ternyata
    // cabang lama ketemu, wizard TIDAK jadi selesai — tampil
    // beralih ke mode pilih dan pengguna memilih dulu. Tanpa
    // gerbang ini, wizard yang keburu selesai menimpa daftar
    // cabang yang belum sempat turun (kejadian 2026-11-20).
    if (!_modePilih && !_sudahSinkronCek && widget.sebelumSelesai != null) {
      setState(() {
        _menyinkron = true;
        _error = null;
      });
      try {
        await widget.sebelumSelesai!();
      } catch (_) {
        // Gagal menghubungi awan bukan penghalang: lanjut
        // dengan data lokal apa adanya.
      }
      if (!mounted) return;
      setState(() => _menyinkron = false);
      _sudahSinkronCek = true;
      if (_modePilih) {
        setState(() => _error = 'Cabang lamamu ketemu dari awan — pilih cabang untuk perangkat ini dulu, lalu ketuk Mulai Berjualan lagi.');
        return;
      }
    }
    final s = widget.initial;
    s.businessName = usaha;
    if (s.branches.length > 1) {
      // PENGAMAN ANTI-TIMPA (v0.21.0): daftar cabang hidup
      // berisi lebih dari satu cabang → JANGAN PERNAH diganti
      // jadi satu. Keputusan diambil dari daftar TERKINI saat
      // tombol ditekan, jadi sinkron yang baru mendarat di
      // tengah wizard pun aman. Yang berubah hanya cabang
      // aktif perangkat ini.
      s.activeBranchId = _idCabangDipilih;
    } else {
      s.branches = [Branch(id: s.activeBranchId, name: cabang)];
    }
    s.pinHash = hashPin(pin);
    s.tablesEnabled = _tables;
    s.kitchenEnabled = _kitchen;
    s.onboarded = true;
    widget.onDone(s);
  }

  /// Selesai di mode GABUNG (v0.31.0): PIN usaha diperiksa
  /// terhadap hash dari awan (bila awan belum punya PIN, PIN
  /// yang dibuat di sini menjadi PIN usaha), gerbang sinkron
  /// menarik data awan, lalu perangkat masuk dengan cabang
  /// terpilih / cabang baru. Daftar cabang TIDAK pernah
  /// diganti jadi satu: hasil intip adalah dasar, cabang
  /// lokal non-bawaan yang belum ada di awan ikut dibawa.
  Future<void> _finishGabung() async {
    final info = _info!;
    final pin = _pinCtrl.text.trim();
    if (_pinTerkunci) {
      return setState(() => _error = 'Terlalu banyak PIN salah — tunggu sebentar, lalu coba lagi.');
    }
    if (_cabangBaru && _cabangCtrl.text.trim().isEmpty) {
      return setState(() => _error = 'Nama cabang baru wajib diisi.');
    }
    if (info.pinHash.isNotEmpty) {
      if (hashPin(pin) != info.pinHash) {
        _pinGagal++;
        if (_pinGagal >= 3) {
          _pinTerkunci = true;
          _timerKunci?.cancel();
          _timerKunci = Timer(const Duration(seconds: 30), () {
            if (!mounted) return;
            setState(() {
              _pinTerkunci = false;
              _pinGagal = 0;
            });
          });
          return setState(() => _error = 'PIN usaha salah 3 kali — tunggu 30 detik, lalu coba lagi.');
        }
        return setState(() => _error = 'PIN usaha salah — coba lagi.');
      }
    } else {
      if (!RegExp(r'^\d{4,6}$').hasMatch(pin)) {
        return setState(() => _error = 'PIN harus 4–6 angka.');
      }
      if (pin != _pin2Ctrl.text.trim()) {
        return setState(() => _error = 'Konfirmasi PIN tidak sama.');
      }
    }
    // Gerbang sinkron: data awan mendarat dulu, supaya masuk
    // aplikasi datanya sudah lengkap.
    if (!_sudahSinkronCek && widget.sebelumSelesai != null) {
      setState(() {
        _menyinkron = true;
        _error = null;
      });
      try {
        await widget.sebelumSelesai!();
      } catch (_) {
        // Gagal menghubungi awan bukan penghalang.
      }
      if (!mounted) return;
      setState(() => _menyinkron = false);
      _sudahSinkronCek = true;
    }
    final s = widget.initial;
    var daftar = <Branch>[
      ...info.branches,
      for (final b in s.branches)
        if (b.id != 'c1' && !info.branches.any((x) => x.id == b.id)) b,
    ];
    if (daftar.isEmpty) daftar = [...info.branches];
    if (_cabangBaru) {
      final baru = Branch(id: 'c${DateTime.now().millisecondsSinceEpoch}', name: _cabangCtrl.text.trim());
      daftar = [...daftar, baru];
      s.branches = daftar;
      s.activeBranchId = baru.id;
    } else {
      s.branches = daftar;
      final pilih = _idGabungDipilih;
      s.activeBranchId = daftar.any((b) => b.id == pilih) ? pilih : daftar.first.id;
    }
    if (info.namaUsaha.isNotEmpty) s.businessName = info.namaUsaha;
    s.pinHash = info.pinHash.isNotEmpty ? info.pinHash : hashPin(pin);
    s.tablesEnabled = _tables;
    s.kitchenEnabled = _kitchen;
    s.onboarded = true;
    widget.onDone(s);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: _wizard ? _wizardView() : _pagesView(),
      ),
    );
  }

  Widget _pagesView() {
    return Column(
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: TextButton(
              onPressed: _masukWizard,
              child: const Text('Lewati')),
          ),
        ),
        Expanded(
          child: PageView.builder(
            controller: _page,
            itemCount: _pages.length,
            onPageChanged: (i) => setState(() => _index = i),
            itemBuilder: (_, i) {
              final (asset, title, desc) = _pages[i];
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxl),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AnimatedBuilder(
                      animation: _float,
                      builder: (_, child) => Transform.translate(offset: Offset(0, -6 + 12 * _float.value), child: child),
                      child: SvgPicture.asset(asset, width: 260, height: 195),
                    ),
                    const SizedBox(height: AppSpacing.xxxl),
                    Text(title, textAlign: TextAlign.center, style: AppText.pageTitle),
                    const SizedBox(height: AppSpacing.md),
                    Text(desc, textAlign: TextAlign.center, style: AppText.body.copyWith(color: AppColors.muted)),
                  ],
                ),
              );
            },
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < _pages.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: i == _index ? 22 : 8,
                height: 8,
                decoration: BoxDecoration(
                  color: i == _index ? AppColors.accent : AppColors.border,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: SizedBox(
            width: double.infinity,
            child: PrimaryButton(
              label: _index == _pages.length - 1 ? (_modePilih ? 'Pilih Cabangmu' : 'Atur Cabang Pertama') : 'Lanjut',
              onPressed: () {
                if (_index == _pages.length - 1) {
                  _masukWizard();
                } else {
                  _page.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
                }
              },
            ),
          ),
        ),
      ],
    );
  }

  /// Dekorasi kolom isian KHUSUS wizard (desain ulang 2026-11-15
  /// atas permintaan Adnan): latar putih + garis tepi tipis + sudut
  /// 12, aksen emerald saat fokus. Halaman lain tetap memakai gaya
  /// isian global.
  InputDecoration _dekorWizard(String hint, {Widget? suffix}) {
    final garis = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: AppColors.border),
    );
    return InputDecoration(
      hintText: hint,
      suffixIcon: suffix,
      filled: true,
      fillColor: AppColors.card,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: garis,
      enabledBorder: garis,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.accent, width: 1.4),
      ),
      counterStyle: TextStyle(color: AppColors.muted, fontSize: 11),
    );
  }

  Widget _labelSeksi(String teks) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: Text(
          teks,
          style: TextStyle(color: AppColors.muted, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.4),
        ),
      );

  Widget _ikonSamping(IconData ikon) => Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(color: AppColors.accentSoft, borderRadius: BorderRadius.circular(10)),
        child: Icon(ikon, color: AppColors.accentDark, size: 20),
      );

  /// Baris pilihan cabang di mode pilih (v0.21.0): gaya kartu
  /// pilih yang sama dengan halaman Pembayaran — terpilih =
  /// tepi aksen 2px di atas permukaan kartu, TANPA isian pastel
  /// dan TANPA ikon centang (aturan permanen). Keterangan di
  /// bawah nama menyebut cabang ini dipakai di perangkat ini.
  Widget _barisPilihCabang(Branch b) {
    final dipilih = _idCabangDipilih == b.id;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: () => setState(() => _cabangDipilih = b.id),
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.card,
              border: Border.all(color: dipilih ? AppColors.accent : AppColors.border, width: dipilih ? 2 : 1),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Row(
              children: [
                _ikonSamping(Ikon.storefront_outlined),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(b.name, style: AppText.body.copyWith(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text(
                        dipilih ? 'Dipakai di perangkat ini' : (b.address.isNotEmpty ? b.address : 'Ketuk untuk memakai cabang ini'),
                        style: AppText.caption.copyWith(color: dipilih ? AppColors.accentDark : AppColors.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Baris pilihan cabang dari daftar AWAN (mode gabung):
  /// gaya kartu pilih yang sama dengan mode pilih — terpilih
  /// = tepi aksen 2px, tanpa centang (aturan permanen).
  Widget _barisPilihCabangAwan(Branch b) {
    final dipilih = !_cabangBaru && _idGabungDipilih == b.id;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: () => setState(() {
            _cabangBaru = false;
            _cabangDipilih = b.id;
          }),
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.card,
              border: Border.all(color: dipilih ? AppColors.accent : AppColors.border, width: dipilih ? 2 : 1),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Row(
              children: [
                _ikonSamping(Ikon.storefront_outlined),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(b.name, style: AppText.body.copyWith(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text(
                        dipilih ? 'Dipakai di perangkat ini' : (b.address.isNotEmpty ? b.address : 'Ketuk untuk memakai cabang ini'),
                        style: AppText.caption.copyWith(color: dipilih ? AppColors.accentDark : AppColors.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Baris "Cabang baru" di mode gabung — untuk outlet yang
  /// memang belum ada di awan.
  Widget _barisCabangBaru() {
    final dipilih = _cabangBaru;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: () => setState(() => _cabangBaru = true),
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.card,
              border: Border.all(color: dipilih ? AppColors.accent : AppColors.border, width: dipilih ? 2 : 1),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Row(
              children: [
                _ikonSamping(Ikon.add_business_outlined),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Cabang baru', style: AppText.body.copyWith(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text(
                        dipilih ? 'Buat cabang baru untuk perangkat ini' : 'Outlet baru yang belum ada di daftar',
                        style: AppText.caption.copyWith(color: dipilih ? AppColors.accentDark : AppColors.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _wizardView() {
    // Formulir tampil langsung; mode gabung mengambil alih
    // begitu intip awan selesai (pola yang sama seperti mode
    // pilih yang muncul saat sinkron mendarat di tengah
    // wizard) — tidak ada layar tunggu yang mengunci.
    return ListView(
      padding: EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.sm, AppSpacing.xl, paddingBawahAman(context, AppSpacing.xl)),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Kepala ringkas: lencana ikon + judul + penjelasan.
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(14)),
                      child: const Icon(Ikon.storefront_outlined, color: Colors.white, size: 24),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _modeGabung ? 'Gabung ke Usahamu' : (_modePilih ? 'Cabang Lamamu Ketemu' : 'Atur Cabang Pertama'),
                            style: AppText.pageTitle.copyWith(fontSize: 22),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _modeGabung
                                ? 'Usahamu sudah ada di awan. Pilih cabang untuk perangkat ini, lalu masuk memakai PIN usaha — semua data ikut turun ke perangkat ini.'
                                : _modePilih
                                    ? 'Perangkat ini menemukan cabang yang sudah ada di awan. Pilih cabang untuk perangkat ini — tidak ada yang dihapus atau diganti namanya.'
                                    : 'Tiga hal ini cukup untuk mulai jualan. Sisanya bisa diubah kapan saja di Pengaturan.',
                            style: AppText.small.copyWith(color: AppColors.muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xl),
                _labelSeksi('USAHA'),
                if (_modeGabung) ...[
                  const FormLabel('Nama Usaha'),
                  Text(
                    _info!.namaUsaha.isNotEmpty ? _info!.namaUsaha : widget.initial.businessName,
                    style: AppText.body.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  const FormLabel('Cabang di Perangkat Ini'),
                  for (final b in _info!.branches) _barisPilihCabangAwan(b),
                  _barisCabangBaru(),
                  if (_cabangBaru) ...[
                    const FormLabel('Nama Cabang Baru'),
                    TextField(controller: _cabangCtrl, decoration: _dekorWizard('cth. Cabang Kedua')),
                  ],
                  Text(
                    'Nama dan alamat cabang bisa diganti kapan saja di Pengaturan.',
                    style: AppText.caption.copyWith(color: AppColors.muted),
                  ),
                ] else ...[
                  const FormLabel('Nama Usaha'),
                  TextField(controller: _usahaCtrl, decoration: _dekorWizard('cth. Kopi Senja')),
                ],
                const SizedBox(height: AppSpacing.sm),
                if (_modeGabung)
                  const SizedBox.shrink()
                else if (_modePilih) ...[
                  const FormLabel('Cabang di Perangkat Ini'),
                  for (final b in widget.initial.branches) _barisPilihCabang(b),
                  Text(
                    'Nama dan alamat cabang bisa diganti kapan saja di Pengaturan.',
                    style: AppText.caption.copyWith(color: AppColors.muted),
                  ),
                ] else ...[
                  const FormLabel('Nama Cabang Pertama'),
                  TextField(controller: _cabangCtrl, decoration: _dekorWizard('cth. Cabang Utama')),
                ],
                const SizedBox(height: AppSpacing.xl),
                _labelSeksi('KEAMANAN'),
                FormLabel(_modeGabung && _info!.pinHash.isNotEmpty ? 'PIN Usaha' : 'PIN Kasir (4–6 angka)'),
                TextField(
                  controller: _pinCtrl,
                  keyboardType: TextInputType.number,
                  obscureText: !_pinTerlihat,
                  maxLength: 6,
                  decoration: _dekorWizard(
                    _modeGabung && _info!.pinHash.isNotEmpty ? 'PIN yang sama dengan perangkat utama' : 'Untuk persetujuan penting di kasir',
                    suffix: IconButton(
                      icon: Icon(_pinTerlihat ? Ikon.visibility_off_outlined : Ikon.visibility_outlined, size: 20, color: AppColors.muted),
                      onPressed: () => setState(() => _pinTerlihat = !_pinTerlihat),
                    ),
                  ),
                ),
                if (!(_modeGabung && _info!.pinHash.isNotEmpty)) ...[
                  const SizedBox(height: AppSpacing.sm),
                  const FormLabel('Ulangi PIN'),
                  TextField(
                    controller: _pin2Ctrl,
                    keyboardType: TextInputType.number,
                    obscureText: !_pin2Terlihat,
                    maxLength: 6,
                    decoration: _dekorWizard(
                      'Ketik ulang PIN yang sama',
                      suffix: IconButton(
                        icon: Icon(_pin2Terlihat ? Ikon.visibility_off_outlined : Ikon.visibility_outlined, size: 20, color: AppColors.muted),
                        onPressed: () => setState(() => _pin2Terlihat = !_pin2Terlihat),
                      ),
                    ),
                  ),
                  if (_modeGabung) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'PIN usaha belum diatur di awan — PIN yang dibuat di sini menjadi PIN usaha untuk semua perangkat.',
                      style: AppText.caption.copyWith(color: AppColors.muted),
                    ),
                  ],
                ],
                const SizedBox(height: AppSpacing.xl),
                _labelSeksi('MODE OPERASIONAL'),
                Container(
                  decoration: cardDecoration(),
                  clipBehavior: Clip.antiAlias,
                  child: Material(
                    type: MaterialType.transparency,
                    child: Column(
                      children: [
                        SwitchListTile(
                          secondary: _ikonSamping(Ikon.table_restaurant_outlined),
                          title: Text('Memakai meja', style: AppText.body.copyWith(fontWeight: FontWeight.w600)),
                          subtitle: Text('Matikan bila kedai tanpa meja (hanya pesan & bayar).', style: AppText.small.copyWith(color: AppColors.muted)),
                          value: _tables,
                          activeTrackColor: AppColors.accent,
                          onChanged: (v) => setState(() => _tables = v),
                        ),
                        const Divider(height: 1),
                        SwitchListTile(
                          secondary: _ikonSamping(Ikon.soup_kitchen_outlined),
                          title: Text('Memakai layar dapur', style: AppText.body.copyWith(fontWeight: FontWeight.w600)),
                          subtitle: Text('Matikan bila pesanan tidak perlu antre di dapur.', style: AppText.small.copyWith(color: AppColors.muted)),
                          value: _kitchen,
                          activeTrackColor: AppColors.accent,
                          onChanged: (v) => setState(() => _kitchen = v),
                        ),
                      ],
                    ),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: AppSpacing.lg),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm + 2),
                    decoration: BoxDecoration(
                      color: AppColors.danger.withValues(alpha: 0.07),
                      border: Border.all(color: AppColors.danger.withValues(alpha: 0.25)),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        const Icon(Ikon.error_outline, size: 18, color: AppColors.danger),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(child: Text(_error!, style: AppText.small.copyWith(color: AppColors.danger, fontWeight: FontWeight.w600))),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.xl),
                if (_menyinkron) ...[
                  const LinearProgressIndicator(minHeight: 3),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Menghubungi awan — memastikan cabangmu…',
                    textAlign: TextAlign.center,
                    style: AppText.caption.copyWith(color: AppColors.muted),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                SizedBox(
                  width: double.infinity,
                  child: PrimaryButton(
                    label: _menyinkron ? 'Menghubungi Awan…' : 'Mulai Berjualan',
                    icon: Ikon.rocket_launch_outlined,
                    onPressed: _menyinkron ? null : _finish,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Animasi layar penuh sesudah penyiapan selesai (permintaan Adnan
/// 2026-11-14): bundaran emerald MELEBAR menutupi layar (zoom in)
/// dengan centang + tulisan, lalu MENYUSUT lagi (zoom out) membuka
/// layar di belakangnya. Dipakai sesudah wizard pertama & wizard
/// tambah cabang.
class SetupCelebration extends StatefulWidget {
  const SetupCelebration({super.key, required this.judul, required this.subjudul, required this.onSelesai});
  final String judul;
  final String subjudul;
  final VoidCallback onSelesai;

  @override
  State<SetupCelebration> createState() => _SetupCelebrationState();
}

class _SetupCelebrationState extends State<SetupCelebration> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  bool _dilaporkan = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 2300))..forward();
    _ctrl.addStatusListener((st) {
      if (st == AnimationStatus.completed && !_dilaporkan) {
        _dilaporkan = true;
        widget.onSelesai();
      }
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final maks = size.longestSide * 2.4;
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, _) {
        final t = _ctrl.value;
        // Fase 1 (0–0,35): bundaran melebar. Fase 3 (0,72–1):
        // bundaran menyusut sampai hilang.
        final double d;
        if (t < 0.35) {
          d = maks * Curves.easeOutCubic.transform(t / 0.35);
        } else if (t < 0.72) {
          d = maks;
        } else {
          d = maks * (1 - Curves.easeInCubic.transform((t - 0.72) / 0.28));
        }
        final kontenMasuk = t < 0.3 ? 0.0 : ((t - 0.3) / 0.15).clamp(0.0, 1.0);
        final kontenKeluar = t < 0.7 ? 1.0 : (1 - (t - 0.7) / 0.12).clamp(0.0, 1.0);
        final opasitas = (kontenMasuk * kontenKeluar).clamp(0.0, 1.0);
        final skalaKonten = 0.92 + 0.08 * Curves.easeOutCubic.transform(kontenMasuk);
        // Centang DIGAMBAR, bukan ikon diam (permintaan Adnan):
        // lingkaran menyapu penuh dulu, lalu garis centang ditarik.
        final gambar = ((t - 0.30) / 0.30).clamp(0.0, 1.0);
        final lingkaran = Curves.easeOutCubic.transform((gambar / 0.55).clamp(0.0, 1.0));
        final centang = Curves.easeOutCubic.transform(((gambar - 0.45) / 0.55).clamp(0.0, 1.0));
        // Material transparan WAJIB ada: tanpa leluhur Material,
        // teks dirender dengan garis bawah kuning bawaan Flutter.
        return Material(
          type: MaterialType.transparency,
          child: SizedBox.expand(
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Bundaran diposisikan EKSPLISIT (bisa lebih besar
                // dari layar, terpotong tepian layar). Cara lama —
                // Container bebas di dalam Stack — ukurannya DIJEPIT
                // selebar layar, jadi bundaran tidak pernah menutupi
                // layar penuh (cacat dari screenshot Adnan 22:34).
                Positioned(
                  left: (size.width - d) / 2,
                  top: (size.height - d) / 2,
                  width: d,
                  height: d,
                  child: Container(
                    decoration: const BoxDecoration(color: AppColors.accent, shape: BoxShape.circle),
                  ),
                ),
                Opacity(
                  opacity: opasitas,
                  child: Transform.scale(
                    scale: skalaKonten,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CustomPaint(
                          size: const Size(84, 84),
                          painter: _CentangPainter(lingkaran: lingkaran, centang: centang, warna: AppColors.card),
                        ),
                        const SizedBox(height: AppSpacing.xl),
                        Text(widget.judul, textAlign: TextAlign.center, style: AppText.hero.copyWith(color: AppColors.card)),
                        const SizedBox(height: AppSpacing.sm),
                        Text(widget.subjudul, textAlign: TextAlign.center, style: AppText.body.copyWith(color: AppColors.card.withValues(alpha: 0.85))),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}


/// Pelukis centang perayaan: lingkaran disapu searah jarum jam dari
/// atas, lalu centang ditarik mengikuti panjang jalurnya.
class _CentangPainter extends CustomPainter {
  const _CentangPainter({required this.lingkaran, required this.centang, required this.warna});
  final double lingkaran;
  final double centang;
  final Color warna;

  @override
  void paint(Canvas canvas, Size size) {
    final cat = Paint()
      ..color = warna
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (lingkaran > 0) {
      final tengah = Offset(size.width / 2, size.height / 2);
      canvas.drawArc(
        Rect.fromCircle(center: tengah, radius: size.width / 2 - 2),
        -math.pi / 2,
        math.pi * 2 * lingkaran,
        false,
        cat,
      );
    }
    if (centang > 0) {
      final jalur = Path()
        ..moveTo(size.width * 0.31, size.height * 0.52)
        ..lineTo(size.width * 0.44, size.height * 0.65)
        ..lineTo(size.width * 0.70, size.height * 0.37);
      final metrik = jalur.computeMetrics().first;
      canvas.drawPath(metrik.extractPath(0, metrik.length * centang), cat);
    }
  }

  @override
  bool shouldRepaint(_CentangPainter old) =>
      old.lingkaran != lingkaran || old.centang != centang || old.warna != warna;
}
