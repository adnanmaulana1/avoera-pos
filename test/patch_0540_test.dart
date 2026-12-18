// Patch v0.54.0 — layar masuk install pertama: pilihan
// Usaha Baru / Sudah Punya Usaha + Kode Usaha/QR.
//
// Yang dikunci tes ini:
// 1. Install benar-benar baru → layar pilihan tampil;
//    instalasi yang sudah onboard tidak pernah melihatnya.
// 2. Gabung kode benar (simulasi awan berisi menu, sesi,
//    akun) → semua termuat lewat jalur TARIK-DULU, mendarat
//    di layar login, login Owner berhasil, data sama.
// 3. Kode salah/tidak ditemukan → pesan kesalahan jelas,
//    nol sinkron/unggahan, tidak ada usaha tercipta.
// 4. Anti-timpa: data contoh lokal tidak pernah terunggah
//    sebelum tarikan awal selesai (urutan panggilan sinkron
//    dibuktikan; sinkron biasa tidak dipanggil saat gabung).
// 5. Usaha baru: kode terbuat format benar; tabrakan
//    disimulasi → dibuat ulang; akun Owner pertama ada dan
//    langsung login; sinkron pertama mengunggah.
// 6. QR: payload tampil terparse balik oleh pemindai;
//    QR asing ditolak; isian manual menerima kode mentah
//    maupun payload tertempel.
// 7. Keluar dari Usaha: lokal bersih, kembali ke pilihan,
//    awan utuh (tidak ada penghapusan awan).

import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:avoera_pos/data.dart';
import 'package:avoera_pos/main.dart';
import 'package:avoera_pos/masuk_awal.dart';
import 'package:avoera_pos/store.dart';
import 'package:avoera_pos/sync.dart';
import 'package:avoera_pos/screens/login_kasir_screen.dart';
import 'package:avoera_pos/screens/masuk_awal_screen.dart';
import 'package:avoera_pos/screens/onboarding_screen.dart' show hashPin;
import 'package:avoera_pos/screens/pengaturan_screen.dart';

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

/// Hasil sinkron simulasi berisi data usaha awan: satu menu,
/// satu sesi tertutup, akun Owner Cano (PIN 1234) + kasir.
HasilSinkron _hasilAwan() {
  final cabang = Branch(id: 'c-awan', name: 'Cabang Awan');
  return HasilSinkron(
    menus: [MenuItem(id: 'm-awan', name: 'Kopi Awan', category: 'Kopi', price: 15000, color: const Color(0xFF059669), icon: Icons.coffee)],
    ingredients: [Ingredient(id: 'b-awan', name: 'Biji Kopi', unit: 'gram', stock: 1000, minStock: 0, maxStock: 5000)],
    branches: [cabang],
    transactions: [
      TxRecord(id: 'A-1', uuid: 'tx-awan', total: 15000, method: 'Tunai', at: DateTime(2026, 12, 18, 10), items: 1, branchId: 'c-awan'),
    ],
    pengaturanServer: {
      'businessName': 'Avorea Cafe & Resto',
      'businessAddress': 'Jl. Awan No. 1',
      'businessPhone': '0812000000',
      'servicePercent': 0,
      'taxPercent': 0,
      'kitchenEnabled': true,
      'menuCategories': ['Kopi', 'Makanan'],
      'pinHash': hashPin('9999'),
    },
    ringkasan: 'Sinkron selesai',
    rincian: [StatusTabel(kunci: 'menus', label: 'Menu', berhasil: true, jumlah: 1)],
    dikenalBaru: {
      'menus': {'m-awan'},
      'ingredients': {'b-awan'},
      'branches': {'c-awan'},
      'transactions': {'tx-awan'},
    },
    extras: DataEkstra(
      sesi: [
        SesiKasir(
          id: 'sesi-awan',
          branchId: 'c-awan',
          namaKasir: 'Cano',
          dibukaPada: DateTime(2026, 12, 18, 8),
          modalAwal: 200000,
          ditutupPada: DateTime(2026, 12, 18, 9),
          tunaiFisik: 215000,
        ),
      ],
      kasir: [
        AkunKasir(id: 'akun-cano', nama: 'Cano', pinHash: hashPin('1234'), peran: AkunKasir.peranOwner),
        AkunKasir(id: 'akun-della', nama: 'Della', pinHash: hashPin('5678')),
      ],
    ),
  );
}

Future<void> _bukaAplikasi(WidgetTester tester, {Size ukuran = const Size(800, 2400), double rasio = 2.0}) async {
  tester.view.physicalSize = ukuran;
  tester.view.devicePixelRatio = rasio;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const KasirFnbApp());
  // Splash 1,5 detik + muat data lokal.
  await tester.pump(const Duration(milliseconds: 1700));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump();
}

Future<void> _pompaSampai(WidgetTester tester, Finder target, {int maks = 40}) async {
  for (var i = 0; i < maks && target.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

void main() {
  setUpAll(_muatFont);

  setUp(() {
    jahitanSinkron = null;
    jahitanSinkronTarikDulu = null;
    jahitanPeriksaKodeUsaha = null;
    jahitanHapusCloud = null;
  });
  tearDown(() {
    jahitanSinkron = null;
    jahitanSinkronTarikDulu = null;
    jahitanPeriksaKodeUsaha = null;
    jahitanHapusCloud = null;
  });

  group('logika kode usaha + QR', () {
    test('payload QR terparse balik; QR asing ditolak', () {
      expect(payloadQrKodeUsaha('avorea-cafe-x7k2'), 'avoera:avorea-cafe-x7k2');
      expect(parseQrKodeUsaha('avoera:avorea-cafe-x7k2'), 'avorea-cafe-x7k2');
      expect(parseQrKodeUsaha('  avoera:Avorea-Cafe-X7K2 '), 'avorea-cafe-x7k2');
      expect(parseQrKodeUsaha('https://contoh.com/bayar'), isNull);
      expect(parseQrKodeUsaha('avorea-cafe-x7k2'), isNull, reason: 'tanpa penanda = bukan QR Avorea');
      expect(parseQrKodeUsaha('avoera:'), isNull);
      expect(parseQrKodeUsaha('avoera:!!'), isNull);
      expect(parseQrKodeUsaha(''), isNull);
    });

    test('isian manual menerima kode mentah dan payload tertempel', () {
      expect(normalisasiKodeUsaha('avorea-2026'), 'avorea-2026');
      expect(normalisasiKodeUsaha('  Avorea-2026 '), 'avorea-2026');
      expect(normalisasiKodeUsaha('avoera:avorea-2026'), 'avorea-2026');
      expect(normalisasiKodeUsaha('avorea cafe'), 'avorea-cafe');
      expect(normalisasiKodeUsaha('!!'), isNull);
      expect(normalisasiKodeUsaha('ab'), isNull, reason: 'terlalu pendek');
      expect(normalisasiKodeUsaha(''), isNull);
    });

    test('kode usaha baru: slug nama + akhiran acak, format sah', () {
      final kode = buatKodeUsaha('Avorea Cafe & Resto', acak: Random(7));
      expect(kode, matches(RegExp(r'^avorea-cafe-resto-[a-z0-9]{4}$')));
      expect(kodeUsahaSah(kode), isTrue);
      final kosong = buatKodeUsaha('!!!', acak: Random(7));
      expect(kosong, matches(RegExp(r'^usaha-[a-z0-9]{4}$')));
      // Acak beda → akhiran beda (unik praktis).
      final a = buatKodeUsaha('Kopi Senja', acak: Random(1));
      final b = buatKodeUsaha('Kopi Senja', acak: Random(2));
      expect(a, isNot(b));
    });
  });

  group('layar pilihan install pertama', () {
    testWidgets('install baru → layar pilihan tampil, tanpa sinkron apa pun', (tester) async {
      SharedPreferences.setMockInitialValues({});
      var sinkronBiasa = 0;
      var tarikDulu = 0;
      jahitanSinkron = () async {
        sinkronBiasa++;
        return _hasilAwan();
      };
      jahitanSinkronTarikDulu = () async {
        tarikDulu++;
        return _hasilAwan();
      };
      await _bukaAplikasi(tester);
      expect(find.byType(LayarMasukAwal), findsOneWidget);
      expect(find.text('Sudah Punya Usaha'), findsOneWidget);
      expect(find.text('Usaha Baru'), findsOneWidget);
      // Anti-timpa: sebelum memilih, tidak ada sinkron sama
      // sekali — data contoh tidak menyentuh awan.
      await tester.pump(const Duration(seconds: 3));
      expect(sinkronBiasa, 0);
      expect(tarikDulu, 0);
    });

    testWidgets('instalasi sudah onboard → layar pilihan tidak tampil', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await LocalStore.saveSettings(AppSettings(
        businessName: 'Avorea Cafe & Resto',
        onboarded: true,
        backendBawaanDitanam: true,
      ));
      await _bukaAplikasi(tester);
      expect(find.byType(LayarMasukAwal), findsNothing);
      expect(find.text('Beranda'), findsWidgets);
    });
  });

  group('gabung usaha', () {
    testWidgets('kode benar → tarik-dulu, semua termuat, login Owner berhasil', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final urutan = <String>[];
      jahitanPeriksaKodeUsaha = (kode) async {
        urutan.add('periksa:$kode');
        return const InfoKodeUsaha(ada: true, namaUsaha: 'Avorea Cafe & Resto', jumlahCabang: 1);
      };
      jahitanSinkronTarikDulu = () async {
        urutan.add('tarik-dulu');
        return _hasilAwan();
      };
      jahitanSinkron = () async {
        urutan.add('sinkron-biasa');
        return _hasilAwan();
      };
      await _bukaAplikasi(tester);
      await tester.tap(find.text('Sudah Punya Usaha'));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'avorea-2026');
      await tester.pump();
      await tester.tap(find.text('Masuk & Muat Data'));
      // Perayaan sambutan 2,3 detik, lalu layar login.
      await _pompaSampai(tester, find.byType(LoginKasirScreen));
      expect(find.byType(LoginKasirScreen), findsOneWidget);
      // Anti-timpa terbukti dari urutan: periksa → tarik-dulu
      // → barulah sinkron biasa (cermin/migrasi) boleh jalan.
      expect(urutan.first, 'periksa:avorea-2026');
      expect(urutan[1], 'tarik-dulu');
      expect(urutan.where((u) => u == 'tarik-dulu').length, 1);
      // Data awan termuat lokal persis.
      final data = await LocalStore.load();
      expect(data.settings.onboarded, isTrue);
      expect(data.settings.businessKey, 'avorea-2026');
      expect(data.settings.businessName, 'Avorea Cafe & Resto');
      expect(data.menus.map((m) => m.name), ['Kopi Awan']);
      expect(data.transactions.length, 1);
      expect(data.sesi.single.id, 'sesi-awan');
      expect(data.kasir.map((k) => k.nama), ['Cano', 'Della']);
      // Login Owner pakai PIN dari awan.
      await tester.tap(find.text('Cano'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      for (final d in ['1', '2', '3', '4']) {
        await tester.tap(find.text(d));
        await tester.pump(const Duration(milliseconds: 120));
      }
      await _pompaSampai(tester, find.text('Beranda'));
      expect(find.byType(LoginKasirScreen), findsNothing);
      expect(find.text('Beranda'), findsWidgets);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('kode tidak ditemukan → kesalahan jelas, nol sinkron, tidak ada usaha tercipta', (tester) async {
      SharedPreferences.setMockInitialValues({});
      var sinkron = 0;
      jahitanPeriksaKodeUsaha = (kode) async => const InfoKodeUsaha(ada: false);
      jahitanSinkron = () async {
        sinkron++;
        return _hasilAwan();
      };
      jahitanSinkronTarikDulu = () async {
        sinkron++;
        return _hasilAwan();
      };
      await _bukaAplikasi(tester);
      await tester.tap(find.text('Sudah Punya Usaha'));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'usaha-ngawur');
      await tester.pump();
      await tester.tap(find.text('Masuk & Muat Data'));
      await _pompaSampai(tester, find.textContaining('tidak ditemukan'));
      expect(find.textContaining('Kode Usaha "usaha-ngawur" tidak ditemukan'), findsOneWidget);
      expect(sinkron, 0, reason: 'kode salah tidak boleh mengunggah/membuat apa pun');
      expect(find.byType(LayarMasukAwal), findsOneWidget);
      final data = await LocalStore.load();
      expect(data.settings.onboarded, isFalse);
      expect(data.settings.businessKey, isNot('usaha-ngawur'));
    });

    testWidgets('server tidak terjangkau → kesalahan jelas, tetap di layar masuk', (tester) async {
      SharedPreferences.setMockInitialValues({});
      jahitanPeriksaKodeUsaha = (kode) async => throw Exception('SocketException: jaringan mati');
      await _bukaAplikasi(tester);
      await tester.tap(find.text('Sudah Punya Usaha'));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'avorea-2026');
      await tester.pump();
      await tester.tap(find.text('Masuk & Muat Data'));
      await _pompaSampai(tester, find.textContaining('Tidak bisa menghubungi server'));
      expect(find.textContaining('belum ada data yang berubah'), findsOneWidget);
      expect(find.byType(LayarMasukAwal), findsOneWidget);
      final data = await LocalStore.load();
      expect(data.settings.onboarded, isFalse);
    });
  });

  group('usaha baru', () {
    testWidgets('tabrakan kode disimulasi → dibuat ulang, Owner pertama langsung login, sinkron pertama jalan', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final diperiksa = <String>[];
      jahitanPeriksaKodeUsaha = (kode) async {
        diperiksa.add(kode);
        // Calon pertama dianggap sudah dipakai orang.
        return InfoKodeUsaha(ada: diperiksa.length == 1);
      };
      var unggahPertama = 0;
      jahitanSinkron = () async {
        unggahPertama++;
        // Awan masih kosong: hasil gabungan = data lokal
        // yang baru dibuat (pengaturan+cabang+akun terunggah
        // lewat jalur sinkron biasa ini).
        final data = await LocalStore.load();
        return HasilSinkron(
          menus: data.menus,
          ingredients: data.ingredients,
          branches: data.settings.branches,
          transactions: data.transactions,
          pengaturanServer: null,
          ringkasan: 'Sinkron selesai',
          rincian: [StatusTabel(kunci: 'settings', label: 'Pengaturan', berhasil: true, jumlah: 1)],
          dikenalBaru: const {},
          extras: DataEkstra(kasir: data.kasir),
        );
      };
      await _bukaAplikasi(tester);
      await tester.tap(find.text('Usaha Baru'));
      await tester.pump();
      final kolom = find.byType(TextField);
      await tester.enterText(kolom.at(0), 'Kopi Senja');
      await tester.enterText(kolom.at(1), 'Adnan');
      await tester.enterText(kolom.at(2), '1234');
      await tester.enterText(kolom.at(3), '1234');
      await tester.pump();
      await tester.tap(find.text('Buat Usaha & Mulai'));
      await _pompaSampai(tester, find.text('Beranda'));
      // Perayaan dulu, lalu Beranda sebagai Owner (tanpa login).
      await tester.pump(const Duration(seconds: 3));
      expect(find.byType(LayarMasukAwal), findsNothing);
      expect(find.byType(LoginKasirScreen), findsNothing);
      expect(diperiksa.length, 2, reason: 'calon pertama tabrakan, kedua bebas');
      expect(diperiksa[0], matches(RegExp(r'^kopi-senja-[a-z0-9]{4}$')));
      expect(diperiksa[1], matches(RegExp(r'^kopi-senja-[a-z0-9]{4}$')));
      expect(diperiksa[0], isNot(diperiksa[1]));
      final data = await LocalStore.load();
      expect(data.settings.onboarded, isTrue);
      expect(data.settings.businessName, 'Kopi Senja');
      expect(data.settings.businessKey, diperiksa[1]);
      expect(data.settings.branches.single.name, 'Cabang Utama');
      expect(data.kasir.single.nama, 'Adnan');
      expect(data.kasir.single.isOwner, isTrue);
      expect(data.menus, isEmpty, reason: 'siap isi menu, bukan data contoh');
      expect(unggahPertama, greaterThanOrEqualTo(1));
      await tester.pump(const Duration(seconds: 5));
    });
  });

  group('keluar dari usaha', () {
    testWidgets('Owner keluar → lokal bersih, kembali ke pilihan, awan tidak disentuh', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await LocalStore.saveSettings(AppSettings(
        businessName: 'Avorea Cafe & Resto',
        businessKey: 'avorea-2026',
        supabaseUrl: 'https://contoh.supabase.co',
        supabaseAnonKey: 'kunci-uji',
        onboarded: true,
        backendBawaanDitanam: true,
        cloudSyncEnabled: true,
      ));
      await LocalStore.saveMenus([MenuItem(id: 'm1', name: 'Kopi Lokal', category: 'Kopi', price: 10000, color: const Color(0xFF059669), icon: Icons.coffee)]);
      var awanDihapus = false;
      jahitanHapusCloud = (_) async {
        awanDihapus = true;
      };
      // Sinkron awal tidak mengubah apa pun (tanpa akun —
      // kalau akun termuat, aplikasi berhenti di layar login).
      jahitanSinkron = () async {
        final data = await LocalStore.load();
        return HasilSinkron(
          menus: data.menus,
          ingredients: data.ingredients,
          branches: data.settings.branches,
          transactions: data.transactions,
          pengaturanServer: null,
          ringkasan: 'Sinkron selesai',
          rincian: [StatusTabel(kunci: 'menus', label: 'Menu', berhasil: true, jumlah: 1)],
          dikenalBaru: const {},
          extras: DataEkstra(),
        );
      };
      // Ukuran tablet: sidebar menampilkan Pengaturan langsung.
      await _bukaAplikasi(tester, ukuran: const Size(1280, 1600), rasio: 1.0);
      expect(find.byType(LayarMasukAwal), findsNothing);
      await _pompaSampai(tester, find.text('Pengaturan'));
      await tester.tap(find.text('Pengaturan').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await _pompaSampai(tester, find.byType(PengaturanScreen));
      final gulir = find.descendant(
        of: find.byType(PengaturanScreen),
        matching: find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down),
      );
      await tester.scrollUntilVisible(find.text('Keluar dari Usaha'), 200, scrollable: gulir);
      await tester.pump();
      await tester.ensureVisible(find.text('Keluar dari Usaha'));
      await tester.pump();
      await tester.tap(find.text('Keluar dari Usaha'));
      await _pompaSampai(tester, find.text('Keluar dari Usaha?'));
      expect(find.textContaining('Data di awan TIDAK terhapus'), findsWidgets);
      await tester.enterText(
        find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField)),
        'RESET',
      );
      await tester.pump();
      await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('Keluar dari Usaha')));
      await _pompaSampai(tester, find.byType(LayarMasukAwal));
      expect(find.byType(LayarMasukAwal), findsOneWidget);
      expect(awanDihapus, isFalse, reason: 'keluar usaha tidak boleh menyentuh awan');
      final data = await LocalStore.load();
      expect(data.settings.onboarded, isFalse);
      expect(data.settings.businessKey, isEmpty);
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(milliseconds: 600));
    });
  });

  group('halaman tambah perangkat', () {
    testWidgets('QR + kode teks tampil, bisa disalin', (tester) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const MaterialApp(
        home: TambahPerangkatScreen(kodeUsaha: 'avorea-cafe-x7k2', namaUsaha: 'Avorea Cafe'),
      ));
      await tester.pump();
      expect(find.text('Kode Usaha & Tambah Perangkat'), findsOneWidget);
      expect(find.text('avorea-cafe-x7k2'), findsOneWidget);
      expect(find.byTooltip('Salin Kode Usaha'), findsOneWidget);
      expect(find.textContaining('Jaga Kode Usaha dan QR ini seperti kata sandi'), findsOneWidget);
    });
  });
}
