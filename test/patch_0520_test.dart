// Patch v0.52.0 — pembagian role Owner/Kasir (disetujui
// Adnan 2026-12-18).
//
// Yang dikunci tes ini:
// 1. Akun lama tanpa field peran terbaca sebagai Kasir;
//    peran ikut round-trip JSON + gabung sinkron extras
//    (dirty-ID mempertahankan peran lokal).
// 2. Akun pertama dipaksa Owner; Owner terakhir tidak bisa
//    dihapus/diturunkan; akun yang sedang login tidak bisa
//    menghapus/menurunkan dirinya.
// 3. Tanpa akun: semua halaman terlihat seperti sekarang.
// 4. Login kasir: Laporan/HPP/pintasan Owner hilang, tombol
//    kelola Produk/Stok hilang, Pengaturan versi terbatas
//    (Warna Tema + Printer terjangkau), gerbang PIN pemilik
//    lama tidak menghalangi halaman Kasir.
// 5. Login owner: semua terlihat.
// 6. Batal transaksi sebagai kasir minta PIN Owner: salah
//    ditolak + transaksi utuh, benar berhasil. Sebagai owner
//    langsung tanpa PIN tambahan.
// 7. Ganti akun Owner→Kasir saat di halaman HPP pulang ke
//    Beranda.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:avoera_pos/data.dart';
import 'package:avoera_pos/main.dart';
import 'package:avoera_pos/sync.dart';
import 'package:avoera_pos/widgets.dart';
import 'package:avoera_pos/screens/kasir_screen.dart';
import 'package:avoera_pos/screens/kelola_kasir_screen.dart';
import 'package:avoera_pos/screens/login_kasir_screen.dart';
import 'package:avoera_pos/screens/onboarding_screen.dart' show hashPin;
import 'package:avoera_pos/screens/warna_tema_screen.dart';

Future<void> _muatFont() async {
  const dir = '/home/hatch/tools/flutter/bin/cache/artifacts/material_fonts';
  final roboto = FontLoader('Roboto');
  for (final f in ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf', 'Roboto-Black.ttf']) {
    final bytes = await File('$dir/$f').readAsBytes();
    roboto.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await roboto.load();
  final icons = FontLoader('MaterialIcons');
  final iconBytes = await File('$dir/MaterialIcons-Regular.otf').readAsBytes();
  icons.addFont(Future.value(ByteData.view(iconBytes.buffer)));
  await icons.load();
  final jakarta = FontLoader('Plus Jakarta Sans');
  for (final f in ['PlusJakartaSans-Regular.ttf', 'PlusJakartaSans-Medium.ttf', 'PlusJakartaSans-SemiBold.ttf', 'PlusJakartaSans-Bold.ttf', 'PlusJakartaSans-ExtraBold.ttf']) {
    jakarta.addFont(Future.value(ByteData.view((await File('/home/hatch/workspace/projects/avoera-pos/assets/fonts/$f').readAsBytes()).buffer)));
  }
  await jakarta.load();
  final lucide = FontLoader('Lucide');
  final lucideBytes = await File('/home/hatch/workspace/projects/avoera-pos/assets/fonts/Lucide.ttf').readAsBytes();
  lucide.addFont(Future.value(ByteData.view(lucideBytes.buffer)));
  await lucide.load();
}

/// Owner "Bang" PIN 1111 + Kasir "Della" PIN 1234.
String _akunJson() => jsonEncode([
      {'id': 'k-bang', 'nama': 'Bang', 'pinHash': hashPin('1111'), 'peran': 'owner'},
      {'id': 'k-della', 'nama': 'Della', 'pinHash': hashPin('1234'), 'peran': 'kasir'},
    ]);

String _txJson() {
  final now = DateTime.now().toIso8601String();
  return jsonEncode([
    {'id': 'A-9001', 'total': 25000, 'method': 'Tunai', 'at': now, 'items': 1, 'branchId': 'c1', 'status': 'Lunas', 'namaKasir': 'Della'},
    {'id': 'A-9002', 'total': 30000, 'method': 'Tunai', 'at': now, 'items': 1, 'branchId': 'c1', 'status': 'Lunas', 'namaKasir': 'Della'},
  ]);
}

Future<void> _login(WidgetTester tester, String nama, String pin) async {
  await tester.tap(find.text(nama));
  await tester.pumpAndSettle();
  for (final d in pin.split('')) {
    await tester.tap(find.text(d));
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

Future<void> _bukaAplikasi(WidgetTester tester, {bool denganAkun = true, bool pinPemilikLama = false}) async {
  SharedPreferences.setMockInitialValues({
    'avoera.settings.v1': jsonEncode({'onboarded': true, if (pinPemilikLama) 'pinHash': hashPin('9999')}),
    if (denganAkun) 'avoera.kasir.v1': _akunJson(),
    'avoera.tx.v1': _txJson(),
  });
  tester.view.physicalSize = const Size(1280, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const KasirFnbApp());
  await tester.pumpAndSettle();
}

Future<List<Map<String, dynamic>>> _txTersimpan() async {
  final prefs = await SharedPreferences.getInstance();
  return (jsonDecode(prefs.getString('avoera.tx.v1')!) as List).cast<Map<String, dynamic>>();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await _muatFont();
  });

  // Pemeriksaan SSO (v0.55.0) tidak menyentuh jaringan di
  // tes lama: awan dianggap tak terjangkau, login memakai
  // catatan lokal (kosong = bebas).
  setUp(() {
    jahitanTarikCatatanLogin = (_) async => null;
  });
  tearDown(() {
    jahitanTarikCatatanLogin = null;
  });

  // ---------- Model & aturan murni ----------

  test('JSON akun lama tanpa peran = kasir; peran round-trip', () {
    final lama = AkunKasir.fromJson({'id': 'k1', 'nama': 'Della', 'pinHash': 'abc'});
    expect(lama.peran, 'kasir');
    expect(lama.isOwner, isFalse);

    final owner = AkunKasir(id: 'k2', nama: 'Bang', pinHash: 'x', peran: 'owner');
    expect(AkunKasir.fromJson(owner.toJson()).peran, 'owner');
    expect(AkunKasir(id: 'k3', nama: 'Aneh', pinHash: 'x', peran: 'aneh').peran, 'kasir',
        reason: 'nilai peran tak dikenal jatuh ke kasir');
  });

  test('perlindungan owner terakhir & akun login (fungsi murni)', () {
    final owner = AkunKasir(id: 'o1', nama: 'Bang', pinHash: 'x', peran: 'owner');
    final kasir = AkunKasir(id: 'k1', nama: 'Della', pinHash: 'y');
    final daftar = [owner, kasir];

    expect(alasanTolakHapusAkun(daftar, owner), contains('Owner satu-satunya'));
    expect(alasanTolakHapusAkun(daftar, kasir), isNull);
    expect(alasanTolakUbahPeran(daftar, owner, 'kasir'), contains('Owner satu-satunya'));
    expect(alasanTolakUbahPeran(daftar, kasir, 'owner'), isNull, reason: 'naik jadi owner selalu boleh');

    final owner2 = AkunKasir(id: 'o2', nama: 'Sari', pinHash: 'z', peran: 'owner');
    final dua = [owner, owner2];
    expect(alasanTolakHapusAkun(dua, owner, loginId: 'o2'), isNull, reason: 'ada owner lain, boleh');
    expect(alasanTolakHapusAkun(dua, owner, loginId: 'o1'), contains('sedang login'));
    expect(alasanTolakUbahPeran(dua, owner, 'kasir', loginId: 'o1'), contains('sedang login'));
    expect(alasanTolakUbahPeran(dua, owner, 'kasir', loginId: 'o2'), isNull);
  });

  test('pinOwnerCocok hanya menerima PIN akun Owner', () {
    final daftar = [
      AkunKasir(id: 'o1', nama: 'Bang', pinHash: hashPin('1111'), peran: 'owner'),
      AkunKasir(id: 'k1', nama: 'Della', pinHash: hashPin('1234')),
    ];
    expect(pinOwnerCocok(daftar, hashPin('1111')), isTrue);
    expect(pinOwnerCocok(daftar, hashPin('1234')), isFalse, reason: 'PIN kasir sendiri tidak lolos');
    expect(pinOwnerCocok(daftar, hashPin('0000')), isFalse);
    expect(adaOwnerAkun([daftar.last]), isFalse);
  });

  test('gabungEkstra: peran ikut sinkron, dirty-ID mempertahankan peran lokal', () {
    final lokal = DataEkstra(kasir: [AkunKasir(id: 'k1', nama: 'Bang', pinHash: 'h1', peran: 'owner')]);
    final server = DataEkstra(kasir: [
      AkunKasir(id: 'k1', nama: 'Bang', pinHash: 'h1'), // salinan lama: kasir
      AkunKasir(id: 'k2', nama: 'Della', pinHash: 'h2', peran: 'owner'),
    ]);
    final gabKotor = gabungEkstra(lokal: lokal, server: server, dikenal: const {}, strukKotor: false, draftKotor: false, kotor: {
      'x:kasir': {'k1'}
    });
    expect(gabKotor.kasir.firstWhere((k) => k.id == 'k1').peran, 'owner', reason: 'edit peran lokal menang');
    expect(gabKotor.kasir.firstWhere((k) => k.id == 'k2').peran, 'owner', reason: 'peran dari server masuk');

    final pulang = DataEkstra.fromJson(gabKotor.toJson());
    expect(pulang.kasir.map((k) => k.peran), ['owner', 'owner']);
  });

  // ---------- Kelola Kasir (widget) ----------

  testWidgets('KelolaKasir: akun pertama dipaksa Owner, akun kedua bisa Kasir', (tester) async {
    final daftar = <AkunKasir>[];
    await tester.pumpWidget(MaterialApp(
      home: KelolaKasirScreen(kasir: daftar, onTambah: daftar.add, onUbah: (_) {}, onHapus: daftar.remove),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(PrimaryButton, 'Tambah Kasir'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Akun pertama wajib Owner'), findsOneWidget);
    // Chip Kasir nonaktif untuk akun pertama.
    await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.text('Kasir')));
    await tester.pumpAndSettle();
    final kolom = find.descendant(of: find.byType(BottomSheet), matching: find.byType(TextField));
    await tester.enterText(kolom.at(0), 'Bang');
    await tester.enterText(kolom.at(1), '1111');
    await tester.enterText(kolom.at(2), '1111');
    await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.widgetWithText(PrimaryButton, 'Tambah Kasir')));
    await tester.pumpAndSettle();
    expect(daftar.single.peran, 'owner');
    expect(find.text('Owner · Login PIN 4 angka'), findsOneWidget);

    await tester.tap(find.widgetWithText(PrimaryButton, 'Tambah Kasir'));
    await tester.pumpAndSettle();
    final kolom2 = find.descendant(of: find.byType(BottomSheet), matching: find.byType(TextField));
    await tester.enterText(kolom2.at(0), 'Della');
    await tester.enterText(kolom2.at(1), '1234');
    await tester.enterText(kolom2.at(2), '1234');
    await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.widgetWithText(PrimaryButton, 'Tambah Kasir')));
    await tester.pumpAndSettle();
    expect(daftar.length, 2);
    expect(daftar.last.peran, 'kasir');
    expect(find.text('Kasir · Login PIN 4 angka'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('KelolaKasir: owner terakhir & akun login tidak bisa dihapus/diturunkan', (tester) async {
    final owner = AkunKasir(id: 'o1', nama: 'Bang', pinHash: hashPin('1111'), peran: 'owner');
    final kasir = AkunKasir(id: 'k1', nama: 'Della', pinHash: hashPin('1234'));
    final daftar = [owner, kasir];
    await tester.pumpWidget(MaterialApp(
      home: KelolaKasirScreen(
        kasir: daftar,
        onTambah: daftar.add,
        onUbah: (_) {},
        onHapus: daftar.remove,
        akunLoginId: 'o1',
      ),
    ));
    await tester.pumpAndSettle();

    // Hapus owner terakhir (sekaligus yang login) ditolak.
    await tester.tap(find.byTooltip('Hapus kasir').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('sedang login'), findsOneWidget);
    expect(daftar.length, 2);
    await tester.pump(const Duration(seconds: 5));

    // Turunkan diri sendiri ditolak di formulir.
    await tester.tap(find.byTooltip('Ubah kasir').first);
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.text('Kasir')));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.widgetWithText(PrimaryButton, 'Simpan')));
    await tester.pumpAndSettle();
    expect(find.textContaining('sedang login'), findsOneWidget);
    expect(owner.peran, 'owner');
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 600));
  });

  // ---------- Aplikasi penuh ----------

  testWidgets('tanpa akun: semua halaman terlihat seperti sekarang', (tester) async {
    await _bukaAplikasi(tester, denganAkun: false);
    expect(find.byType(LoginKasirScreen), findsNothing);
    expect(find.text('Laporan'), findsWidgets);
    expect(find.text('HPP & Margin'), findsWidgets);
    expect(find.text('Profil Usaha'), findsOneWidget);
  });

  testWidgets('login kasir: halaman & aksi Owner hilang, Warna Tema + Printer terjangkau', (tester) async {
    await _bukaAplikasi(tester, pinPemilikLama: true);
    await _login(tester, 'Della', '1234');

    // Beranda + sidebar: tidak ada Laporan/HPP/pintasan Owner.
    expect(find.text('Penjualan hari ini'), findsOneWidget);
    expect(find.text('Laporan'), findsNothing);
    expect(find.text('HPP & Margin'), findsNothing);
    expect(find.text('Atur Stok'), findsNothing);
    expect(find.text('Profil Usaha'), findsNothing);
    expect(find.text('Status Sinkronisasi'), findsNothing);
    expect(find.text('PIN Kasir'), findsNothing);

    // Halaman Kasir tidak dihalangi gerbang PIN pemilik lama.
    await tester.tap(find.text('Kasir').first);
    await tester.pumpAndSettle();
    expect(find.byType(KasirScreen), findsOneWidget);

    // Produk lihat saja: tidak ada tambah/edit harga massal.
    await tester.tap(find.text('Produk').first);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Tambah Produk'), findsNothing);
    await tester.tap(find.byTooltip('Pilihan produk'));
    await tester.pumpAndSettle();
    expect(find.text('Edit Harga Massal'), findsNothing);
    expect(find.text('Ekspor Data'), findsNothing);
    expect(find.text('Kelola Kategori'), findsNothing);
    expect(find.text('Tampilkan Bahan Baku'), findsOneWidget);
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();

    // Stok Bahan lihat saja: tidak ada barang masuk/opname/tambah.
    await tester.tap(find.text('Stok Bahan').first);
    await tester.pumpAndSettle();
    expect(find.text('Barang Masuk'), findsNothing);
    expect(find.text('Opname'), findsNothing);
    expect(find.byTooltip('Tambah Bahan'), findsNothing);
    expect(find.byTooltip('Bagikan / ekspor'), findsNothing);

    // Pengaturan versi terbatas.
    await tester.tap(find.text('Pengaturan').first);
    await tester.pumpAndSettle();
    expect(find.text('Warna Tema'), findsOneWidget);
    expect(find.text('Printer'), findsOneWidget);
    expect(find.text('Sesi Kasir'), findsOneWidget);
    expect(find.text('Ganti Kasir'), findsWidgets);
    expect(find.text('Kelola Kasir'), findsNothing);
    expect(find.text('Biaya Layanan'), findsNothing);
    expect(find.text('Struk & Printer'), findsNothing);
    expect(find.textContaining('Versi 0.62.0'), findsOneWidget);

    // Warna Tema benar-benar bisa dibuka kasir.
    await tester.tap(find.text('Warna Tema'));
    await tester.pumpAndSettle();
    expect(find.byType(WarnaTemaScreen), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
  });

  testWidgets('login owner: semua halaman terlihat', (tester) async {
    await _bukaAplikasi(tester);
    await _login(tester, 'Bang', '1111');
    expect(find.text('Laporan'), findsWidgets);
    expect(find.text('HPP & Margin'), findsWidgets);
    expect(find.text('Profil Usaha'), findsOneWidget);

    await tester.tap(find.text('Pengaturan').first);
    await tester.pumpAndSettle();
    expect(find.text('Kelola Kasir'), findsOneWidget);
    expect(find.text('Biaya Layanan'), findsOneWidget);
  });

  testWidgets('batal transaksi sebagai kasir: PIN Owner salah ditolak, benar berhasil', (tester) async {
    await _bukaAplikasi(tester);
    await _login(tester, 'Della', '1234');

    await tester.tap(find.text('Transaksi').first);
    await tester.pumpAndSettle();
    expect(find.text('Laporan Penjualan'), findsOneWidget);
    expect(find.byTooltip('Bagikan / ekspor'), findsNothing, reason: 'ekspor riwayat khusus Owner');

    await tester.tap(find.textContaining('A-9001'));
    await tester.pumpAndSettle();
    expect(find.text('Detail Transaksi'), findsOneWidget);
    await tester.ensureVisible(find.text('Batalkan Transaksi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Batalkan Transaksi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ya, Batalkan'));
    await tester.pumpAndSettle();

    // Dialog PIN Owner muncul.
    expect(find.text('PIN Owner'), findsOneWidget);
    final kolomPin = find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField));
    await tester.enterText(kolomPin, '9999');
    await tester.tap(find.text('Lanjutkan'));
    await tester.pumpAndSettle();
    expect(find.text('PIN Owner salah — transaksi tidak berubah.'), findsOneWidget);
    expect((await _txTersimpan()).first['status'], 'Lunas', reason: 'PIN salah: transaksi utuh');

    await tester.enterText(kolomPin, '1111');
    await tester.tap(find.text('Lanjutkan'));
    await tester.pumpAndSettle();
    expect(find.text('Laporan Penjualan'), findsOneWidget);
    expect((await _txTersimpan()).first['status'], 'Batal');
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('batal transaksi sebagai owner: langsung tanpa PIN tambahan', (tester) async {
    await _bukaAplikasi(tester);
    await _login(tester, 'Bang', '1111');

    await tester.tap(find.text('Transaksi').first);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Bagikan / ekspor'), findsOneWidget);
    await tester.tap(find.textContaining('A-9002'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Refund Transaksi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Refund Transaksi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ya, Refund'));
    await tester.pumpAndSettle();
    expect(find.text('PIN Owner'), findsNothing);
    expect(find.text('Laporan Penjualan'), findsOneWidget);
    expect((await _txTersimpan()).last['status'], 'Refund');
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('ganti akun Owner→Kasir saat di HPP pulang ke Beranda', (tester) async {
    await _bukaAplikasi(tester);
    await _login(tester, 'Bang', '1111');

    await tester.tap(find.text('HPP & Margin').first);
    await tester.pumpAndSettle();
    expect(find.text('Penjualan hari ini'), findsNothing);

    await tester.ensureVisible(find.text('Ganti Kasir · Bang'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ganti Kasir · Bang'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginKasirScreen), findsOneWidget);

    await _login(tester, 'Della', '1234');
    expect(find.text('Penjualan hari ini'), findsOneWidget, reason: 'kasir tidak nyangkut di halaman HPP');
    expect(find.text('HPP & Margin'), findsNothing);
  });
}
