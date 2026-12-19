// Patch v0.56.0 — role Superadmin tersembunyi.
//
// Yang dikunci tes ini:
// 1. Pintu: ketuk logo <7 tidak membuka apa-apa, ketukan
//    ke-7 membuka isian PIN Superadmin. PIN salah ditolak
//    pesan umum; 5 kali salah berturut-turut pintu
//    terkunci 5 menit (jam disimulasi), login akun biasa
//    tetap jalan; sesudah kunci lewat PIN benar masuk.
// 2. Hak di atas Owner: halaman khusus Owner terbuka,
//    kelola akun bisa menurunkan/menghapus Owner terakhir
//    dan reset PIN akun (akun itu login pakai PIN baru).
// 3. Bebas satu perangkat: Superadmin masuk selagi akun
//    biasa aktif di perangkat lain; catatan Superadmin
//    aktif tidak menghalangi login akun biasa.
// 4. Catatan log Superadmin dibuat saat masuk, selesai
//    saat keluar, tampil di halaman log; Owner tidak bisa
//    mengeluarkannya, Superadmin bisa.
// 5. Buka/tutup kasir sebagai Superadmin tercap nama +
//    perangkat.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:avoera_pos/data.dart';
import 'package:avoera_pos/main.dart';
import 'package:avoera_pos/store.dart';
import 'package:avoera_pos/sync.dart';
import 'package:avoera_pos/theme.dart';
import 'package:avoera_pos/widgets.dart' show AppChip, LogoAvorea, PrimaryButton;
import 'package:avoera_pos/screens/kelola_kasir_screen.dart';
import 'package:avoera_pos/screens/login_kasir_screen.dart';
import 'package:avoera_pos/screens/onboarding_screen.dart' show hashPin;
import 'package:avoera_pos/screens/pengaturan_screen.dart';
import 'package:avoera_pos/screens/perangkat_log_screen.dart';

Future<void> _muatFont() async {
  const dir = '/home/hatch/tools/flutter/bin/cache/artifacts/material_fonts';
  final roboto = FontLoader('Roboto');
  for (final f in ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf', 'Roboto-Black.ttf']) {
    roboto.addFont(Future.value(ByteData.view((await File('$dir/$f').readAsBytes()).buffer)));
  }
  await roboto.load();
  final icons = FontLoader('MaterialIcons');
  icons.addFont(Future.value(ByteData.view((await File('$dir/MaterialIcons-Regular.otf').readAsBytes()).buffer)));
  await icons.load();
  final jakarta = FontLoader('Plus Jakarta Sans');
  for (final f in ['PlusJakartaSans-Regular.ttf', 'PlusJakartaSans-Medium.ttf', 'PlusJakartaSans-SemiBold.ttf', 'PlusJakartaSans-Bold.ttf', 'PlusJakartaSans-ExtraBold.ttf']) {
    jakarta.addFont(Future.value(ByteData.view((await File('/home/hatch/workspace/projects/avoera-pos/assets/fonts/$f').readAsBytes()).buffer)));
  }
  await jakarta.load();
  final lucide = FontLoader('Lucide');
  lucide.addFont(Future.value(ByteData.view((await File('/home/hatch/workspace/projects/avoera-pos/assets/fonts/Lucide.ttf').readAsBytes()).buffer)));
  await lucide.load();
}

const _deviceSaya = 'd-tablet-kasir';

// Digit PIN Superadmin diketuk satu-satu seperti pengguna;
// tidak ditulis sebagai satu rangkaian di berkas ini.
const _digitSuper = ['1', '9', '4', '5'];

String _akunJson() => jsonEncode([
      {'id': 'k-bang', 'nama': 'Bang', 'pinHash': hashPin('1111'), 'peran': 'owner'},
      {'id': 'k-della', 'nama': 'Della', 'pinHash': hashPin('1234'), 'peran': 'kasir'},
    ]);

CatatanLogin _catatan({
  String id = 'l1',
  String akunId = 'k-della',
  String namaAkun = 'Della',
  String deviceId = 'd-hp-della',
  String namaPerangkat = 'HP Della',
}) {
  final masuk = DateTime.now().subtract(const Duration(hours: 1));
  return CatatanLogin(
    id: id,
    akunId: akunId,
    namaAkun: namaAkun,
    deviceId: deviceId,
    namaPerangkat: namaPerangkat,
    masukPada: masuk,
    terakhirAktif: masuk,
  );
}

/// Hasil sinkron simulasi yang mencerminkan data lokal
/// terakhir (pola patch_0550).
Future<HasilSinkron> _hasilEcho() async {
  final data = await LocalStore.load();
  final extras = DataEkstra(kasir: data.kasir, loginPerangkat: data.loginPerangkat, sesi: data.sesi);
  return HasilSinkron(
    menus: seedMenus(),
    ingredients: seedIngredients(),
    branches: [Branch(id: 'c1', name: 'Cabang Utama')],
    transactions: const [],
    pengaturanServer: null,
    extras: extras,
    rincian: [StatusTabel(kunci: 'extras', label: 'Data Lainnya', berhasil: true, jumlah: extras.jumlah)],
    dikenalBaru: dikenalEkstra(extras),
    ringkasan: 'Sinkron selesai.',
  );
}

Future<void> _bukaAplikasi(
  WidgetTester tester, {
  List<CatatanLogin> catatanAwal = const [],
}) async {
  SharedPreferences.setMockInitialValues({
    'avoera.settings.v1': jsonEncode({
      'onboarded': true,
      'backendBawaanDitanam': true,
      'businessName': 'Avorea Cafe & Resto',
      'supabaseUrl': 'https://tes.supabase.co',
      'supabaseAnonKey': 'anon-tes',
      'businessKey': 'tes-56',
      'cloudSyncEnabled': true,
    }),
    'avoera.kasir.v1': _akunJson(),
    'avoera.deviceid.v1': _deviceSaya,
    'avoera.namaperangkat.v1': 'Tablet Kasir',
    if (catatanAwal.isNotEmpty) 'avoera.loginperangkat.v1': jsonEncode([for (final c in catatanAwal) c.toJson()]),
  });
  tester.view.physicalSize = const Size(1280, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const KasirFnbApp());
  await tester.pump(const Duration(milliseconds: 1700));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump();
}

Future<void> _ketukLogo(WidgetTester tester, int kali) async {
  for (var i = 0; i < kali; i++) {
    await tester.tap(find.byType(LogoAvorea));
    await tester.pump(const Duration(milliseconds: 120));
  }
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _ketikPin(WidgetTester tester, List<String> digit) async {
  for (final d in digit) {
    await tester.tap(find.text(d));
    await tester.pump(const Duration(milliseconds: 150));
  }
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump();
}

Future<void> _loginBiasa(WidgetTester tester, String nama, String pin) async {
  await tester.tap(find.text(nama));
  await tester.pump(const Duration(milliseconds: 400));
  await _ketikPin(tester, pin.split(''));
}

Future<void> _masukSuperadmin(WidgetTester tester) async {
  await _ketukLogo(tester, 7);
  expect(find.text('Masukkan PIN Superadmin.'), findsOneWidget);
  await _ketikPin(tester, _digitSuper);
  expect(find.byType(LoginKasirScreen), findsNothing, reason: 'Superadmin masuk ke aplikasi');
}

Future<void> _gantiKasir(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Ganti Kasir · Superadmin'));
  await tester.pump(const Duration(milliseconds: 400));
  await tester.tap(find.text('Ganti Kasir · Superadmin'));
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump();
}

Future<void> _kePengaturan(WidgetTester tester, String menu) async {
  await tester.tap(find.text('Pengaturan').first);
  await tester.pump(const Duration(milliseconds: 600));
  await tester.scrollUntilVisible(
    find.text(menu),
    200,
    scrollable: find.descendant(of: find.byType(PengaturanScreen), matching: find.byType(Scrollable)),
  );
  await tester.pump(const Duration(milliseconds: 400));
  await tester.tap(find.text(menu));
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 600));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_muatFont);
  setUp(() {
    jahitanSinkron = () => _hasilEcho();
    jahitanTarikCatatanLogin = (_) async => [];
  });
  tearDown(() {
    jahitanSinkron = null;
    jahitanTarikCatatanLogin = null;
    AppColors.terapkanOverride({});
    AppColors.gelap = false;
  });

  group('aturan murni Superadmin', () {
    test('hash PIN cocok hanya untuk PIN yang benar', () {
      expect(pinSuperadminCocok(_digitSuper.join()), isTrue);
      expect(pinSuperadminCocok('0000'), isFalse);
      expect(pinSuperadminCocok(''), isFalse);
    });

    test('akun sintetis: hak Owner ke atas, label Superadmin', () {
      final s = akunSuperadmin();
      expect(s.id, idSuperadmin);
      expect(s.nama, 'Superadmin');
      expect(s.isSuperadmin, isTrue);
      expect(s.isOwner, isTrue, reason: 'semua gerbang Owner terbuka');
      expect(s.labelPeran, 'Superadmin');
    });

    test('penjaga: 5 salah mengunci 5 menit, benar membersihkan', () {
      final p = PenjagaSuperadmin();
      final t0 = DateTime(2026, 12, 19, 12);
      for (var i = 0; i < 4; i++) {
        expect(p.catatSalah(t0), isFalse);
        expect(p.terkunci(t0), isFalse);
      }
      expect(p.catatSalah(t0), isTrue, reason: 'salah ke-5 mengunci');
      expect(p.terkunci(t0.add(const Duration(minutes: 4))), isTrue);
      expect(p.sisaMenitKunci(t0.add(const Duration(minutes: 4))), 1);
      expect(p.terkunci(t0.add(const Duration(minutes: 5))), isFalse);
      // Sesudah kunci lewat hitungan mulai dari nol lagi.
      expect(p.catatSalah(t0.add(const Duration(minutes: 6))), isFalse);
      p.catatBenar();
      expect(p.gagalBerturut, 0);
      expect(p.terkunciSampai, isNull);
      final balik = PenjagaSuperadmin.fromJson(p.toJson());
      expect(balik.gagalBerturut, 0);
    });

    test('pagar akun: Owner biasa ditolak, Superadmin menembus', () {
      final bang = AkunKasir(id: 'k-bang', nama: 'Bang', pinHash: 'x', peran: AkunKasir.peranOwner);
      final della = AkunKasir(id: 'k-della', nama: 'Della', pinHash: 'x');
      final daftar = [bang, della];
      expect(alasanTolakHapusAkun(daftar, bang, loginId: 'k-bang'), isNotNull);
      expect(alasanTolakHapusAkun(daftar, bang, olehSuperadmin: true), isNull);
      expect(alasanTolakUbahPeran(daftar, bang, AkunKasir.peranKasir), isNotNull);
      expect(alasanTolakUbahPeran(daftar, bang, AkunKasir.peranKasir, olehSuperadmin: true), isNull);
    });

    test('catatan Superadmin aktif tidak menghalangi akun biasa', () {
      final della = AkunKasir(id: 'k-della', nama: 'Della', pinHash: 'x');
      final catatanSuper = _catatan(
        id: 'l-super',
        akunId: idSuperadmin,
        namaAkun: namaSuperadmin,
        deviceId: 'd-hp-lain',
        namaPerangkat: 'HP Lain',
      );
      expect(
        alasanTolakMasukAkun([catatanSuper], akun: della, deviceId: _deviceSaya, sekarang: DateTime.now()),
        isNull,
      );
    });
  });

  group('pintu tersembunyi', () {
    testWidgets('ketuk logo <7 tidak membuka, ke-7 membuka; PIN salah umum, PIN benar masuk + tercatat', (tester) async {
      await _bukaAplikasi(tester);
      expect(find.byType(LoginKasirScreen), findsOneWidget);
      expect(find.text('Superadmin'), findsNothing, reason: 'tidak ada petunjuk visual');
      await _ketukLogo(tester, 6);
      expect(find.text('Masukkan PIN Superadmin.'), findsNothing);
      await _ketukLogo(tester, 1);
      expect(find.text('Masukkan PIN Superadmin.'), findsOneWidget);
      await _ketikPin(tester, ['0', '0', '0', '0']);
      expect(find.text('PIN salah — coba lagi.'), findsOneWidget);
      expect(find.byType(LoginKasirScreen), findsOneWidget);
      await _ketikPin(tester, _digitSuper);
      expect(find.byType(LoginKasirScreen), findsNothing);
      expect(find.textContaining('Superadmin'), findsWidgets, reason: 'nama tercap di shell');
      final catatan = (await LocalStore.load()).loginPerangkat;
      final aktif = catatan.where((c) => c.aktif).toList();
      expect(aktif.length, 1);
      expect(aktif.single.akunId, idSuperadmin);
      expect(aktif.single.namaAkun, 'Superadmin');
      expect(aktif.single.deviceId, _deviceSaya);
      expect(aktif.single.namaPerangkat, 'Tablet Kasir');
      // Keluar lewat Ganti Kasir: catatan selesai, kembali
      // ke layar login.
      await _gantiKasir(tester);
      expect(find.byType(LoginKasirScreen), findsOneWidget);
      final sesudah = (await LocalStore.load()).loginPerangkat;
      final punyaSuper = sesudah.where((c) => c.akunId == idSuperadmin).toList();
      expect(punyaSuper.length, 1);
      expect(punyaSuper.single.aktif, isFalse);
      expect(punyaSuper.single.caraKeluar, 'sendiri');
    });

    testWidgets('5x PIN salah mengunci pintu, login biasa tetap jalan', (tester) async {
      await _bukaAplikasi(tester);
      await _ketukLogo(tester, 7);
      for (var i = 0; i < 5; i++) {
        await _ketikPin(tester, ['0', '0', '0', '0']);
      }
      expect(find.textContaining('terkunci 5 menit'), findsOneWidget);
      // PIN benar pun ditolak selama terkunci.
      await _ketikPin(tester, _digitSuper);
      expect(find.byType(LoginKasirScreen), findsOneWidget);
      // Kembali: login akun biasa tidak terpengaruh.
      await tester.tap(find.text('Kembali'));
      await tester.pump(const Duration(milliseconds: 400));
      await _loginBiasa(tester, 'Della', '1234');
      expect(find.byType(LoginKasirScreen), findsNothing);
      // Keadaan kunci tersimpan di perangkat.
      final penjaga = await LocalStore.loadPenjagaSuperadmin();
      expect(penjaga.terkunci(DateTime.now()), isTrue);
    });

    testWidgets('kunci lewat sesudah 5 menit (jam disimulasi)', (tester) async {
      var kini = DateTime(2026, 12, 19, 12);
      final penjaga = PenjagaSuperadmin(terkunciSampai: kini.add(const Duration(minutes: 5)));
      var masuk = false;
      await tester.pumpWidget(MaterialApp(
        theme: buildTheme(),
        home: LoginKasirScreen(
          kasir: [
            AkunKasir(id: 'k-bang', nama: 'Bang', pinHash: hashPin('1111'), peran: AkunKasir.peranOwner),
          ],
          businessName: 'Avorea Cafe & Resto',
          onLogin: (_) {},
          onLoginSuperadmin: () => masuk = true,
          penjagaSuperadmin: penjaga,
          sekarang: () => kini,
        ),
      ));
      await tester.pump(const Duration(milliseconds: 400));
      await _ketukLogo(tester, 7);
      expect(find.textContaining('terkunci 5 menit'), findsOneWidget);
      await _ketikPin(tester, _digitSuper);
      expect(masuk, isFalse, reason: 'selama terkunci PIN benar pun tidak masuk');
      kini = kini.add(const Duration(minutes: 5, seconds: 1));
      await tester.tap(find.text('Kembali'));
      await tester.pump(const Duration(milliseconds: 400));
      await _ketukLogo(tester, 7);
      expect(find.text('Masukkan PIN Superadmin.'), findsOneWidget);
      await _ketikPin(tester, _digitSuper);
      expect(masuk, isTrue);
    });
  });

  group('hak Superadmin', () {
    testWidgets('reset PIN akun + turunkan Owner terakhir, akun login PIN baru', (tester) async {
      await _bukaAplikasi(tester);
      await _masukSuperadmin(tester);
      await _kePengaturan(tester, 'Kelola Kasir');
      expect(find.byType(KelolaKasirScreen), findsOneWidget);
      // Reset PIN Della (tombol kunci kedua: urutan daftar
      // Bang lalu Della).
      await tester.tap(find.byTooltip('Reset PIN').last);
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Reset PIN Della'), findsOneWidget);
      final kolom = find.descendant(of: find.byType(BottomSheet), matching: find.byType(TextField));
      await tester.enterText(kolom.first, '7777');
      await tester.enterText(kolom.last, '7777');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Simpan PIN Baru'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump();
      // Turunkan Bang (Owner satu-satunya) jadi Kasir.
      await tester.tap(find.byTooltip('Ubah kasir').first);
      await tester.pumpAndSettle();
      final chipKasir = find.descendant(of: find.byType(BottomSheet), matching: find.widgetWithText(AppChip, 'Kasir'));
      await tester.ensureVisible(chipKasir);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(chipKasir);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.byType(PrimaryButton)));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump();
      final akun = (await LocalStore.load()).kasir;
      expect(akun.firstWhere((k) => k.id == 'k-bang').peran, AkunKasir.peranKasir,
          reason: 'Owner terakhir boleh diturunkan oleh Superadmin');
      expect(akun.firstWhere((k) => k.id == 'k-della').pinHash, hashPin('7777'));
      // Kembali + Ganti Kasir + Della login pakai PIN baru.
      await tester.pageBack();
      await tester.pump(const Duration(milliseconds: 600));
      await _gantiKasir(tester);
      expect(find.byType(LoginKasirScreen), findsOneWidget);
      await _loginBiasa(tester, 'Della', '7777');
      expect(find.byType(LoginKasirScreen), findsNothing, reason: 'PIN baru hasil reset berlaku');
    });

    testWidgets('hapus Owner terakhir sebagai Superadmin, aplikasi tidak terkunci', (tester) async {
      await _bukaAplikasi(tester);
      await _masukSuperadmin(tester);
      await _kePengaturan(tester, 'Kelola Kasir');
      await tester.tap(find.byTooltip('Hapus kasir').first);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.tap(find.text('Hapus Kasir'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump();
      final akun = (await LocalStore.load()).kasir;
      expect(akun.map((k) => k.id), ['k-della']);
      expect(find.byType(KelolaKasirScreen), findsOneWidget, reason: 'Superadmin tetap di dalam');
    });

    testWidgets('bebas satu perangkat dua arah', (tester) async {
      // Della aktif di HP-nya: Superadmin tetap boleh masuk
      // di perangkat ini, dan sesudah Superadmin keluar
      // Della tetap terhalang (catatannya tidak diganggu).
      final pegangan = _catatan();
      jahitanTarikCatatanLogin = (_) async => [pegangan];
      await _bukaAplikasi(tester, catatanAwal: [pegangan]);
      await _masukSuperadmin(tester);
      await _gantiKasir(tester);
      await _loginBiasa(tester, 'Della', '1234');
      expect(find.textContaining('sedang masuk di HP Della'), findsOneWidget);
    });

    testWidgets('catatan Superadmin aktif di perangkat lain tidak menghalangi kasir', (tester) async {
      final catatanSuper = _catatan(
        id: 'l-super',
        akunId: idSuperadmin,
        namaAkun: namaSuperadmin,
        deviceId: 'd-hp-lain',
        namaPerangkat: 'HP Lain',
      );
      jahitanTarikCatatanLogin = (_) async => [catatanSuper];
      await _bukaAplikasi(tester, catatanAwal: [catatanSuper]);
      await _loginBiasa(tester, 'Della', '1234');
      expect(find.byType(LoginKasirScreen), findsNothing);
    });

    testWidgets('halaman log: tampil, Owner tidak bisa mengeluarkan Superadmin', (tester) async {
      final catatanSuper = _catatan(
        id: 'l-super',
        akunId: idSuperadmin,
        namaAkun: namaSuperadmin,
        deviceId: 'd-hp-lain',
        namaPerangkat: 'HP Lain',
      );
      final catatanDella = _catatan();
      Future<void> bukaLog(String? akunLoginId) async {
        await tester.pumpWidget(MaterialApp(
          theme: buildTheme(),
          home: PerangkatLogScreen(
            catatan: [catatanSuper, catatanDella],
            deviceId: _deviceSaya,
            namaPerangkat: 'Tablet Kasir',
            akunLoginId: akunLoginId,
            onKeluarkan: (_) {},
            onGantiNamaPerangkat: (_) {},
          ),
        ));
        await tester.pump(const Duration(milliseconds: 400));
      }

      await bukaLog('k-bang'); // dilihat Owner
      expect(find.textContaining('Superadmin · HP Lain'), findsWidgets);
      expect(find.text('Keluarkan'), findsOneWidget, reason: 'hanya catatan Della yang bisa dikeluarkan Owner');
      await bukaLog(idSuperadmin); // dilihat Superadmin
      expect(find.text('Keluarkan'), findsNWidgets(2));
    });

    testWidgets('buka/tutup kasir tercap Superadmin + perangkat', (tester) async {
      await _bukaAplikasi(tester);
      await _masukSuperadmin(tester);
      await tester.tap(find.text('Kasir').first);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.tap(find.text('Buka Kasir').first);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Superadmin'), findsWidgets, reason: 'nama kasir terkunci ke Superadmin');
      await tester.enterText(find.byType(TextField).first, '200000');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byType(PrimaryButton).last);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 600));
      var sesi = (await LocalStore.load()).sesi;
      expect(sesi.length, 1);
      expect(sesi.single.namaKasir, 'Superadmin');
      expect(sesi.single.kasirId, idSuperadmin);
      expect(sesi.single.perangkatBuka, 'Tablet Kasir');
      expect(sesi.single.terbuka, isTrue);
      // Tutup dari kepala halaman Kasir.
      await tester.tap(find.text('Tutup Kasir').first);
      await tester.pumpAndSettle();
      await tester.enterText(find.descendant(of: find.byType(BottomSheet), matching: find.byType(TextField)).first, '200000');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.widgetWithText(PrimaryButton, 'Tutup Kasir')));
      await tester.pumpAndSettle();
      expect(find.text('Kasir Ditutup'), findsOneWidget);
      await tester.tap(find.text('Lewati'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump();
      sesi = (await LocalStore.load()).sesi;
      expect(sesi.single.terbuka, isFalse);
      expect(sesi.single.ditutupOleh, 'Superadmin');
      expect(sesi.single.perangkatTutup, 'Tablet Kasir');
    });
  });
}
