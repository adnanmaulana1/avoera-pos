// Patch v0.50.0 — login kasir PIN + pengingat tutup kasir
// (permintaan Adnan 2026-12-17, sesudah sesi kasir klien
// menggantung berhari-hari: Della 10–13 Des, rio sejak
// 13 Des).
//
// Yang dikunci tes ini:
// 1. Daftar kasir kosong = TIDAK ada layar login (instalasi
//    lama tidak terkunci sesudah update).
// 2. Ada kasir = layar login di awal; PIN salah ditolak
//    dengan pesan jelas, PIN benar masuk.
// 3. Nama Buka Kasir terkunci ke kasir yang login; sesi
//    menyimpan kasirId; tutup menyimpan ditutupOleh (boleh
//    beda orang dari yang membuka); transaksi tercap nama
//    kasir yang login.
// 4. Sesi yang dibuka hari sebelumnya & belum ditutup
//    memunculkan pengingat menonjol sesudah login/aplikasi
//    dibuka; sesi hari ini tidak. "Nanti" menunda untuk
//    jalan aplikasi ini saja.
// 5. Sublist ekstra 'kasir' ikut dirty-ID merge (v0.41.0):
//    edit lokal menang, yang bersih mengambil server,
//    hantu dibuang.
// 6. JSON lama tanpa field baru tetap terbaca.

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
import 'package:avoera_pos/screens/kelola_kasir_screen.dart';
import 'package:avoera_pos/screens/login_kasir_screen.dart';
import 'package:avoera_pos/screens/onboarding_screen.dart' show hashPin;
import 'package:avoera_pos/screens/pembayaran_screen.dart';
import 'package:avoera_pos/screens/sesi_kasir_screen.dart';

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

String _kasirJson() => jsonEncode([
      {'id': 'k-della', 'nama': 'Della', 'pinHash': hashPin('1234')},
    ]);

String _sesiJson(DateTime dibuka, {String nama = 'rio', int modal = 200000}) => jsonEncode([
      {
        'id': 's-gantung',
        'branchId': 'c1',
        'dibukaPada': dibuka.toIso8601String(),
        'modalAwal': modal,
        'namaKasir': nama,
        'ditutupPada': null,
        'tunaiFisik': null,
        'pengeluaranLaci': null,
        'catatan': '',
      }
    ]);

DateTime _kemarin() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day).subtract(const Duration(hours: 4));
}

Future<void> _loginDella(WidgetTester tester) async {
  await tester.tap(find.text('Della'));
  await tester.pumpAndSettle();
  for (final d in ['1', '2', '3', '4']) {
    await tester.tap(find.text(d));
    await tester.pump();
  }
  await tester.pumpAndSettle();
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

  // ---------- Model & JSON lama ----------

  test('JSON lama SesiKasir & TxRecord tanpa field baru tetap terbaca', () {
    final s = SesiKasir.fromJson({
      'id': 's1',
      'branchId': 'c1',
      'dibukaPada': '2026-12-13T18:06:06.000',
      'modalAwal': 200000,
      'namaKasir': 'rio',
      'ditutupPada': null,
      'tunaiFisik': null,
      'pengeluaranLaci': null,
      'catatan': '',
    });
    expect(s.kasirId, isNull);
    expect(s.ditutupOleh, isNull);
    expect(s.terbuka, isTrue);

    final tx = TxRecord.fromJson({
      'id': 'A-1',
      'total': 10000,
      'method': 'Tunai',
      'at': '2026-12-13T18:10:00.000',
      'items': 1,
    });
    expect(tx.namaKasir, '');

    final txBaru = TxRecord(id: 'A-2', total: 5000, method: 'Tunai', at: DateTime(2026, 12, 17), items: 1, namaKasir: 'Della');
    expect(txBaru.denganStatus('Batal').namaKasir, 'Della', reason: 'denganStatus wajib menyalin namaKasir');
    expect(TxRecord.fromJson(txBaru.toJson()).namaKasir, 'Della');

    final k = AkunKasir.fromJson({'id': 'k1', 'nama': 'Della', 'pinHash': 'abc'});
    expect(AkunKasir.fromJson(k.toJson()).nama, 'Della');
  });

  // ---------- Merge extras sublist kasir ----------

  test('gabungEkstra: sublist kasir menghormati dirty-ID & hantu', () {
    final lokal = DataEkstra(kasir: [AkunKasir(id: 'k1', nama: 'Della Baru', pinHash: 'h2')]);
    final server = DataEkstra(kasir: [
      AkunKasir(id: 'k1', nama: 'Della', pinHash: 'h1'),
      AkunKasir(id: 'k2', nama: 'Rio', pinHash: 'h3'),
    ]);
    // k1 pernah dikenal perangkat ini; k2 baru dari
    // perangkat lain (belum dikenal → bukan hantu).
    final dikenal = {
      'x:kasir': {'k1'}
    };

    // k1 berubah lokal (kotor) → lokal menang; k2 dari server masuk.
    final gabKotor = gabungEkstra(lokal: lokal, server: server, dikenal: dikenal, strukKotor: false, draftKotor: false, kotor: {
      'x:kasir': {'k1'}
    });
    expect(gabKotor.kasir.firstWhere((k) => k.id == 'k1').nama, 'Della Baru');
    expect(gabKotor.kasir.length, 2);

    // Tanpa kotor → server menang untuk id yang sama.
    final gabBersih = gabungEkstra(lokal: lokal, server: server, dikenal: dikenal, strukKotor: false, draftKotor: false);
    expect(gabBersih.kasir.firstWhere((k) => k.id == 'k1').nama, 'Della');

    // Dihapus di sini (pernah dikenal, tidak ada di lokal) → hantu dibuang.
    final gabHantu = gabungEkstra(lokal: DataEkstra(), server: server, dikenal: {
      'x:kasir': {'k1', 'k2'}
    }, strukKotor: false, draftKotor: false);
    expect(gabHantu.kasir, isEmpty);

    // Belum pernah dikenal → kasir baru dari perangkat lain masuk.
    final gabBaru = gabungEkstra(lokal: DataEkstra(), server: server, dikenal: const {}, strukKotor: false, draftKotor: false);
    expect(gabBaru.kasir.length, 2);
  });

  test('ekstraKotorDariSnapshot & dikenalEkstra mencakup kasir; blob lama tanpa kasir = kosong', () {
    final snapshot = DataEkstra(kasir: [AkunKasir(id: 'k1', nama: 'Della', pinHash: 'h1')]);
    final lokal = DataEkstra(kasir: [
      AkunKasir(id: 'k1', nama: 'Della Baru', pinHash: 'h1'),
      AkunKasir(id: 'k2', nama: 'Rio', pinHash: 'h3'),
    ]);
    final kotor = ekstraKotorDariSnapshot(lokal: lokal, snapshot: snapshot);
    expect(kotor['x:kasir'], {'k1', 'k2'});
    expect(dikenalEkstra(lokal)['x:kasir'], {'k1', 'k2'});

    expect(DataEkstra.fromJson(const {}).kasir, isEmpty);
    final pulang = DataEkstra.fromJson(lokal.toJson());
    expect(pulang.kasir.map((k) => k.nama), ['Della Baru', 'Rio']);
  });

  // ---------- Layar login (widget) ----------

  testWidgets('LoginKasirScreen: PIN salah ditolak, PIN benar masuk', (tester) async {
    AkunKasir? masuk;
    await tester.pumpWidget(MaterialApp(
      home: LoginKasirScreen(
        kasir: [
          AkunKasir(id: 'k1', nama: 'Della', pinHash: hashPin('1234')),
          AkunKasir(id: 'k2', nama: 'Rio', pinHash: hashPin('4321')),
        ],
        businessName: 'Avorea Cafe & Resto',
        onLogin: (k) => masuk = k,
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('Siapa yang bertugas'), findsOneWidget);

    await tester.tap(find.text('Rio'));
    await tester.pumpAndSettle();
    for (final d in ['0', '0', '0', '0']) {
      await tester.tap(find.text(d));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.text('PIN salah — coba lagi.'), findsOneWidget);
    expect(masuk, isNull, reason: 'PIN salah tidak boleh masuk');

    for (final d in ['4', '3', '2', '1']) {
      await tester.tap(find.text(d));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(masuk?.nama, 'Rio');
  });

  testWidgets('BukaKasirScreen: nama terkunci saat login aktif', (tester) async {
    String? nama;
    int? modal;
    await tester.pumpWidget(MaterialApp(
      home: BukaKasirScreen(
        onBuka: (n, m) {
          nama = n;
          modal = m;
        },
        namaTerkunci: 'Della',
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Sesuai login'), findsOneWidget);
    expect(find.text('Della'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget, reason: 'hanya kolom modal; nama tidak bisa diketik');

    await tester.tap(find.text('Rp 200K'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(PrimaryButton, 'Buka Kasir'));
    await tester.pumpAndSettle();
    expect(nama, 'Della');
    expect(modal, 200000);
  });

  testWidgets('KelolaKasirScreen: tambah kasir, PIN pendek & nama ganda ditolak', (tester) async {
    final daftar = <AkunKasir>[];
    await tester.pumpWidget(MaterialApp(
      home: KelolaKasirScreen(
        kasir: daftar,
        onTambah: daftar.add,
        onUbah: (_) {},
        onHapus: daftar.remove,
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Belum ada kasir.'), findsOneWidget);

    await tester.tap(find.widgetWithText(PrimaryButton, 'Tambah Kasir'));
    await tester.pumpAndSettle();
    final kolom = find.descendant(of: find.byType(BottomSheet), matching: find.byType(TextField));
    await tester.enterText(kolom.at(0), 'Della');
    await tester.enterText(kolom.at(1), '12');
    await tester.enterText(kolom.at(2), '12');
    await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.widgetWithText(PrimaryButton, 'Tambah Kasir')));
    await tester.pumpAndSettle();
    expect(find.text('PIN harus tepat 4 angka.'), findsOneWidget);
    expect(daftar, isEmpty);

    await tester.enterText(kolom.at(1), '1234');
    await tester.enterText(kolom.at(2), '1234');
    await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.widgetWithText(PrimaryButton, 'Tambah Kasir')));
    await tester.pumpAndSettle();
    expect(daftar.length, 1);
    expect(daftar.first.nama, 'Della');
    expect(daftar.first.pinHash, hashPin('1234'), reason: 'PIN tersimpan sebagai hash, bukan mentah');
    expect(find.text('Della'), findsOneWidget);

    // Nama sama (beda huruf besar) ditolak.
    await tester.tap(find.widgetWithText(PrimaryButton, 'Tambah Kasir'));
    await tester.pumpAndSettle();
    final kolom2 = find.descendant(of: find.byType(BottomSheet), matching: find.byType(TextField));
    await tester.enterText(kolom2.at(0), 'della');
    await tester.enterText(kolom2.at(1), '5555');
    await tester.enterText(kolom2.at(2), '5555');
    await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.widgetWithText(PrimaryButton, 'Tambah Kasir')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Sudah ada kasir bernama'), findsOneWidget);
    expect(daftar.length, 1);

    // Tutup lembar (ketuk penghalang) + habiskan toast.
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(milliseconds: 600));
  });

  // ---------- Aplikasi penuh ----------

  testWidgets('aplikasi penuh: tanpa daftar kasir TIDAK ada layar login', (tester) async {
    SharedPreferences.setMockInitialValues({'avoera.settings.v1': '{"onboarded":true}'});
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const KasirFnbApp());
    await tester.pumpAndSettle();

    expect(find.byType(LoginKasirScreen), findsNothing);
    expect(find.text('Penjualan hari ini'), findsOneWidget);
  });

  testWidgets('aplikasi penuh: ada kasir → layar login dulu, PIN benar masuk Beranda', (tester) async {
    SharedPreferences.setMockInitialValues({
      'avoera.settings.v1': '{"onboarded":true}',
      'avoera.kasir.v1': _kasirJson(),
    });
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const KasirFnbApp());
    await tester.pumpAndSettle();
    expect(find.byType(LoginKasirScreen), findsOneWidget);
    expect(find.text('Penjualan hari ini'), findsNothing);

    await _loginDella(tester);
    expect(find.byType(LoginKasirScreen), findsNothing);
    expect(find.text('Penjualan hari ini'), findsOneWidget);

    // Ganti Kasir dari sidebar kembali ke layar login.
    await tester.ensureVisible(find.text('Ganti Kasir · Della'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ganti Kasir · Della'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginKasirScreen), findsOneWidget);
  });

  testWidgets('aplikasi penuh: sesi kemarin belum ditutup → pengingat muncul, Nanti menunda', (tester) async {
    SharedPreferences.setMockInitialValues({
      'avoera.settings.v1': '{"onboarded":true}',
      'avoera.sesi.v1': _sesiJson(_kemarin()),
    });
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const KasirFnbApp());
    await tester.pumpAndSettle();

    expect(find.text('Kasir Belum Ditutup'), findsOneWidget);
    expect(find.textContaining('Kasir rio dari'), findsOneWidget);
    expect(find.text('Tutup Kasir Sekarang'), findsOneWidget);

    await tester.tap(find.text('Nanti'));
    await tester.pumpAndSettle();
    expect(find.text('Kasir Belum Ditutup'), findsNothing);
    expect(find.text('Penjualan hari ini'), findsOneWidget);
  });

  testWidgets('aplikasi penuh: sesi dibuka hari ini → TIDAK ada pengingat', (tester) async {
    final n = DateTime.now();
    SharedPreferences.setMockInitialValues({
      'avoera.settings.v1': '{"onboarded":true}',
      'avoera.sesi.v1': _sesiJson(DateTime(n.year, n.month, n.day, 0, 1)),
    });
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const KasirFnbApp());
    await tester.pumpAndSettle();

    expect(find.text('Kasir Belum Ditutup'), findsNothing);
    expect(find.text('Penjualan hari ini'), findsOneWidget);
  });

  testWidgets('aplikasi penuh: pengingat sesudah login, tutup dari pengingat mencatat ditutupOleh', (tester) async {
    SharedPreferences.setMockInitialValues({
      'avoera.settings.v1': '{"onboarded":true}',
      'avoera.kasir.v1': _kasirJson(),
      'avoera.sesi.v1': _sesiJson(_kemarin()),
    });
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const KasirFnbApp());
    await tester.pumpAndSettle();
    // Belum login: pengingat belum boleh tampil.
    expect(find.byType(LoginKasirScreen), findsOneWidget);
    expect(find.text('Kasir Belum Ditutup'), findsNothing);

    await _loginDella(tester);
    expect(find.text('Kasir Belum Ditutup'), findsOneWidget);
    expect(find.textContaining('Kasir rio dari'), findsOneWidget);

    await tester.tap(find.text('Tutup Kasir Sekarang'));
    await tester.pumpAndSettle();
    final kolomFisik = find.descendant(of: find.byType(BottomSheet), matching: find.byType(TextField)).first;
    await tester.enterText(kolomFisik, '200000');
    await tester.pump();
    await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.widgetWithText(PrimaryButton, 'Tutup Kasir')));
    await tester.pumpAndSettle();
    expect(find.text('Kasir Ditutup'), findsOneWidget);
    await tester.tap(find.text('Lewati'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 600));

    final prefs = await SharedPreferences.getInstance();
    final sesi = (jsonDecode(prefs.getString('avoera.sesi.v1')!) as List).cast<Map<String, dynamic>>();
    expect(sesi.single['ditutupPada'], isNotNull);
    expect(sesi.single['ditutupOleh'], 'Della', reason: 'yang menutup tercatat walau beda orang dari yang membuka (rio)');
    expect(sesi.single['namaKasir'], 'rio');
  });

  testWidgets('aplikasi penuh (HP): buka kasir terkunci nama login, transaksi tercap kasir', (tester) async {
    SharedPreferences.setMockInitialValues({
      'avoera.settings.v1': '{"onboarded":true}',
      'avoera.kasir.v1': _kasirJson(),
    });
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const KasirFnbApp());
    await tester.pumpAndSettle();
    await _loginDella(tester);
    expect(find.text('Penjualan hari ini'), findsOneWidget);

    await tester.tap(find.descendant(of: find.byType(BarNavigasiBawah), matching: find.text('Kasir')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(OutlinedButton, 'Buka Kasir'));
    await tester.pumpAndSettle();
    expect(find.byType(BukaKasirScreen), findsOneWidget);
    expect(find.text('Sesuai login'), findsOneWidget);

    await tester.tap(find.text('Rp 100K'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(PrimaryButton, 'Buka Kasir'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(OutlinedButton, 'Tutup Kasir'), findsOneWidget);

    final prefs = await SharedPreferences.getInstance();
    final sesi = (jsonDecode(prefs.getString('avoera.sesi.v1')!) as List).cast<Map<String, dynamic>>();
    expect(sesi.single['namaKasir'], 'Della');
    expect(sesi.single['kasirId'], 'k-della');
    expect(sesi.single['modalAwal'], 100000);

    // Checkout satu menu → transaksi tercap nama kasir login.
    await tester.scrollUntilVisible(
      find.text('Paket Hemat Kopi + Roti'),
      120,
      scrollable: find.descendant(of: find.byType(GridView), matching: find.byType(Scrollable)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Paket Hemat Kopi + Roti'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Tambah ·'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lihat Keranjang'));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.text('Bayar Sekarang')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Uang pas'), 150, scrollable: find.descendant(of: find.byType(PembayaranScreen), matching: find.byType(Scrollable)).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Uang pas'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Proses Bayar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Selesai'));
    await tester.pumpAndSettle();

    final tx = (jsonDecode(prefs.getString('avoera.tx.v1')!) as List).cast<Map<String, dynamic>>();
    expect(tx, isNotEmpty);
    expect(tx.last['namaKasir'], 'Della');
  });
}
