import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data.dart';
import '../theme.dart';
import '../widgets.dart';
import 'onboarding_screen.dart' show hashPin;
import '../ikon.dart';

/// Layar login kasir (v0.50.0, permintaan Adnan 2026-12-17):
/// di awal aplikasi kasir memilih namanya lalu memasukkan
/// PIN 4 angka, supaya jelas siapa yang pegang kasir tiap
/// shift — bukan nama ketik bebas lagi. Layar ini HANYA
/// tampil bila daftar kasir tidak kosong; instalasi lama
/// tanpa kasir tidak pernah melihatnya (shell yang menjaga).
/// Bahasa tampilannya sama dengan gerbang PIN pemilik
/// (pin_screen.dart): logo, nama usaha, titik PIN, papan
/// angka lingkaran.
class LoginKasirScreen extends StatefulWidget {
  const LoginKasirScreen({
    super.key,
    required this.kasir,
    required this.businessName,
    required this.onLogin,
    this.pinPemilikHash = '',
    this.onJadikanOwner,
    this.periksaMasuk,
  });

  final List<AkunKasir> kasir;
  final String businessName;
  final ValueChanged<AkunKasir> onLogin;

  /// Hash PIN pemilik lama (bila terpasang) — salah satu
  /// bukti yang diterima pengaman tanpa Owner di bawah.
  final String pinPemilikHash;

  /// Pengaman tanpa Owner (v0.53.0): dipanggil sesudah PIN
  /// terbukti untuk menaikkan akun terpilih jadi Owner.
  final ValueChanged<AkunKasir>? onJadikanOwner;

  /// Pemeriksaan satu akun satu perangkat (v0.55.0):
  /// dipanggil sesudah PIN benar, sebelum masuk.
  /// Mengembalikan pesan penolakan (akun sedang masuk di
  /// perangkat lain) atau null bila boleh masuk. Null
  /// callback = tanpa pemeriksaan (perilaku lama).
  final Future<String?> Function(AkunKasir akun)? periksaMasuk;

  @override
  State<LoginKasirScreen> createState() => _LoginKasirScreenState();
}

class _LoginKasirScreenState extends State<LoginKasirScreen> with SingleTickerProviderStateMixin {
  AkunKasir? _terpilih;
  String _input = '';
  String? _error;

  /// Sedang memeriksa catatan login di awan (v0.55.0):
  /// papan angka dikunci sebentar, titik PIN diganti
  /// keterangan memeriksa.
  bool _memeriksa = false;

  /// Mode menetapkan Owner (pengaman tanpa Owner): kartu
  /// yang diketuk dipilih untuk dinaikkan, PIN-nya yang
  /// membuktikan.
  bool _modeOwner = false;

  bool get _tanpaOwner => widget.kasir.isNotEmpty && !adaOwnerAkun(widget.kasir) && widget.onJadikanOwner != null;
  late final AnimationController _goyang;

  @override
  void initState() {
    super.initState();
    _goyang = AnimationController(vsync: this, duration: const Duration(milliseconds: 450));
  }

  @override
  void dispose() {
    _goyang.dispose();
    super.dispose();
  }

  void _pilih(AkunKasir k) {
    HapticFeedback.selectionClick();
    setState(() {
      _terpilih = k;
      _input = '';
      _error = null;
    });
  }

  void _kembali() {
    setState(() {
      _terpilih = null;
      _input = '';
      _error = null;
    });
  }

  void _tekan(String d) {
    final k = _terpilih;
    if (k == null || _input.length >= 4 || _memeriksa) return;
    HapticFeedback.selectionClick();
    final baru = _input + d;
    if (baru.length == 4) {
      final hash = hashPin(baru);
      if (_modeOwner) {
        // Menaikkan peran wajib membuktikan PIN akun yang
        // dinaikkan, atau PIN pemilik lama bila terpasang.
        if (hash == k.pinHash || (widget.pinPemilikHash.isNotEmpty && hash == widget.pinPemilikHash)) {
          widget.onJadikanOwner!(k);
          return;
        }
      } else if (hash == k.pinHash) {
        final periksa = widget.periksaMasuk;
        if (periksa == null) {
          widget.onLogin(k);
          return;
        }
        // PIN benar → periksa satu akun satu perangkat
        // dulu (v0.55.0). Ditolak = tetap di layar PIN
        // dengan pesan jelas menyebut perangkat pemegang.
        setState(() {
          _input = baru;
          _memeriksa = true;
          _error = null;
        });
        periksa(k).then((tolak) {
          if (!mounted) return;
          if (tolak == null) {
            widget.onLogin(k);
          } else {
            HapticFeedback.mediumImpact();
            _goyang.forward(from: 0);
            setState(() {
              _memeriksa = false;
              _input = '';
              _error = tolak;
            });
          }
        });
        return;
      }
      // PIN penuh tapi salah: getar, titik digoyang & memerah,
      // pesan jelas, tidak masuk.
      HapticFeedback.mediumImpact();
      _goyang.forward(from: 0);
      setState(() {
        _input = '';
        _error = 'PIN salah — coba lagi.';
      });
      return;
    }
    setState(() {
      _input = baru;
      _error = null;
    });
  }

  void _hapus() {
    if (_input.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() {
      _input = _input.substring(0, _input.length - 1);
      _error = null;
    });
  }

  void _hapusSemua() {
    if (_input.isEmpty) return;
    HapticFeedback.lightImpact();
    setState(() {
      _input = '';
      _error = null;
    });
  }

  Widget _titik(int i) {
    final terisi = i < _input.length;
    final gagal = _error != null;
    final isi = AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: terisi ? (gagal ? AppColors.danger : AppColors.accent) : Colors.transparent,
        border: Border.all(color: gagal ? AppColors.danger : (terisi ? AppColors.accent : AppColors.border), width: 1.5),
      ),
    );
    if (terisi && i == _input.length - 1) {
      return TweenAnimationBuilder<double>(
        key: ValueKey('pop-${_input.length}'),
        tween: Tween(begin: 1.5, end: 1),
        duration: const Duration(milliseconds: 180),
        builder: (_, skala, child) => Transform.scale(scale: skala, child: child),
        child: isi,
      );
    }
    return isi;
  }

  @override
  Widget build(BuildContext context) {
    final _ = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, c) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: c.maxHeight),
              child: IntrinsicHeight(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                      child: _terpilih == null ? _langkahPilihNama() : _langkahPin(_terpilih!),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _kepala(String judul, String keterangan) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(child: LogoAvorea(skala: 0.82, terang: AppColors.gelap)),
        const SizedBox(height: AppSpacing.md),
        Text(widget.businessName, textAlign: TextAlign.center, style: AppText.subtitle.copyWith(color: AppColors.ink), overflow: TextOverflow.ellipsis),
        const SizedBox(height: AppSpacing.xs),
        Text(judul, textAlign: TextAlign.center, style: AppText.small.copyWith(color: AppColors.accentDark, fontWeight: FontWeight.w600)),
        const SizedBox(height: AppSpacing.sm),
        Text(keterangan, textAlign: TextAlign.center, style: AppText.small.copyWith(color: AppColors.muted)),
      ],
    );
  }

  /// Langkah 1: pilih nama kasir — kartu besar berisi lingkaran
  /// inisial + nama, dua kolom. Tanpa ikon centang (aturan
  /// permanen): ketukan langsung lanjut ke PIN.
  Widget _langkahPilihNama() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Expanded(flex: 2, child: SizedBox()),
        _kepala(
          _modeOwner ? 'Tetapkan Owner' : 'Login Kasir',
          _modeOwner ? 'Pilih akun yang akan dijadikan Owner, lalu masukkan PIN akun itu.' : 'Siapa yang bertugas? Pilih nama untuk mulai.',
        ),
        if (_tanpaOwner) ...[
          const SizedBox(height: AppSpacing.lg),
          _spandukTanpaOwner(),
        ],
        const SizedBox(height: AppSpacing.xl),
        // Baris manual dua kolom — BUKAN GridView: viewport
        // shrinkWrap tidak mendukung dimensi intrinsik yang
        // diminta IntrinsicHeight di atasnya (meledak saat
        // layout).
        for (var i = 0; i < widget.kasir.length; i += 2) ...[
          if (i > 0) const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(child: _kartuKasir(widget.kasir[i])),
              const SizedBox(width: AppSpacing.md),
              if (i + 1 < widget.kasir.length)
                Expanded(child: _kartuKasir(widget.kasir[i + 1]))
              else
                const Spacer(),
            ],
          ),
        ],
        const Expanded(flex: 3, child: SizedBox()),
        Text(
          'Daftar kasir diatur pemilik di Pengaturan → Kelola Kasir.',
          textAlign: TextAlign.center,
          style: AppText.caption.copyWith(color: AppColors.muted),
        ),
        const SizedBox(height: AppSpacing.lg),
      ],
    );
  }

  /// Pengaman tanpa Owner (v0.53.0, kejadian nyata
  /// 2026-12-18): akun ada tapi tidak ada yang Owner —
  /// aplikasi terkunci dari pengaturan dan tidak ada jalan
  /// masuk Owner dari dalam aplikasi. Spanduk ini jalan
  /// keluarnya: tetapkan satu akun jadi Owner dengan
  /// membuktikan PIN-nya.
  Widget _spandukTanpaOwner() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.warningSoft,
        border: Border.all(color: AppColors.warningBorder),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Ikon.warning_amber_outlined, size: 20, color: AppColors.warning),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Belum ada akun Owner',
                  style: AppText.body.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Semua akun yang ada berperan Kasir, jadi pengaturan terkunci. Tetapkan satu akun jadi Owner untuk membuka lagi.',
            style: AppText.small.copyWith(color: AppColors.muted),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (_modeOwner)
            OutlinedButton(
              onPressed: () => setState(() => _modeOwner = false),
              child: const Text('Batal — kembali login biasa'),
            )
          else
            FilledButton(
              onPressed: () => setState(() => _modeOwner = true),
              child: const Text('Tetapkan Owner'),
            ),
        ],
      ),
    );
  }

  Widget _kartuKasir(AkunKasir k) {
    return Material(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: () => _pilih(k),
        child: Container(
          height: 112,
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.border),
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _AvatarKasir(nama: k.nama, ukuran: 48),
              const SizedBox(height: AppSpacing.sm),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                child: Text(
                  k.nama,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink),
                ),
              ),
              // Peran akun (v0.52.0) — jelas sejak layar login
              // siapa Owner, siapa Kasir.
              Text(k.labelPeran, style: AppText.caption.copyWith(color: AppColors.muted)),
            ],
          ),
        ),
      ),
    );
  }

  /// Langkah 2: PIN 4 angka untuk kasir terpilih.
  Widget _langkahPin(AkunKasir k) {
    final gagal = _error != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Expanded(flex: 2, child: SizedBox()),
        _kepala(
          _modeOwner ? 'Tetapkan Owner' : 'Login Kasir',
          _modeOwner
              ? 'Masukkan PIN ${k.nama} untuk jadi Owner.${widget.pinPemilikHash.isNotEmpty ? ' PIN pemilik lama juga bisa.' : ''}'
              : 'Halo, ${k.nama} — masukkan PIN kamu.',
        ),
        const SizedBox(height: 18),
        AnimatedBuilder(
          animation: _goyang,
          builder: (_, child) {
            final v = _goyang.value;
            final geser = _goyang.isAnimating ? math.sin(v * math.pi * 4) * 9 * (1 - v) : 0.0;
            return Transform.translate(offset: Offset(geser, 0), child: child);
          },
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < 4; i++)
                Padding(
                  padding: EdgeInsets.only(left: i == 0 ? 0 : AppSpacing.lg),
                  child: _titik(i),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          _memeriksa ? 'Memeriksa perangkat…' : (_error ?? 'PIN 4 angka'),
          textAlign: TextAlign.center,
          style: AppText.small.copyWith(
            color: gagal ? AppColors.danger : AppColors.muted,
            fontWeight: gagal ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
        const SizedBox(height: 20),
        for (final baris in [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
          ['', '0', '<'],
        ]) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var j = 0; j < baris.length; j++) ...[
                if (j > 0) const SizedBox(width: 28),
                SizedBox(
                  width: 72,
                  height: 72,
                  child: baris[j].isEmpty
                      ? null
                      : _TombolPinLogin(
                          label: baris[j],
                          onTap: () => baris[j] == '<' ? _hapus() : _tekan(baris[j]),
                          onLongPress: baris[j] == '<' ? _hapusSemua : null,
                        ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: AppSpacing.md),
        Center(
          child: TextButton.icon(
            onPressed: _kembali,
            icon: const Icon(Ikon.arrow_back, size: 18),
            label: const Text('Bukan saya — ganti nama'),
          ),
        ),
        const Expanded(flex: 3, child: SizedBox()),
      ],
    );
  }
}

/// Lingkaran inisial nama kasir (huruf pertama, emerald lembut).
class _AvatarKasir extends StatelessWidget {
  const _AvatarKasir({required this.nama, this.ukuran = 44});
  final String nama;
  final double ukuran;

  @override
  Widget build(BuildContext context) {
    final _ = Theme.of(context);
    final inisial = nama.trim().isEmpty ? '?' : nama.trim()[0].toUpperCase();
    return Container(
      width: ukuran,
      height: ukuran,
      decoration: BoxDecoration(color: AppColors.accentSoft, shape: BoxShape.circle),
      child: Center(
        child: Text(inisial, style: AppText.subtitle.copyWith(color: AppColors.accentDark, fontWeight: FontWeight.w800)),
      ),
    );
  }
}

/// Tombol papan angka PIN — gaya yang sama dengan gerbang PIN
/// pemilik (pin_screen.dart): lingkaran polos, hijau lembut
/// selama ditekan.
class _TombolPinLogin extends StatefulWidget {
  const _TombolPinLogin({required this.label, required this.onTap, this.onLongPress});
  final String label;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  State<_TombolPinLogin> createState() => _TombolPinLoginState();
}

class _TombolPinLoginState extends State<_TombolPinLogin> {
  bool _ditekan = false;

  @override
  Widget build(BuildContext context) {
    final _ = Theme.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _ditekan = true),
      onTapUp: (_) => setState(() => _ditekan = false),
      onTapCancel: () => setState(() => _ditekan = false),
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        width: 72,
        height: 72,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: _ditekan ? AppColors.accentSoft : Colors.transparent,
        ),
        child: Center(
          child: widget.label == '<'
              ? Icon(Ikon.backspace_outlined, size: 26, color: AppColors.ink)
              : Text(widget.label, style: AppText.number.copyWith(fontSize: 28, fontWeight: FontWeight.w500, color: AppColors.ink)),
        ),
      ),
    );
  }
}
