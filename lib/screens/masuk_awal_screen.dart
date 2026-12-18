import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../ikon.dart';
import '../masuk_awal.dart';
import '../theme.dart';
import '../widgets.dart';
import 'kelola_widgets.dart' show FormLabel;

/// Layar masuk install pertama (v0.54.0, permintaan Adnan
/// 2026-12-18): satu layar pilihan saja, bukan wizard
/// panjang. "Sudah Punya Usaha" untuk perangkat tambahan /
/// ganti HP (Kode Usaha manual atau pindai QR, semua data
/// termuat, lalu login nama+PIN). "Usaha Baru" untuk yang
/// baru mulai (nama usaha + akun Owner pertama, Kode Usaha
/// dibuatkan otomatis). Perangkat yang sudah onboard tidak
/// pernah melihat layar ini — shell yang menjaga.
class LayarMasukAwal extends StatefulWidget {
  const LayarMasukAwal({
    super.key,
    required this.onGabung,
    required this.onUsahaBaru,
    this.kodeAwal = '',
  });

  /// Gabung ke usaha yang sudah ada. Mengembalikan null
  /// bila berhasil (shell yang mengganti layar), atau
  /// pesan kesalahan yang ditampilkan apa adanya.
  final Future<String?> Function(String kode) onGabung;

  /// Buat usaha baru + akun Owner pertama. Sama: null =
  /// berhasil, selain itu pesan kesalahan.
  final Future<String?> Function({
    required String namaUsaha,
    required String namaOwner,
    required String pin,
  }) onUsahaBaru;

  /// Kode yang sudah tertanam/terisi di perangkat ini
  /// (build pilot) — diisikan awal supaya staf kafe tidak
  /// perlu mengetik ulang. Kosong = kolom kosong.
  final String kodeAwal;

  @override
  State<LayarMasukAwal> createState() => _LayarMasukAwalState();
}

enum _Langkah { pilihan, gabung, baru }

class _LayarMasukAwalState extends State<LayarMasukAwal> {
  _Langkah _langkah = _Langkah.pilihan;
  bool _sibuk = false;
  String? _error;
  String _teksSibuk = '';

  final _kodeCtrl = TextEditingController();
  final _usahaCtrl = TextEditingController();
  final _ownerCtrl = TextEditingController();
  final _pinCtrl = TextEditingController();
  final _pin2Ctrl = TextEditingController();
  bool _pinTerlihat = false;

  @override
  void initState() {
    super.initState();
    _kodeCtrl.text = widget.kodeAwal;
  }

  @override
  void dispose() {
    _kodeCtrl.dispose();
    _usahaCtrl.dispose();
    _ownerCtrl.dispose();
    _pinCtrl.dispose();
    _pin2Ctrl.dispose();
    super.dispose();
  }

  void _ke(_Langkah langkah) {
    setState(() {
      _langkah = langkah;
      _error = null;
    });
  }

  Future<void> _gabung() async {
    final kode = normalisasiKodeUsaha(_kodeCtrl.text);
    if (kode == null) {
      setState(() => _error = 'Kode Usaha bentuknya belum benar — periksa lagi, atau pindai QR dari perangkat lama.');
      return;
    }
    setState(() {
      _sibuk = true;
      _error = null;
      _teksSibuk = 'Memeriksa Kode Usaha dan memuat semua data…';
    });
    final galat = await widget.onGabung(kode);
    if (!mounted) return;
    setState(() {
      _sibuk = false;
      _error = galat;
    });
  }

  Future<void> _pindai() async {
    // Izin kamera hanya diminta saat benar-benar memindai.
    // Ditolak pun tidak mengunci: isian manual tetap jalan.
    final izin = await Permission.camera.request();
    if (!mounted) return;
    if (!izin.isGranted && !izin.isLimited) {
      setState(() => _error = 'Izin kamera belum diberikan — ketik Kode Usahanya manual saja, atau izinkan kamera di pengaturan HP.');
      return;
    }
    final kode = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const PindaiQrScreen()),
    );
    if (!mounted || kode == null) return;
    _kodeCtrl.text = kode;
    await _gabung();
  }

  Future<void> _buatBaru() async {
    final usaha = _usahaCtrl.text.trim();
    final owner = _ownerCtrl.text.trim();
    final pin = _pinCtrl.text.trim();
    if (usaha.isEmpty) return setState(() => _error = 'Nama usaha wajib diisi.');
    if (owner.isEmpty) return setState(() => _error = 'Nama Owner wajib diisi.');
    if (!RegExp(r'^\d{4}$').hasMatch(pin)) {
      return setState(() => _error = 'PIN Owner harus 4 angka.');
    }
    if (pin != _pin2Ctrl.text.trim()) {
      return setState(() => _error = 'Ulangi PIN tidak sama.');
    }
    setState(() {
      _sibuk = true;
      _error = null;
      _teksSibuk = 'Membuat usaha dan Kode Usahamu…';
    });
    final galat = await widget.onUsahaBaru(namaUsaha: usaha, namaOwner: owner, pin: pin);
    if (!mounted) return;
    setState(() {
      _sibuk = false;
      _error = galat;
    });
  }

  InputDecoration _dekor(String hint, {Widget? suffix}) {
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
        borderSide: BorderSide(color: AppColors.accent, width: 1.4),
      ),
      counterStyle: TextStyle(color: AppColors.muted, fontSize: 11),
    );
  }

  Widget _kotakGalat() {
    if (_error == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm + 2),
        decoration: BoxDecoration(
          color: AppColors.danger.withValues(alpha: 0.07),
          border: Border.all(color: AppColors.danger.withValues(alpha: 0.25)),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Icon(Ikon.error_outline, size: 18, color: AppColors.danger),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(_error!, style: AppText.small.copyWith(color: AppColors.danger, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sibukBar() {
    if (!_sibuk) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: Column(
        children: [
          const LinearProgressIndicator(minHeight: 3),
          const SizedBox(height: AppSpacing.sm),
          Text(_teksSibuk, textAlign: TextAlign.center, style: AppText.caption.copyWith(color: AppColors.muted)),
        ],
      ),
    );
  }

  Widget _kepala(String judul, String sub) {
    return Row(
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
              Text(judul, style: AppText.pageTitle.copyWith(fontSize: 22)),
              const SizedBox(height: 2),
              Text(sub, style: AppText.small.copyWith(color: AppColors.muted)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _kartuPilihan({
    required IconData ikon,
    required String judul,
    required String sub,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: _sibuk ? null : onTap,
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: cardDecoration(),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: AppColors.accentSoft, borderRadius: BorderRadius.circular(12)),
                  child: Icon(ikon, color: AppColors.accentDark, size: 22),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(judul, style: AppText.subtitle),
                      const SizedBox(height: 2),
                      Text(sub, style: AppText.small.copyWith(color: AppColors.muted)),
                    ],
                  ),
                ),
                Icon(Ikon.chevron_right, color: AppColors.muted, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _isiPilihan() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _kepala(
          'Selamat Datang di Avorea POS',
          'Usahamu sudah jalan di perangkat lain, atau baru mau mulai? Pilih salah satu — sesudah itu langsung bisa jualan.',
        ),
        const SizedBox(height: AppSpacing.xl),
        _kartuPilihan(
          ikon: Ikon.smartphone,
          judul: 'Sudah Punya Usaha',
          sub: 'Perangkat tambahan atau ganti HP. Masukkan Kode Usaha atau pindai QR, semua data langsung termuat.',
          onTap: () => _ke(_Langkah.gabung),
        ),
        _kartuPilihan(
          ikon: Ikon.add_business_outlined,
          judul: 'Usaha Baru',
          sub: 'Baru mulai. Isi nama usaha dan buat akun Owner, Kode Usaha dibuatkan otomatis.',
          onTap: () => _ke(_Langkah.baru),
        ),
      ],
    );
  }

  Widget _isiGabung() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _kepala(
          'Sudah Punya Usaha',
          'Masukkan Kode Usaha dari perangkat lama, atau pindai QR-nya. Semua data — menu, transaksi, sesi, akun kasir — langsung termuat ke perangkat ini.',
        ),
        const SizedBox(height: AppSpacing.xl),
        const FormLabel('Kode Usaha'),
        TextField(
          controller: _kodeCtrl,
          enabled: !_sibuk,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.go,
          onSubmitted: (_) => _sibuk ? null : _gabung(),
          decoration: _dekor('cth. kopi-senja-x7k2'),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Kode Usaha ada di perangkat lama: Pengaturan → Kode Usaha & Tambah Perangkat. Jaga kode ini seperti kata sandi — siapa pun yang tahu bisa memuat data usahamu.',
          style: AppText.caption.copyWith(color: AppColors.muted),
        ),
        _kotakGalat(),
        _sibukBar(),
        const SizedBox(height: AppSpacing.xl),
        SizedBox(
          width: double.infinity,
          child: PrimaryButton(
            label: _sibuk ? 'Memuat Data…' : 'Masuk & Muat Data',
            icon: Ikon.cloud_done_outlined,
            onPressed: _sibuk ? null : _gabung,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _sibuk ? null : _pindai,
            icon: const Icon(Ikon.scan_line, size: 20),
            label: const Text('Pindai QR dari Perangkat Lama'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.accentDark,
              side: BorderSide(color: AppColors.border),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Center(
          child: TextButton(
            onPressed: _sibuk ? null : () => _ke(_Langkah.pilihan),
            child: const Text('Kembali'),
          ),
        ),
      ],
    );
  }

  Widget _isiBaru() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _kepala(
          'Usaha Baru',
          'Isi nama usaha dan buat akun Owner pertama. Kode Usaha dibuatkan otomatis — simpan baik-baik, itu kunci masuk dari perangkat lain.',
        ),
        const SizedBox(height: AppSpacing.xl),
        const FormLabel('Nama Usaha'),
        TextField(
          controller: _usahaCtrl,
          enabled: !_sibuk,
          textCapitalization: TextCapitalization.words,
          decoration: _dekor('cth. Kopi Senja'),
        ),
        const SizedBox(height: AppSpacing.md),
        const FormLabel('Nama Owner'),
        TextField(
          controller: _ownerCtrl,
          enabled: !_sibuk,
          textCapitalization: TextCapitalization.words,
          decoration: _dekor('Nama pemilik usaha'),
        ),
        const SizedBox(height: AppSpacing.md),
        const FormLabel('PIN Owner (4 angka)'),
        TextField(
          controller: _pinCtrl,
          enabled: !_sibuk,
          keyboardType: TextInputType.number,
          obscureText: !_pinTerlihat,
          maxLength: 4,
          decoration: _dekor(
            'PIN untuk login sebagai Owner',
            suffix: IconButton(
              icon: Icon(_pinTerlihat ? Ikon.visibility_off_outlined : Ikon.visibility_outlined, size: 20, color: AppColors.muted),
              onPressed: () => setState(() => _pinTerlihat = !_pinTerlihat),
            ),
          ),
        ),
        const FormLabel('Ulangi PIN'),
        TextField(
          controller: _pin2Ctrl,
          enabled: !_sibuk,
          keyboardType: TextInputType.number,
          obscureText: !_pinTerlihat,
          maxLength: 4,
          decoration: _dekor('Ketik ulang PIN yang sama'),
        ),
        _kotakGalat(),
        _sibukBar(),
        const SizedBox(height: AppSpacing.xl),
        SizedBox(
          width: double.infinity,
          child: PrimaryButton(
            label: _sibuk ? 'Membuat Usaha…' : 'Buat Usaha & Mulai',
            icon: Ikon.rocket_launch_outlined,
            onPressed: _sibuk ? null : _buatBaru,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Center(
          child: TextButton(
            onPressed: _sibuk ? null : () => _ke(_Langkah.pilihan),
            child: const Text('Kembali'),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.xl, AppSpacing.xl, paddingBawahAman(context, AppSpacing.xl)),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: switch (_langkah) {
                  _Langkah.pilihan => _isiPilihan(),
                  _Langkah.gabung => _isiGabung(),
                  _Langkah.baru => _isiBaru(),
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Halaman Kode Usaha & Tambah Perangkat (v0.54.0, khusus
/// Owner): tampilkan Kode Usaha sebagai teks yang bisa
/// disalin + QR besar untuk dipindai perangkat baru.
class TambahPerangkatScreen extends StatelessWidget {
  const TambahPerangkatScreen({super.key, required this.kodeUsaha, required this.namaUsaha});

  final String kodeUsaha;
  final String namaUsaha;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kode Usaha & Tambah Perangkat')),
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.lg, AppSpacing.xl, paddingBawahAman(context, AppSpacing.xl)),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Di perangkat baru, buka Avorea POS lalu pilih "Sudah Punya Usaha". Pindai QR ini atau ketik Kode Usahanya — semua data $namaUsaha langsung termuat, lalu login pakai nama dan PIN seperti biasa.',
                      style: AppText.small.copyWith(color: AppColors.muted),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    Center(
                      child: Container(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          border: Border.all(color: AppColors.border),
                          borderRadius: BorderRadius.circular(AppRadius.md),
                        ),
                        child: QrImageView(
                          data: payloadQrKodeUsaha(kodeUsaha),
                          size: 240,
                          backgroundColor: Colors.white,
                          // QR selalu hitam di atas putih supaya
                          // terbaca kamera di mode tema apa pun.
                          eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: Colors.black),
                          dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: Colors.black),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    const FormLabel('Kode Usaha'),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
                      decoration: cardDecoration(),
                      child: Row(
                        children: [
                          Expanded(
                            child: SelectableText(
                              kodeUsaha,
                              style: AppText.subtitle.copyWith(letterSpacing: 0.4),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Salin Kode Usaha',
                            icon: Icon(Ikon.content_copy, size: 20, color: AppColors.accentDark),
                            onPressed: () async {
                              await Clipboard.setData(ClipboardData(text: kodeUsaha));
                              if (context.mounted) {
                                tampilToast(context, 'Kode Usaha tersalin.', icon: Ikon.content_copy);
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm + 2),
                      decoration: BoxDecoration(
                        color: AppColors.warning.withValues(alpha: 0.08),
                        border: Border.all(color: AppColors.warning.withValues(alpha: 0.3)),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Ikon.lock_outlined, size: 18, color: AppColors.warning),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              'Jaga Kode Usaha dan QR ini seperti kata sandi. Siapa pun yang tahu bisa memuat data usahamu ke perangkatnya.',
                              style: AppText.small.copyWith(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pemindai QR Kode Usaha (v0.54.0). Hanya menerima payload
/// berawalan `avoera:` — QR asing ditolak dengan pesan dan
/// pemindaian lanjut, tidak pernah mengunci pengguna:
/// tombol kembali selalu ada, isian manual tetap jalan.
class PindaiQrScreen extends StatefulWidget {
  const PindaiQrScreen({super.key});

  @override
  State<PindaiQrScreen> createState() => _PindaiQrScreenState();
}

class _PindaiQrScreenState extends State<PindaiQrScreen> {
  final _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  bool _selesai = false;
  String? _pesan;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _terdeteksi(BarcodeCapture tangkapan) {
    if (_selesai) return;
    for (final barcode in tangkapan.barcodes) {
      final kode = parseQrKodeUsaha(barcode.rawValue);
      if (kode != null) {
        _selesai = true;
        Navigator.of(context).pop(kode);
        return;
      }
    }
    if (tangkapan.barcodes.isNotEmpty && mounted) {
      setState(() => _pesan = 'Itu bukan QR Kode Usaha Avorea — arahkan ke QR di Pengaturan perangkat lama.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pindai QR Kode Usaha')),
      body: Stack(
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _terdeteksi,
            errorBuilder: (context, error) => Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Ikon.photo_camera_outlined, size: 44, color: AppColors.muted),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Kamera tidak bisa dibuka di perangkat ini.',
                      textAlign: TextAlign.center,
                      style: AppText.body.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Tidak apa-apa — kembali dan ketik Kode Usahanya manual saja.',
                      textAlign: TextAlign.center,
                      style: AppText.small.copyWith(color: AppColors.muted),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.lg, AppSpacing.xl, paddingBawahAman(context, AppSpacing.lg)),
              color: Colors.black.withValues(alpha: 0.55),
              child: Text(
                _pesan ?? 'Arahkan kamera ke QR Kode Usaha di perangkat lama (Pengaturan → Kode Usaha & Tambah Perangkat).',
                textAlign: TextAlign.center,
                style: AppText.small.copyWith(color: Colors.white, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
