import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data.dart';
import '../theme.dart';
import '../widgets.dart';
import 'kelola_widgets.dart';
import 'laporan_bersama.dart' show GarisTipis;
import 'onboarding_screen.dart' show hashPin;
import '../ikon.dart';

/// Kelola Kasir (v0.50.0): pemilik menambah / mengubah /
/// menghapus akun kasir login PIN dan mengatur PIN-nya.
/// Dibuka dari Pengaturan; bila PIN pemilik terpasang, shell
/// meminta PIN pemilik dulu sebelum halaman ini tampil.
/// Selama daftar kasir kosong, layar login tidak pernah
/// muncul — menambah kasir pertama mengaktifkan login di
/// semua perangkat sesudah sinkron.
///
/// Peran Owner/Kasir (v0.52.0): akun pertama WAJIB Owner
/// (dipaksa UI) supaya aplikasi tidak terkunci tanpa Owner;
/// Owner terakhir tidak bisa dihapus/diturunkan; akun yang
/// sedang login tidak bisa menghapus/menurunkan dirinya.
class KelolaKasirScreen extends StatefulWidget {
  const KelolaKasirScreen({
    super.key,
    required this.kasir,
    required this.onTambah,
    required this.onUbah,
    required this.onHapus,
    this.akunLoginId,
    this.olehSuperadmin = false,
  });

  /// Daftar kasir yang sama dengan milik shell (referensi
  /// sama) — perubahan lewat callback langsung terlihat.
  final List<AkunKasir> kasir;
  final ValueChanged<AkunKasir> onTambah;
  final ValueChanged<AkunKasir> onUbah;
  final ValueChanged<AkunKasir> onHapus;

  /// Id akun yang sedang login di perangkat ini (v0.52.0) —
  /// akun itu tidak boleh menghapus/menurunkan dirinya.
  final String? akunLoginId;

  /// Dibuka Superadmin (v0.56.0): pagar Owner-terakhir /
  /// diri-sendiri ditembus, dan tiap akun punya tombol
  /// Reset PIN eksplisit (lupa PIN tanpa tahu PIN lama).
  final bool olehSuperadmin;

  @override
  State<KelolaKasirScreen> createState() => _KelolaKasirScreenState();
}

class _KelolaKasirScreenState extends State<KelolaKasirScreen> {
  Future<void> _formulir({AkunKasir? awal}) async {
    final namaCtrl = TextEditingController(text: awal?.nama ?? '');
    final pinCtrl = TextEditingController();
    final ulangCtrl = TextEditingController();
    // Akun pertama wajib Owner (v0.52.0) — dipaksa di sini,
    // chip Kasir-nya nonaktif dengan penjelasan di lembar.
    final akunPertama = awal == null && widget.kasir.isEmpty;
    var peran = akunPertama ? AkunKasir.peranOwner : (awal?.peran ?? AkunKasir.peranKasir);
    String? error;
    await showAppSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => FormSheet(
          title: awal == null ? 'Tambah Kasir' : 'Ubah Kasir',
          errorText: error,
          saveLabel: awal == null ? 'Tambah Kasir' : 'Simpan',
          onSave: () {
            final nama = namaCtrl.text.trim();
            final pin = pinCtrl.text.trim();
            if (nama.isEmpty) {
              setSheet(() => error = 'Nama kasir wajib diisi.');
              return;
            }
            final namaSama = widget.kasir.any((k) => k.id != awal?.id && k.nama.toLowerCase() == nama.toLowerCase());
            if (namaSama) {
              setSheet(() => error = 'Sudah ada kasir bernama "$nama" — pakai nama lain supaya tidak tertukar.');
              return;
            }
            // PIN wajib untuk kasir baru; saat mengubah, PIN
            // kosong berarti PIN lama tetap dipakai (reset PIN
            // = isi PIN baru di sini).
            if (awal == null || pin.isNotEmpty) {
              if (!RegExp(r'^\d{4}$').hasMatch(pin)) {
                setSheet(() => error = 'PIN harus tepat 4 angka.');
                return;
              }
              if (pin != ulangCtrl.text.trim()) {
                setSheet(() => error = 'Ulangi PIN tidak sama.');
                return;
              }
            }
            if (awal != null) {
              final tolak = alasanTolakUbahPeran(widget.kasir, awal, peran, loginId: widget.akunLoginId, olehSuperadmin: widget.olehSuperadmin);
              if (tolak != null) {
                setSheet(() => error = tolak);
                return;
              }
            }
            if (awal == null) {
              widget.onTambah(AkunKasir(nama: nama, pinHash: hashPin(pin), peran: peran));
            } else {
              awal.nama = nama;
              awal.peran = peran;
              if (pin.isNotEmpty) awal.pinHash = hashPin(pin);
              widget.onUbah(awal);
            }
            Navigator.of(ctx).pop();
            tampilToast(context, awal == null ? 'Kasir "$nama" ditambahkan.' : 'Kasir "$nama" disimpan.', icon: Ikon.group);
          },
          children: [
            const FormLabel('Nama kasir'),
            TextField(
              controller: namaCtrl,
              decoration: const InputDecoration(hintText: 'Mis. Della'),
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: AppSpacing.lg),
            const FormLabel('Peran'),
            Row(
              children: [
                AppChip(
                  label: 'Owner',
                  selected: peran == AkunKasir.peranOwner,
                  onSelected: (_) => setSheet(() => peran = AkunKasir.peranOwner),
                ),
                const SizedBox(width: AppSpacing.sm),
                AppChip(
                  label: 'Kasir',
                  selected: peran == AkunKasir.peranKasir,
                  onSelected: akunPertama ? null : (_) => setSheet(() => peran = AkunKasir.peranKasir),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              akunPertama
                  ? 'Akun pertama wajib Owner — Owner memegang harga, laporan, dan pengaturan. Kasir bisa ditambahkan sesudahnya.'
                  : peran == AkunKasir.peranOwner
                      ? 'Owner bisa membuka semua halaman, termasuk harga, HPP & margin, laporan, dan pengaturan.'
                      : 'Kasir fokus jualan, buka/tutup kasir, dan dapur. Harga, laporan, dan pengaturan khusus Owner.',
              style: AppText.caption.copyWith(color: AppColors.muted),
            ),
            const SizedBox(height: AppSpacing.lg),
            FormLabel(awal == null ? 'PIN kasir (4 angka)' : 'PIN baru (kosongkan bila tidak diganti)'),
            TextField(
              controller: pinCtrl,
              keyboardType: TextInputType.number,
              obscureText: true,
              maxLength: 4,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(hintText: '4 angka'),
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: AppSpacing.lg),
            const FormLabel('Ulangi PIN'),
            TextField(
              controller: ulangCtrl,
              keyboardType: TextInputType.number,
              obscureText: true,
              maxLength: 4,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(hintText: 'Ketik ulang PIN'),
            ),
          ],
        ),
      ),
    );
    disposeControllersLater([namaCtrl, pinCtrl, ulangCtrl]);
    if (mounted) setState(() {});
  }

  /// Reset PIN akun (khusus Superadmin, v0.56.0): PIN baru
  /// dibuatkan tanpa tahu PIN lama — jalan keluar akun
  /// Owner/Kasir yang lupa PIN.
  Future<void> _resetPin(AkunKasir k) async {
    final pinCtrl = TextEditingController();
    final ulangCtrl = TextEditingController();
    String? error;
    await showAppSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => FormSheet(
          title: 'Reset PIN ${k.nama}',
          errorText: error,
          saveLabel: 'Simpan PIN Baru',
          onSave: () {
            final pin = pinCtrl.text.trim();
            if (!RegExp(r'^\d{4}$').hasMatch(pin)) {
              setSheet(() => error = 'PIN harus tepat 4 angka.');
              return;
            }
            if (pin != ulangCtrl.text.trim()) {
              setSheet(() => error = 'Ulangi PIN tidak sama.');
              return;
            }
            k.pinHash = hashPin(pin);
            widget.onUbah(k);
            Navigator.of(ctx).pop();
            tampilToast(context, 'PIN ${k.nama} sudah diganti.', icon: Ikon.key_outlined);
          },
          children: [
            Text(
              'PIN lama ${k.nama} langsung tidak berlaku. Beritahu PIN baru ini ke ${k.nama} supaya bisa login lagi.',
              style: AppText.small.copyWith(color: AppColors.muted),
            ),
            const SizedBox(height: AppSpacing.lg),
            const FormLabel('PIN baru (4 angka)'),
            TextField(
              controller: pinCtrl,
              keyboardType: TextInputType.number,
              obscureText: true,
              maxLength: 4,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(hintText: '4 angka'),
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: AppSpacing.lg),
            const FormLabel('Ulangi PIN baru'),
            TextField(
              controller: ulangCtrl,
              keyboardType: TextInputType.number,
              obscureText: true,
              maxLength: 4,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(hintText: 'Ketik ulang PIN'),
            ),
          ],
        ),
      ),
    );
    disposeControllersLater([pinCtrl, ulangCtrl]);
    if (mounted) setState(() {});
  }

  Future<void> _hapus(AkunKasir k) async {
    final tolak = alasanTolakHapusAkun(widget.kasir, k, loginId: widget.akunLoginId, olehSuperadmin: widget.olehSuperadmin);
    if (tolak != null) {
      tampilToast(context, tolak, icon: Ikon.lock_outlined);
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Kasir?'),
        content: Text(
          'Kasir "${k.nama}" dihapus dari daftar login, termasuk di perangkat lain sesudah sinkron. '
          'Sesi dan transaksi lama atas namanya tetap tercatat. Bila daftar kasir jadi kosong, layar login tidak tampil lagi.',
          style: AppText.body,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
          PrimaryButton(label: 'Hapus Kasir', backgroundColor: AppColors.danger, onPressed: () => Navigator.of(ctx).pop(true)),
        ],
      ),
    );
    if (ok == true) {
      widget.onHapus(k);
      if (mounted) {
        setState(() {});
        tampilToast(context, 'Kasir "${k.nama}" dihapus.', icon: Ikon.delete_outline);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final _ = Theme.of(context);
    final daftar = widget.kasir;
    return Scaffold(
      appBar: AppBar(title: const Text('Kelola Kasir')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, paddingBawahAman(context)),
        children: [
          AppCard(
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: AppColors.accentSoft, borderRadius: BorderRadius.circular(AppRadius.sm)),
                  child: Icon(Ikon.group, color: AppColors.accentDark, size: 22),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    daftar.isEmpty
                        ? 'Belum ada akun. Tambahkan akun pertama (wajib Owner) untuk mengaktifkan login PIN di awal aplikasi — sesudah itu tiap shift jelas siapa yang pegang kasir, dan halaman harga/laporan/pengaturan khusus Owner.'
                        : 'Tiap orang memilih nama + memasukkan PIN saat aplikasi dibuka. Owner memegang semua halaman; Kasir fokus jualan, buka/tutup kasir, dan dapur.',
                    style: AppText.small.copyWith(color: AppColors.muted),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          if (daftar.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
              child: Text('Belum ada kasir.', textAlign: TextAlign.center, style: AppText.body.copyWith(color: AppColors.muted)),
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
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(color: AppColors.accentSoft, shape: BoxShape.circle),
                            child: Center(
                              child: Text(
                                daftar[i].nama.trim().isEmpty ? '?' : daftar[i].nama.trim()[0].toUpperCase(),
                                style: AppText.subtitle.copyWith(color: AppColors.accentDark, fontWeight: FontWeight.w800),
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(daftar[i].nama, style: AppText.body.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink)),
                                Text('${daftar[i].labelPeran} · Login PIN 4 angka', style: AppText.caption.copyWith(color: AppColors.muted)),
                              ],
                            ),
                          ),
                          if (widget.olehSuperadmin)
                            IconButton(
                              tooltip: 'Reset PIN',
                              icon: const Icon(Ikon.key_outlined, size: 20),
                              color: AppColors.accentDark,
                              onPressed: () => _resetPin(daftar[i]),
                            ),
                          IconButton(
                            tooltip: 'Ubah kasir',
                            icon: const Icon(Ikon.edit_outlined, size: 20),
                            color: AppColors.accentDark,
                            onPressed: () => _formulir(awal: daftar[i]),
                          ),
                          IconButton(
                            tooltip: 'Hapus kasir',
                            icon: const Icon(Ikon.delete_outline, size: 20),
                            color: AppColors.danger,
                            onPressed: () => _hapus(daftar[i]),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          const SizedBox(height: AppSpacing.xl),
          PrimaryButton(
            label: 'Tambah Kasir',
            icon: Ikon.add,
            onPressed: () => _formulir(),
          ),
        ],
      ),
    );
  }
}
