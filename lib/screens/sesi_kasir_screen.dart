import 'package:flutter/material.dart';

import '../data.dart';
import '../theme.dart';
import '../widgets.dart';
import '../ikon.dart';
import 'kelola_widgets.dart';
import 'laporan_bersama.dart';

/// Sesi Kasir (v0.15.0): buka kasir dengan modal awal, tutup
/// kasir dengan hitung fisik + selisih, dan riwayat sesi yang
/// sudah ditutup. Penjualan TIDAK pernah diblokir sesi —
/// halaman ini murni pencatatan & rekonsiliasi laci.
class SesiKasirScreen extends StatelessWidget {
  const SesiKasirScreen({
    super.key,
    required this.sesi,
    required this.transactions,
    required this.expenses,
    required this.branchId,
    required this.branchName,
    required this.onBuka,
    required this.onTutup,
    this.onCetakLaporan,
    this.namaKasirLogin,
  });

  final List<SesiKasir> sesi;
  final List<TxRecord> transactions;
  final List<Pengeluaran> expenses;
  final String branchId;
  final String branchName;
  final void Function(String namaKasir, int modalAwal) onBuka;
  /// Menutup sesi; mengembalikan true hanya bila sesi
  /// BENAR-BENAR tertutup di daftar terbaru shell
  /// (v0.55.0) — lembar sukses bergantung pada ini.
  final bool Function(SesiKasir sesi, int tunaiFisik, int pengeluaranLaci, int potonganQris, String catatan) onTutup;

  /// Cetak laporan tutup kasir dari lembar sukses
  /// (v0.44.0). Null = lembar sukses tidak ditampilkan
  /// (mis. pratinjau/tes tanpa jalur cetak).
  final Future<String?> Function(SesiKasir sesi, RingkasanSesi ringkasan)? onCetakLaporan;

  /// Nama kasir yang sedang login (v0.50.0). Terisi = nama di
  /// halaman Buka Kasir terkunci ke nama ini; null = kolom
  /// nama bebas seperti sebelumnya.
  final String? namaKasirLogin;

  static String teksJam(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  /// Tanggal singkat '17 Nov' — buat status sesi di
  /// Pengaturan (v0.46.0): jam saja menyesatkan, sesi yang
  /// menggantung dari tanggal lama kelihatan seperti baru.
  static String teksTglSingkat(DateTime t) => '${t.day} ${bulanId[t.month - 1].substring(0, 3)}';

  /// Baris satu sesi terbuka tambahan (v0.46.0) dengan
  /// tombol Tutup Kasir-nya sendiri — menutup SESI INI,
  /// bukan sesi utama di kartu atas.
  Widget _barisSesiLain(BuildContext context, SesiKasir s) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${labelTgl(s.dibukaPada)} · ${teksJam(s.dibukaPada)}', style: AppText.body.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink)),
                Text(
                  '${s.namaKasir.isEmpty ? 'Tanpa nama kasir' : 'Kasir ${s.namaKasir}'} · Modal awal ${rupiah(s.modalAwal)}',
                  style: AppText.caption.copyWith(color: AppColors.muted),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => showTutupKasirSheet(
              context,
              sesi: s,
              ringkasan: ringkasSesi(sesi: s, transactions: transactions, expenses: expenses),
              onTutup: (f, l, p, c) => onTutup(s, f, l, p, c),
              onCetakLaporan: onCetakLaporan,
            ),
            child: const Text('Tutup Kasir'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final semuaTerbuka = sesi.where((s) => s.terbuka && s.branchId == branchId).toList()..sort((a, b) => a.dibukaPada.compareTo(b.dibukaPada));
    final terbuka = semuaTerbuka.firstOrNull;
    final riwayat = sesi.where((s) => !s.terbuka && s.branchId == branchId).toList()..sort((a, b) => b.ditutupPada!.compareTo(a.ditutupPada!));

    return Scaffold(
      appBar: AppBar(title: const Text('Sesi Kasir')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, paddingBawahAman(context)),
        children: [
          if (terbuka != null) ...[
            KartuHero(
              label: 'Kasir Sedang Buka',
              nilai: 'Sejak ${teksJam(terbuka.dibukaPada)}',
              keterangan: '${labelTgl(terbuka.dibukaPada)} · ${terbuka.namaKasir.isEmpty ? 'Tanpa nama kasir' : 'Kasir ${terbuka.namaKasir}'} · Modal awal ${rupiah(terbuka.modalAwal)}',
            ),
            const SizedBox(height: AppSpacing.lg),
            _KartuRingkasanSesi(sesi: terbuka, ringkasan: ringkasSesi(sesi: terbuka, transactions: transactions, expenses: expenses)),
            const SizedBox(height: AppSpacing.lg),
            PrimaryButton(
              label: 'Tutup Kasir',
              icon: Ikon.lock_outlined,
              onPressed: () => showTutupKasirSheet(
                context,
                sesi: terbuka,
                ringkasan: ringkasSesi(sesi: terbuka, transactions: transactions, expenses: expenses),
                onTutup: (f, l, p, c) => onTutup(terbuka, f, l, p, c),
                onCetakLaporan: onCetakLaporan,
              ),
            ),
            if (semuaTerbuka.length > 1) ...[
              const SizedBox(height: AppSpacing.xl),
              const JudulSeksi(ikon: Ikon.lock_outlined, teks: 'Sesi lain yang masih terbuka'),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Ada lebih dari satu sesi terbuka di cabang ini — biasanya karena kasir dibuka dari dua perangkat. Tutup sesi tambahan di bawah ini supaya hitungannya tidak tercampur.',
                style: AppText.caption.copyWith(color: AppColors.muted),
              ),
              const SizedBox(height: AppSpacing.md),
              AppCard(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
                child: Column(
                  children: [
                    for (var i = 1; i < semuaTerbuka.length; i++) ...[
                      if (i > 1) const GarisTipis(),
                      _barisSesiLain(context, semuaTerbuka[i]),
                    ],
                  ],
                ),
              ),
            ],
          ] else ...[
            KartuHero(
              label: 'Kasir Belum Dibuka',
              nilai: '—',
              keterangan: 'Buka kasir untuk mulai mencatat sesi. Penjualan tetap bisa jalan tanpa sesi, tapi tidak masuk ringkasan sesi mana pun.',
            ),
            const SizedBox(height: AppSpacing.lg),
            PrimaryButton(
              label: 'Buka Kasir',
              icon: Ikon.lock_open_outlined,
              onPressed: () => showBukaKasirDialog(context, onBuka: onBuka, namaTerkunci: namaKasirLogin),
            ),
          ],
          const SizedBox(height: AppSpacing.xl),
          const JudulSeksi(ikon: Ikon.history, teks: 'Riwayat sesi ditutup'),
          const SizedBox(height: AppSpacing.md),
          if (riwayat.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
              child: Text('Belum ada sesi yang ditutup.', textAlign: TextAlign.center, style: AppText.body.copyWith(color: AppColors.muted)),
            )
          else
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
              child: Column(
                children: [
                  for (var i = 0; i < riwayat.length; i++) ...[
                    if (i > 0) const GarisTipis(),
                    Builder(builder: (context) {
                      final s = riwayat[i];
                      final r = ringkasSesi(sesi: s, transactions: transactions, expenses: expenses);
                      final sel = s.selisih(r);
                      return InkWell(
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => DetailSesiScreen(sesi: s, transactions: transactions, expenses: expenses)),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('${labelTgl(s.ditutupPada!)} · ${teksJam(s.dibukaPada)}–${teksJam(s.ditutupPada!)}', style: AppText.body.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink)),
                                    Text(
                                      '${s.namaKasir.isEmpty ? 'Tanpa nama kasir' : 'Kasir ${s.namaKasir}'} · ${r.jumlahTransaksi} transaksi · penjualan ${rupiah(r.totalPenjualan)}${(s.ditutupOleh ?? '').isEmpty ? '' : ' · ditutup ${s.ditutupOleh}'}',
                                      style: AppText.caption.copyWith(color: AppColors.muted),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: AppSpacing.md),
                              StatusChip(
                                label: sel == 0 ? 'Pas' : (sel > 0 ? 'Lebih ${rupiah(sel)}' : 'Kurang ${rupiah(-sel)}'),
                                color: sel == 0 ? AppColors.accentDark : (sel > 0 ? AppColors.warning : AppColors.danger),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ],
                ],
              ),
            ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Catatan: sesi kasir tersimpan di perangkat ini dan ikut sinkron ke perangkat lain. Uang yang seharusnya di laci = modal awal + penjualan tunai − pengeluaran dari laci. QRIS bersih = penjualan QRIS − potongan QRIS, masuk rekening, tidak masuk laci. Angka sesi dihitung sejak kasir dibuka; angka Beranda dihitung per hari (pukul 00.00–24.00) — keduanya bisa berbeda bila ada penjualan sebelum kasir dibuka atau sesi melewati tengah malam.',
            style: AppText.caption.copyWith(color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}

/// Kartu angka berjalan satu sesi (dipakai layar Sesi Kasir).
class _KartuRingkasanSesi extends StatelessWidget {
  const _KartuRingkasanSesi({required this.sesi, required this.ringkasan});
  final SesiKasir sesi;
  final RingkasanSesi ringkasan;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
      child: Column(
        children: [
          BarisNilai(label: 'Transaksi lunas', nilai: '${ringkasan.jumlahTransaksi} transaksi'),
          const GarisTipis(),
          BarisNilai(label: 'Penjualan tunai', nilai: rupiah(ringkasan.totalTunai)),
          const GarisTipis(),
          BarisNilai(label: 'Penjualan QRIS', nilai: rupiah(ringkasan.totalQris)),
          const GarisTipis(),
          BarisNilai(label: 'Total penjualan', nilai: rupiah(ringkasan.totalPenjualan), tebal: true),
          const GarisTipis(),
          BarisNilai(label: 'Diskon diberikan', nilai: rupiah(ringkasan.totalDiskon)),
          const GarisTipis(),
          BarisNilai(label: 'Pengeluaran tercatat', nilai: rupiah(ringkasan.totalPengeluaran)),
        ],
      ),
    );
  }
}

/// Detail satu sesi yang sudah ditutup: ringkasan penuh +
/// rekonsiliasi laci (seharusnya vs fisik vs selisih).
class DetailSesiScreen extends StatelessWidget {
  const DetailSesiScreen({super.key, required this.sesi, required this.transactions, required this.expenses});

  final SesiKasir sesi;
  final List<TxRecord> transactions;
  final List<Pengeluaran> expenses;

  @override
  Widget build(BuildContext context) {
    final r = ringkasSesi(sesi: sesi, transactions: transactions, expenses: expenses);
    final seharusnya = sesi.tunaiSeharusnya(r);
    final sel = sesi.selisih(r);
    return Scaffold(
      appBar: AppBar(title: const Text('Detail Sesi')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, paddingBawahAman(context)),
        children: [
          KartuHero(
            label: 'Selisih Laci',
            nilai: sel == 0 ? 'Pas' : rupiah(sel),
            keterangan: sel == 0
                ? 'Hitung fisik sama persis dengan catatan.'
                : (sel > 0 ? 'Uang fisik LEBIH ${rupiah(sel)} dari catatan.' : 'Uang fisik KURANG ${rupiah(-sel)} dari catatan.'),
          ),
          const SizedBox(height: AppSpacing.lg),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
            child: Column(
              children: [
                BarisNilai(label: 'Dibuka', nilai: '${labelTgl(sesi.dibukaPada)} ${SesiKasirScreen.teksJam(sesi.dibukaPada)}'),
                const GarisTipis(),
                BarisNilai(label: 'Ditutup', nilai: '${labelTgl(sesi.ditutupPada!)} ${SesiKasirScreen.teksJam(sesi.ditutupPada!)}'),
                const GarisTipis(),
                BarisNilai(label: 'Kasir', nilai: sesi.namaKasir.isEmpty ? '—' : sesi.namaKasir),
                if ((sesi.perangkatBuka ?? '').isNotEmpty) ...[
                  const GarisTipis(),
                  BarisNilai(label: 'Dibuka dari', nilai: sesi.perangkatBuka!),
                ],
                if ((sesi.perangkatTutup ?? '').isNotEmpty) ...[
                  const GarisTipis(),
                  BarisNilai(label: 'Ditutup dari', nilai: sesi.perangkatTutup!),
                ],
                if ((sesi.ditutupOleh ?? '').isNotEmpty) ...[
                  const GarisTipis(),
                  BarisNilai(label: 'Ditutup oleh', nilai: sesi.ditutupOleh!),
                ],
                const GarisTipis(),
                BarisNilai(label: 'Transaksi lunas', nilai: '${r.jumlahTransaksi} transaksi'),
                const GarisTipis(),
                BarisNilai(label: 'Penjualan tunai', nilai: rupiah(r.totalTunai)),
                const GarisTipis(),
                BarisNilai(label: 'Penjualan QRIS', nilai: rupiah(r.totalQris)),
                const GarisTipis(),
                BarisNilai(label: 'Total penjualan', nilai: rupiah(r.totalPenjualan), tebal: true),
                const GarisTipis(),
                BarisNilai(label: 'Diskon diberikan', nilai: rupiah(r.totalDiskon)),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          const JudulSeksi(ikon: Ikon.payments_outlined, teks: 'Rekonsiliasi laci'),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
            child: Column(
              children: [
                BarisNilai(label: 'Modal awal', nilai: rupiah(sesi.modalAwal)),
                const GarisTipis(),
                BarisNilai(label: 'Pengeluaran dari laci', nilai: rupiah(sesi.pengeluaranLaci ?? 0)),
                const GarisTipis(),
                BarisNilai(label: 'Seharusnya di laci', catatan: 'Modal + tunai − pengeluaran laci', nilai: rupiah(seharusnya), tebal: true),
                const GarisTipis(),
                BarisNilai(label: 'Hitung fisik kasir', nilai: rupiah(sesi.tunaiFisik ?? 0)),
                const GarisTipis(),
                BarisNilai(
                  label: 'Selisih laci',
                  nilai: sel == 0 ? 'Pas' : rupiah(sel),
                  tebal: true,
                  warnaNilai: sel == 0 ? AppColors.accentDark : (sel > 0 ? AppColors.warning : AppColors.danger),
                ),
                if (r.totalQris > 0 || (sesi.potonganQris ?? 0) > 0) ...[
                  const GarisTipis(),
                  BarisNilai(label: 'Potongan QRIS', nilai: rupiah(sesi.potonganQris ?? 0)),
                  const GarisTipis(),
                  BarisNilai(label: 'QRIS bersih masuk rekening', catatan: 'QRIS − potongan', nilai: rupiah(sesi.qrisBersih(r))),
                  const GarisTipis(),
                  BarisNilai(label: 'Total keseluruhan', catatan: 'Seharusnya di laci + QRIS bersih', nilai: rupiah(sesi.totalKeseluruhan(r)), tebal: true),
                ],
              ],
            ),
          ),
          if (sesi.catatan.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.lg),
            const JudulSeksi(ikon: Ikon.edit_outlined, teks: 'Catatan kasir'),
            const SizedBox(height: AppSpacing.md),
            AppCard(child: Text(sesi.catatan, style: AppText.body.copyWith(color: AppColors.ink))),
          ],
        ],
      ),
    );
  }
}

/// Nominal cepat di dialog Buka Kasir: nilai + label chip.
const _chipNominalBukaKasir = <(int, String)>[
  (100000, 'Rp 100K'),
  (200000, 'Rp 200K'),
  (500000, 'Rp 500K'),
  (1000000, 'Rp 1M'),
];

/// Buka Kasir (v0.43.0 dari contoh Kasaba; v0.49.0 jadi
/// HALAMAN PENUH). Semula dialog di tengah layar — dua kali
/// dilebarkan (v0.47.0, v0.48.0) tapi tetap terasa sempit,
/// kata Adnan: "jadikan 1 halaman aja, jangan popup".
/// Isinya sama: ikon jam dalam lingkaran emerald, judul
/// "Kasir Belum Dibuka", nama kasir opsional, kotak nominal
/// besar yang bisa diketuk untuk mengetik sendiri, chip
/// nominal cepat, tombol Buka Kasir, dan tautan ke halaman
/// Sesi Kasir. Halaman bisa ditutup tanpa membuka kasir —
/// penjualan tanpa sesi tetap boleh (aturan lama: tanpa
/// sesi hanya peringatan, tidak pernah diblokir).
///
/// Nama fungsi dipertahankan dari masa dialog supaya
/// pemanggil (kepala Kasir, halaman Sesi Kasir) tidak
/// berubah.
///
/// [onLihatSesi] dipanggil sesudah halaman ditutup bila
/// kasir mengetuk tautan "Lihat sesi kasir yang aktif".
/// Boleh null (mis. dibuka dari halaman Sesi Kasir
/// sendiri) — tautannya tetap menutup halaman ini dan
/// memperlihatkan halaman itu, jadi tidak pernah jadi
/// tautan mati.
Future<void> showBukaKasirDialog(
  BuildContext context, {
  required void Function(String namaKasir, int modalAwal) onBuka,
  VoidCallback? onLihatSesi,
  String? namaTerkunci,
}) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => BukaKasirScreen(onBuka: onBuka, onLihatSesi: onLihatSesi, namaTerkunci: namaTerkunci),
    ),
  );
}

/// Halaman penuh Buka Kasir (v0.49.0).
class BukaKasirScreen extends StatefulWidget {
  const BukaKasirScreen({super.key, required this.onBuka, this.onLihatSesi, this.namaTerkunci});

  final void Function(String namaKasir, int modalAwal) onBuka;
  final VoidCallback? onLihatSesi;

  /// Nama kasir yang sedang login (v0.50.0): terisi = nama
  /// terkunci, tidak bisa diketik bebas — sesi tercatat atas
  /// nama kasir yang login. Null = kolom nama bebas seperti
  /// sebelumnya (login kasir tidak aktif).
  final String? namaTerkunci;

  @override
  State<BukaKasirScreen> createState() => _BukaKasirScreenState();
}

class _BukaKasirScreenState extends State<BukaKasirScreen> {
  final namaCtrl = TextEditingController();
  final modalCtrl = TextEditingController();

  @override
  void dispose() {
    namaCtrl.dispose();
    modalCtrl.dispose();
    super.dispose();
  }

  int bacaModal() => int.tryParse(modalCtrl.text.replaceAll('.', '')) ?? 0;

  @override
  Widget build(BuildContext context) {
    final modal = bacaModal();
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Ikon.close),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text('Buka Kasir'),
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.xl, AppSpacing.lg, AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 84,
                      height: 84,
                      decoration: BoxDecoration(color: AppColors.accentSoft, shape: BoxShape.circle),
                      child: Center(
                        child: Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(color: AppColors.accent, shape: BoxShape.circle),
                          child: const Icon(Ikon.schedule_outlined, color: Colors.white, size: 30),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text('Kasir Belum Dibuka', textAlign: TextAlign.center, style: AppText.pageTitle.copyWith(color: AppColors.ink)),
                  const SizedBox(height: AppSpacing.xs),
                  Text('Buka kasir untuk mulai transaksi', textAlign: TextAlign.center, style: AppText.body.copyWith(color: AppColors.muted)),
                  const SizedBox(height: AppSpacing.xl),
                  if (widget.namaTerkunci != null) ...[
                    const FormLabel('Nama kasir'),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
                      decoration: BoxDecoration(color: AppColors.track, borderRadius: BorderRadius.circular(AppRadius.md)),
                      child: Row(
                        children: [
                          Icon(Ikon.person_outline, size: 20, color: AppColors.accentDark),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Text(widget.namaTerkunci!, style: AppText.body.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink)),
                          ),
                          Text('Sesuai login', style: AppText.caption.copyWith(color: AppColors.muted)),
                        ],
                      ),
                    ),
                  ] else ...[
                    const FormLabel('Nama kasir (boleh kosong)'),
                    TextField(
                      controller: namaCtrl,
                      decoration: const InputDecoration(hintText: 'Nama kasir'),
                      textInputAction: TextInputAction.next,
                    ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  // Kotak nominal besar: "Rp" tetap + kolom
                  // ketik tanpa garis di sebelahnya; ketuk
                  // kotak = fokus ke kolom (seluruh kotak
                  // adalah permukaan TextField lewat Row ini).
                  Container(
                    decoration: BoxDecoration(color: AppColors.track, borderRadius: BorderRadius.circular(AppRadius.md)),
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.lg),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text('Rp ', style: AppText.hero.copyWith(color: AppColors.accent)),
                        Flexible(
                          child: IntrinsicWidth(
                            child: TextField(
                              controller: modalCtrl,
                              keyboardType: TextInputType.number,
                              inputFormatters: const [ThousandsFormatter()],
                              style: AppText.hero.copyWith(color: AppColors.accent),
                              decoration: InputDecoration(
                                isCollapsed: true,
                                filled: false,
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                errorBorder: InputBorder.none,
                                focusedErrorBorder: InputBorder.none,
                                hintText: '0',
                                hintStyle: AppText.hero.copyWith(color: AppColors.accent.withValues(alpha: 0.4)),
                                contentPadding: EdgeInsets.zero,
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      for (var i = 0; i < _chipNominalBukaKasir.length; i++) ...[
                        if (i > 0) const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: _ChipNominalBukaKasir(
                            label: _chipNominalBukaKasir[i].$2,
                            terpilih: modal == _chipNominalBukaKasir[i].$1,
                            onTap: () {
                              modalCtrl.text = ThousandsFormatter.format(_chipNominalBukaKasir[i].$1);
                              setState(() {});
                            },
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  PrimaryButton(
                    label: 'Buka Kasir',
                    icon: Ikon.lock_open_outlined,
                    onPressed: () {
                      widget.onBuka(widget.namaTerkunci ?? namaCtrl.text.trim(), bacaModal());
                      Navigator.of(context).maybePop();
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextButton.icon(
                    onPressed: () {
                      Navigator.of(context).pop();
                      widget.onLihatSesi?.call();
                    },
                    icon: const Icon(Ikon.history, size: 18),
                    label: const Text('Lihat sesi kasir yang aktif'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ChipNominalBukaKasir extends StatelessWidget {
  const _ChipNominalBukaKasir({required this.label, required this.terpilih, required this.onTap});
  final String label;
  final bool terpilih;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        customBorder: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.pill)),
        child: Ink(
          decoration: BoxDecoration(
            color: terpilih ? AppColors.accent : AppColors.accentSoft,
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          child: SizedBox(
            height: 44,
            child: Center(
              child: Text(
                label,
                style: AppText.small.copyWith(fontWeight: FontWeight.w700, color: terpilih ? Colors.white : AppColors.accentDark),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Lembar Tutup Kasir: ringkasan sesi + hitung fisik.
/// Pengeluaran dari laci terisi awal dari pengeluaran
/// tercatat; kasir boleh membetulkan (mis. ada yang dibayar
/// lewat transfer). Selisih tampil langsung saat mengetik.
///
/// QRIS ikut terkalkulasi di bagian bawah (v0.59.0,
/// permintaan klien 20 Des): isian Potongan QRIS terisi
/// awal perkiraan 0,7% penjualan QRIS (bebas diubah/
/// dikosongkan), QRIS bersih masuk rekening, dan Total
/// keseluruhan = seharusnya di laci + QRIS bersih.
/// Selisih tetap murni soal uang tunai di laci. Bila
/// penjualan QRIS Rp0, bagian QRIS disembunyikan supaya
/// lembar tetap ringkas.
Future<void> showTutupKasirSheet(
  BuildContext context, {
  required SesiKasir sesi,
  required RingkasanSesi ringkasan,
  required bool Function(int tunaiFisik, int pengeluaranLaci, int potonganQris, String catatan) onTutup,
  Future<String?> Function(SesiKasir sesi, RingkasanSesi ringkasan)? onCetakLaporan,
}) async {
  final fisikCtrl = TextEditingController();
  final keluarCtrl = TextEditingController(text: ThousandsFormatter.format(ringkasan.totalPengeluaran));
  final potonganCtrl = TextEditingController(
    text: ringkasan.totalQris > 0 ? ThousandsFormatter.format(perkiraanPotonganQris(ringkasan.totalQris)) : '',
  );
  final catatanCtrl = TextEditingController();
  String? error;
  var simpanDitekan = false;
  var berhasilTutup = false;
  int? bacaRp(TextEditingController c) => int.tryParse(c.text.replaceAll('.', ''));
  await showAppSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) {
        final fisik = bacaRp(fisikCtrl);
        final keluar = bacaRp(keluarCtrl) ?? 0;
        final potongan = bacaRp(potonganCtrl) ?? 0;
        final seharusnya = sesi.modalAwal + ringkasan.totalTunai - keluar;
        final sel = fisik == null ? null : fisik - seharusnya;
        final qrisBersih = ringkasan.totalQris - potongan;
        final totalKeseluruhan = seharusnya + qrisBersih;
        return FormSheet(
          title: 'Tutup Kasir',
          errorText: error,
          saveLabel: 'Tutup Kasir',
          onSave: () {
            if (fisik == null) {
              setSheet(() => error = 'Isi dulu uang tunai hasil hitung fisik di laci.');
              return;
            }
            simpanDitekan = true;
            berhasilTutup = onTutup(fisik, keluar, potongan, catatanCtrl.text.trim());
            Navigator.of(ctx).pop();
          },
          children: [
            _barisRingkasan('Modal awal', rupiah(sesi.modalAwal)),
            _barisRingkasan('Penjualan tunai', rupiah(ringkasan.totalTunai)),
            _barisRingkasan('Penjualan QRIS', rupiah(ringkasan.totalQris)),
            _barisRingkasan('Transaksi lunas', '${ringkasan.jumlahTransaksi} transaksi'),
            const SizedBox(height: AppSpacing.lg),
            const FormLabel('Uang tunai di laci — hitung fisik (Rp)'),
            TextField(
              controller: fisikCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: const [ThousandsFormatter()],
              decoration: const InputDecoration(prefixText: 'Rp ', hintText: 'Hitung semua uang tunai di laci'),
              onChanged: (_) => setSheet(() {}),
            ),
            const SizedBox(height: AppSpacing.lg),
            const FormLabel('Pengeluaran dari laci (Rp)'),
            TextField(
              controller: keluarCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: const [ThousandsFormatter()],
              decoration: const InputDecoration(prefixText: 'Rp ', hintText: 'Terisi dari catatan pengeluaran — betulkan bila perlu'),
              onChanged: (_) => setSheet(() {}),
            ),
            if (ringkasan.totalQris > 0) ...[
              const SizedBox(height: AppSpacing.lg),
              const FormLabel('Potongan QRIS (Rp)'),
              TextField(
                controller: potonganCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: const [ThousandsFormatter()],
                decoration: const InputDecoration(prefixText: 'Rp ', hintText: 'Perkiraan 0,7% — betulkan sesuai potongan sebenarnya'),
                onChanged: (_) => setSheet(() {}),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(color: AppColors.track, borderRadius: BorderRadius.circular(AppRadius.md)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Seharusnya di laci: ${rupiah(seharusnya)}', style: AppText.body.copyWith(fontWeight: FontWeight.w600, color: AppColors.ink)),
                  const SizedBox(height: AppSpacing.xs),
                  // Rumus lengkapnya ditampilkan (v0.33.0,
                  // keluhan klien: hasil akhir terasa janggal
                  // karena angka modal & pengeluaran tidak
                  // kelihatan asalnya).
                  Text(
                    'Modal ${rupiah(sesi.modalAwal)} + tunai ${rupiah(ringkasan.totalTunai)} − pengeluaran ${rupiah(keluar)}',
                    style: AppText.caption.copyWith(color: AppColors.muted),
                  ),
                  if (ringkasan.totalPengeluaran > 0 && keluar == 0) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Catatan pengeluaran sesi ini ${rupiah(ringkasan.totalPengeluaran)}, tapi kolom pengeluaran dikosongkan — uang itu dianggap tidak keluar dari laci.',
                      style: AppText.caption.copyWith(color: AppColors.warning, fontWeight: FontWeight.w600),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    sel == null
                        ? 'Selisih laci tampil setelah uang fisik diisi.'
                        : (sel == 0 ? 'Selisih laci: Pas — tidak ada selisih.' : (sel > 0 ? 'Selisih laci: Lebih ${rupiah(sel)}' : 'Selisih laci: Kurang ${rupiah(-sel)}')),
                    style: AppText.body.copyWith(
                      fontWeight: FontWeight.w700,
                      color: sel == null ? AppColors.muted : (sel == 0 ? AppColors.accentDark : (sel > 0 ? AppColors.warning : AppColors.danger)),
                    ),
                  ),
                  if (ringkasan.totalQris > 0) ...[
                    const SizedBox(height: AppSpacing.md),
                    const GarisTipis(),
                    const SizedBox(height: AppSpacing.md),
                    Text('QRIS bersih masuk rekening: ${rupiah(qrisBersih)}', style: AppText.body.copyWith(fontWeight: FontWeight.w600, color: AppColors.ink)),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'QRIS ${rupiah(ringkasan.totalQris)} − potongan ${rupiah(potongan)}',
                      style: AppText.caption.copyWith(color: AppColors.muted),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text('Total keseluruhan: ${rupiah(totalKeseluruhan)}', style: AppText.body.copyWith(fontWeight: FontWeight.w800, color: AppColors.ink)),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Seharusnya di laci ${rupiah(seharusnya)} + QRIS bersih ${rupiah(qrisBersih)}',
                      style: AppText.caption.copyWith(color: AppColors.muted),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            const FormLabel('Catatan (boleh kosong)'),
            TextField(
              controller: catatanCtrl,
              decoration: const InputDecoration(hintText: 'Mis. selisih karena uang jatuh, dsb.'),
              maxLines: 2,
            ),
          ],
        );
      },
    ),
  );
  disposeControllersLater([fisikCtrl, keluarCtrl, potonganCtrl, catatanCtrl]);
  // Lembar sukses (v0.44.0): hanya bila sesi BENAR-BENAR
  // tertutup di daftar terbaru shell (v0.55.0) — bukan
  // sekadar objek sesi yang dipegang lembar ini, yang bisa
  // jadi objek yatim sesudah sinkron mengganti daftar sesi
  // selagi lembar terbuka (kejadian video 19 Des: lembar
  // sukses muncul tapi sesi tetap terbuka).
  if (simpanDitekan && !berhasilTutup && context.mounted) {
    tampilToast(
      context,
      'Sesi ini sudah tertutup — mungkin baru ditutup dari perangkat lain. Tidak ada yang diubah.',
      icon: Ikon.warning_amber_outlined,
      warna: AppColors.warning,
      durasi: const Duration(seconds: 5),
    );
  }
  if (onCetakLaporan != null && berhasilTutup && context.mounted) {
    await showKasirDitutupSheet(
      context,
      sesi: sesi,
      ringkasan: ringkasan,
      onCetak: () => onCetakLaporan(sesi, ringkasan),
    );
  }
}

/// Lembar sukses sesudah Tutup Kasir (v0.44.0 — contoh
/// aplikasi Kasaba yang dikirim Adnan 2026-12-10): centang
/// putih dalam lingkaran emerald, judul "Kasir Ditutup",
/// dua angka ringkasan sesi (Penjualan & Transaksi, dari
/// [ringkasan] yang sama dengan lembar Tutup Kasir),
/// tombol "Cetak Laporan" lewat jalur cetak yang sudah
/// ada, dan tautan "Lewati". Bisa ditutup juga dengan
/// ketuk di luar / geser ke bawah (bawaan showAppSheet).
Future<void> showKasirDitutupSheet(
  BuildContext context, {
  required SesiKasir sesi,
  required RingkasanSesi ringkasan,
  required Future<String?> Function() onCetak,
}) {
  return showAppSheet<void>(
    context: context,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.lg, AppSpacing.xl, AppSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(color: AppColors.accentSoft, shape: BoxShape.circle),
              child: Center(
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(color: AppColors.accent, shape: BoxShape.circle),
                  child: const Icon(Ikon.check, color: Colors.white, size: 30),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Kasir Ditutup', textAlign: TextAlign.center, style: AppText.pageTitle.copyWith(color: AppColors.ink)),
          const SizedBox(height: AppSpacing.xl),
          Row(
            children: [
              Expanded(
                child: Column(
                  children: [
                    Text(rupiah(ringkasan.totalPenjualan), style: AppText.pageTitle.copyWith(color: AppColors.ink)),
                    const SizedBox(height: AppSpacing.xs),
                    Text('Penjualan', style: AppText.caption.copyWith(color: AppColors.muted)),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  children: [
                    Text('${ringkasan.jumlahTransaksi}', style: AppText.pageTitle.copyWith(color: AppColors.ink)),
                    const SizedBox(height: AppSpacing.xs),
                    Text('Transaksi', style: AppText.caption.copyWith(color: AppColors.muted)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          PrimaryButton(
            label: 'Cetak Laporan',
            icon: Ikon.print_outlined,
            onPressed: () async {
              Navigator.of(ctx).pop();
              final pesan = await onCetak();
              if (!context.mounted) return;
              tampilToast(
                context,
                pesan ?? 'Laporan terkirim ke printer.',
                icon: pesan == null ? Ikon.check_circle_outline : Ikon.error_outline,
              );
            },
          ),
          const SizedBox(height: AppSpacing.sm),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('Lewati', style: AppText.body.copyWith(color: AppColors.muted)),
          ),
        ],
      ),
    ),
  );
}

/// Pengingat tutup kasir (v0.50.0): sesi yang dibuka pada
/// hari SEBELUMNYA dan belum ditutup dimunculkan menonjol
/// sesudah login / aplikasi dibuka — akar keluhan berulang
/// "kasir stuck": sesi menggantung berhari-hari, Buka Kasir
/// terkunci, hitungan uang tercampur. Tombol utama langsung
/// membuka lembar Tutup Kasir yang sudah ada; "Nanti" hanya
/// menunda untuk jalan aplikasi ini (shell yang mengingat),
/// pengingat muncul lagi saat aplikasi dibuka berikutnya —
/// tidak bisa dimatikan permanen.
Future<void> showPengingatTutupKasirSheet(
  BuildContext context, {
  required SesiKasir sesi,
  required RingkasanSesi ringkasan,
  required VoidCallback onTutupSekarang,
  required VoidCallback onNanti,
}) {
  final nama = sesi.namaKasir.isEmpty ? 'Tanpa nama' : sesi.namaKasir;
  return showAppSheet<void>(
    context: context,
    isDismissible: false,
    builder: (ctx) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.lg, AppSpacing.xl, AppSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(color: AppColors.warning.withValues(alpha: 0.14), shape: BoxShape.circle),
              child: Center(
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(color: AppColors.warning, shape: BoxShape.circle),
                  child: const Icon(Ikon.warning_amber_outlined, color: Colors.white, size: 30),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Kasir Belum Ditutup', textAlign: TextAlign.center, style: AppText.pageTitle.copyWith(color: AppColors.ink)),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Kasir $nama dari ${labelTgl(sesi.dibukaPada)} jam ${SesiKasirScreen.teksJam(sesi.dibukaPada)} belum ditutup. '
            'Selama belum ditutup, kasir hari ini tidak bisa dibuka dan hitungan uangnya tercampur.',
            textAlign: TextAlign.center,
            style: AppText.body.copyWith(color: AppColors.muted),
          ),
          const SizedBox(height: AppSpacing.xl),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(color: AppColors.track, borderRadius: BorderRadius.circular(AppRadius.md)),
            child: Column(
              children: [
                _barisRingkasan('Modal awal', rupiah(sesi.modalAwal)),
                _barisRingkasan('Penjualan sesi ini', rupiah(ringkasan.totalPenjualan)),
                _barisRingkasan('Transaksi lunas', '${ringkasan.jumlahTransaksi} transaksi'),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          PrimaryButton(
            label: 'Tutup Kasir Sekarang',
            icon: Ikon.lock_outlined,
            onPressed: () {
              Navigator.of(ctx).pop();
              onTutupSekarang();
            },
          ),
          const SizedBox(height: AppSpacing.sm),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              onNanti();
            },
            child: Text('Nanti', style: AppText.body.copyWith(color: AppColors.muted)),
          ),
        ],
      ),
    ),
  );
}

Widget _barisRingkasan(String label, String nilai) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(label, style: AppText.body.copyWith(color: AppColors.muted))),
          Text(nilai, style: AppText.body.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink)),
        ],
      ),
    );
