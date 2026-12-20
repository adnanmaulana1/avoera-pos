// Patch v0.55.0 — login satu akun satu perangkat (SSO) +
// pencatatan perangkat + halaman log, buka/tutup kasir
// tercatat perangkatnya, dan dua perbaikan video 19 Des.
//
// Yang dikunci tes ini:
// 1. Akun bebas → login jalan, catatan aktif dibuat untuk
//    perangkat ini. Akun aktif di perangkat LAIN → login
//    ditolak, pesan menyebut perangkat pemegang; sesudah
//    catatan itu keluar → boleh masuk lagi.
// 2. Login ulang perangkat yang sama boleh (aplikasi
//    ditutup paksa dsb.), catatan tidak menumpuk aktif.
// 3. Offline (awan tak terjangkau): cache akun dipegang
//    perangkat lain tetap ditolak; cache bebas boleh masuk.
// 4. Keluar paksa Owner: perangkat korban keluar sendiri
//    saat sinkron berikutnya, keranjang utuh.
// 5. Halaman Perangkat & Log Masuk khusus Owner: aktif +
//    riwayat tampil, Keluarkan bekerja, ganti nama
//    perangkat tersimpan; kasir tidak melihat menunya.
// 6. Sesi mencatat perangkat buka/tutup; sesi lama tanpa
//    field tetap terbaca; detail sesi menampilkannya.
// 7. Skenario video: lembar sukses hanya bila tutup
//    benar-benar berhasil; gabungan baris/blob: sesi
//    tertutup tidak dikalahkan salinan terbuka ber-cap
//    lebih baru dari perangkat lain.
// 8. Halaman Produk tidak kosong: tema Bara + skala huruf
//    besar + tablet potret tetap tampil tanpa overflow.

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
import 'package:avoera_pos/widgets.dart' show PrimaryButton;
import 'package:avoera_pos/screens/login_kasir_screen.dart';
import 'package:avoera_pos/screens/onboarding_screen.dart' show hashPin;
import 'package:avoera_pos/screens/perangkat_log_screen.dart';
import 'package:avoera_pos/screens/pengaturan_screen.dart';
import 'package:avoera_pos/screens/produk_screen.dart';
import 'package:avoera_pos/screens/sesi_kasir_screen.dart';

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
  DateTime? masukPada,
  DateTime? terakhirAktif,
  DateTime? keluarPada,
  String? caraKeluar,
}) {
  final masuk = masukPada ?? DateTime.now().subtract(const Duration(hours: 1));
  return CatatanLogin(
    id: id,
    akunId: akunId,
    namaAkun: namaAkun,
    deviceId: deviceId,
    namaPerangkat: namaPerangkat,
    masukPada: masuk,
    terakhirAktif: terakhirAktif ?? masuk,
    keluarPada: keluarPada,
    caraKeluar: caraKeluar,
  );
}

/// Hasil sinkron simulasi yang mencerminkan data lokal
/// terakhir (seperti server yang baru menerima unggahan
/// perangkat ini) — catatan login/akun/sesi tidak hilang
/// tertimpa hasil gabungan basi.
Future<HasilSinkron> _hasilEcho({bool paksaTutupSaya = false}) async {
  final data = await LocalStore.load();
  var catatan = data.loginPerangkat;
  if (paksaTutupSaya) {
    catatan = [
      for (final c in catatan)
        if (c.aktif && c.deviceId == _deviceSaya)
          CatatanLogin(
            id: c.id,
            akunId: c.akunId,
            namaAkun: c.namaAkun,
            deviceId: c.deviceId,
            namaPerangkat: c.namaPerangkat,
            masukPada: c.masukPada,
            terakhirAktif: c.terakhirAktif,
            keluarPada: DateTime.now(),
            caraKeluar: 'owner',
          )
        else
          c,
    ];
  }
  final extras = DataEkstra(kasir: data.kasir, loginPerangkat: catatan, sesi: data.sesi);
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
  Map<String, Object> prefsTambahan = const {},
  Size ukuran = const Size(1280, 800),
}) async {
  SharedPreferences.setMockInitialValues({
    'avoera.settings.v1': jsonEncode({
      'onboarded': true,
      'backendBawaanDitanam': true,
      'businessName': 'Avorea Cafe & Resto',
      'supabaseUrl': 'https://tes.supabase.co',
      'supabaseAnonKey': 'anon-tes',
      'businessKey': 'tes-55',
      'cloudSyncEnabled': true,
    }),
    'avoera.kasir.v1': _akunJson(),
    'avoera.deviceid.v1': _deviceSaya,
    'avoera.namaperangkat.v1': 'Tablet Kasir',
    if (catatanAwal.isNotEmpty) 'avoera.loginperangkat.v1': jsonEncode([for (final c in catatanAwal) c.toJson()]),
    ...prefsTambahan,
  });
  tester.view.physicalSize = ukuran;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const KasirFnbApp());
  await tester.pump(const Duration(milliseconds: 1700));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump();
}

Future<void> _login(WidgetTester tester, String nama, String pin) async {
  await tester.tap(find.text(nama));
  await tester.pump(const Duration(milliseconds: 400));
  for (final d in pin.split('')) {
    await tester.tap(find.text(d));
    await tester.pump(const Duration(milliseconds: 150));
  }
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump();
}

Future<List<CatatanLogin>> _catatanTersimpan() async {
  final data = await LocalStore.load();
  return data.loginPerangkat;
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

  group('aturan SSO murni', () {
    final della = AkunKasir(id: 'k-della', nama: 'Della', pinHash: 'x');
    final sekarang = DateTime(2026, 12, 19, 12);

    test('aktif di perangkat lain ditolak, pesan menyebut perangkat', () {
      final tolak = alasanTolakMasukAkun(
        [_catatan(masukPada: DateTime(2026, 12, 19, 8, 15), terakhirAktif: DateTime(2026, 12, 19, 11, 55))],
        akun: della,
        deviceId: _deviceSaya,
        sekarang: sekarang,
      );
      expect(tolak, contains('HP Della'));
      expect(tolak, contains('08:15'));
      expect(tolak, contains('Perangkat & Log Masuk'));
    });

    test('perangkat sama / sudah keluar / kedaluwarsa boleh masuk', () {
      expect(
        alasanTolakMasukAkun([_catatan(deviceId: _deviceSaya)], akun: della, deviceId: _deviceSaya, sekarang: sekarang),
        isNull,
        reason: 'masuk lagi di perangkat yang sama selalu boleh',
      );
      expect(
        alasanTolakMasukAkun(
          [_catatan(keluarPada: DateTime(2026, 12, 19, 11), caraKeluar: 'sendiri')],
          akun: della,
          deviceId: _deviceSaya,
          sekarang: sekarang,
        ),
        isNull,
      );
      expect(
        alasanTolakMasukAkun(
          [_catatan(masukPada: DateTime(2026, 12, 17, 8), terakhirAktif: DateTime(2026, 12, 17, 20))],
          akun: della,
          deviceId: _deviceSaya,
          sekarang: sekarang,
        ),
        isNull,
        reason: 'detak berhenti >24 jam = kedaluwarsa, tidak mengunci selamanya',
      );
      // Offline seharian: detak 20 jam lalu masih menghalangi.
      expect(
        alasanTolakMasukAkun(
          [_catatan(masukPada: DateTime(2026, 12, 18, 16), terakhirAktif: DateTime(2026, 12, 18, 16))],
          akun: della,
          deviceId: _deviceSaya,
          sekarang: sekarang,
        ),
        isNotNull,
      );
    });

    test('gabung catatan: tertutup menang, detak terbaru menang', () {
      final aktifLokal = _catatan(terakhirAktif: DateTime(2026, 12, 19, 11));
      final tertutupAwan = _catatan(
        terakhirAktif: DateTime(2026, 12, 19, 10),
        keluarPada: DateTime(2026, 12, 19, 11, 30),
        caraKeluar: 'owner',
      );
      expect(gabungCatatanLogin([aktifLokal], [tertutupAwan]).single.aktif, isFalse,
          reason: 'dikeluarkan Owner di awan menang atas salinan aktif lokal');
      expect(gabungCatatanLogin([tertutupAwan], [aktifLokal]).single.aktif, isFalse,
          reason: 'salinan aktif tidak membuka lagi yang sudah tertutup');
      final detakBaru = _catatan(terakhirAktif: DateTime(2026, 12, 19, 11, 45));
      expect(gabungCatatanLogin([aktifLokal], [detakBaru]).single.terakhirAktif, DateTime(2026, 12, 19, 11, 45));
    });

    test('round-trip JSON catatan + sesi perangkat; sesi lama terbaca', () {
      final c = _catatan(keluarPada: DateTime(2026, 12, 19, 17), caraKeluar: 'owner');
      final balik = CatatanLogin.fromJson(c.toJson());
      expect(balik.namaPerangkat, 'HP Della');
      expect(balik.caraKeluar, 'owner');
      expect(balik.aktif, isFalse);

      final sesi = SesiKasir(
        branchId: 'c1',
        dibukaPada: DateTime(2026, 12, 19, 8),
        modalAwal: 200000,
        namaKasir: 'Della',
        perangkatBuka: 'Tablet Kasir',
        perangkatTutup: 'HP Owner',
      );
      final sesiBalik = SesiKasir.fromJson(sesi.toJson());
      expect(sesiBalik.perangkatBuka, 'Tablet Kasir');
      expect(sesiBalik.perangkatTutup, 'HP Owner');
      final lama = SesiKasir.fromJson({'id': 's1', 'branchId': 'c1', 'dibukaPada': '2026-12-01T08:00:00', 'modalAwal': 100000});
      expect(lama.perangkatBuka, isNull);
      expect(lama.perangkatTutup, isNull);
    });
  });

  group('gabungan sesi tertutup menang (video 19 Des)', () {
    Map<String, dynamic> sesiJson({required bool tertutup, String? cap, String catatan = ''}) => {
          'id': 's1',
          'branchId': 'c1',
          'dibukaPada': '2026-12-19T08:00:00',
          'modalAwal': 200000,
          'namaKasir': 'Della',
          'ditutupPada': tertutup ? '2026-12-19T11:57:00' : null,
          'tunaiFisik': tertutup ? 200000 : null,
          'pengeluaranLaci': tertutup ? 10000 : null,
          'catatan': catatan,
          if (cap != null) 'diubahPada': cap,
        };

    HasilGabungBaris gabung({
      required Map<String, dynamic> lokal,
      required Map<String, dynamic> snapshot,
      List<Map<String, dynamic>> baris = const [],
      Map<String, dynamic>? blob,
      Set<String> kotorSesi = const {},
    }) {
      return gabungBarisEkstra(
        lokal: DataEkstra(sesi: [SesiKasir.fromJson(lokal)]),
        snapshot: DataEkstra(sesi: [SesiKasir.fromJson(snapshot)]),
        dikenal: const {
          'x:sesi': {'s1'}
        },
        kotor: {'x:sesi': kotorSesi},
        barisServer: baris,
        blobServer: blob,
        strukKotor: false,
        draftKotor: false,
        sekarang: DateTime(2026, 12, 19, 12),
      );
    }

    test('edit lokal terbuka kalah dari baris tertutup', () {
      final hasil = gabung(
        lokal: sesiJson(tertutup: false, catatan: 'edit catatan'),
        snapshot: sesiJson(tertutup: false),
        kotorSesi: {'s1'},
        baris: [
          {'jenis': 'sesi', 'id': 's1', 'data': sesiJson(tertutup: true, cap: '2026-12-19T04:57:00Z')},
        ],
      );
      expect(hasil.gabungan.sesi.single.terbuka, isFalse);
      expect(hasil.upsert.where((u) => u['jenis'] == 'sesi'), isEmpty, reason: 'salinan terbuka tidak di-upsert menimpa penutupan');
    });

    test('blob terbuka cap lebih baru kalah dari baris tertutup', () {
      final hasil = gabung(
        lokal: sesiJson(tertutup: false),
        snapshot: sesiJson(tertutup: false),
        baris: [
          {'jenis': 'sesi', 'id': 's1', 'data': sesiJson(tertutup: true, cap: '2026-12-19T04:57:00Z')},
        ],
        blob: {
          'sesi': [sesiJson(tertutup: false, cap: '2026-12-19T05:30:00Z', catatan: 'unggahan basi perangkat lama')],
        },
      );
      expect(hasil.gabungan.sesi.single.terbuka, isFalse);
    });

    test('blob tertutup perangkat lama tetap diimpor atas baris terbuka', () {
      final hasil = gabung(
        lokal: sesiJson(tertutup: false),
        snapshot: sesiJson(tertutup: false),
        baris: [
          {'jenis': 'sesi', 'id': 's1', 'data': sesiJson(tertutup: false, cap: '2026-12-19T01:00:00Z')},
        ],
        blob: {
          'sesi': [sesiJson(tertutup: true)],
        },
      );
      expect(hasil.gabungan.sesi.single.terbuka, isFalse);
      expect(hasil.upsert.where((u) => u['jenis'] == 'sesi'), isNotEmpty);
    });

    test('gabung blob lama: tertutup server menang atas edit lokal terbuka', () {
      final hasil = gabungEkstra(
        lokal: DataEkstra(sesi: [SesiKasir.fromJson(sesiJson(tertutup: false, catatan: 'edit'))]),
        server: DataEkstra(sesi: [SesiKasir.fromJson(sesiJson(tertutup: true))]),
        dikenal: const {
          'x:sesi': {'s1'}
        },
        strukKotor: false,
        draftKotor: false,
        kotor: const {
          'x:sesi': {'s1'}
        },
      );
      expect(hasil.sesi.single.terbuka, isFalse);
    });

    test('riwayat login dipangkas 200, yang aktif tidak hilang', () {
      final banyak = [
        for (var i = 0; i < 210; i++)
          _catatan(
            id: 'l$i',
            masukPada: DateTime(2026, 12, 1).add(Duration(hours: i)),
            keluarPada: DateTime(2026, 12, 1).add(Duration(hours: i, minutes: 30)),
            caraKeluar: 'sendiri',
          ),
        _catatan(id: 'l-aktif', masukPada: DateTime(2026, 11, 1)),
      ];
      final hasil = gabungBarisEkstra(
        lokal: DataEkstra(loginPerangkat: banyak),
        snapshot: DataEkstra(loginPerangkat: banyak),
        dikenal: {
          'x:loginPerangkat': {for (final c in banyak) c.id}
        },
        kotor: const {},
        barisServer: [
          for (final c in banyak) {'jenis': 'loginPerangkat', 'id': c.id, 'data': c.toJson()},
        ],
        blobServer: null,
        strukKotor: false,
        draftKotor: false,
        sekarang: DateTime(2026, 12, 19, 12),
      );
      expect(hasil.gabungan.loginPerangkat.length, 201);
      expect(hasil.gabungan.loginPerangkat.any((c) => c.id == 'l-aktif' && c.aktif), isTrue);
      expect(hasil.hapusBaris.where((h) => h.jenis == 'loginPerangkat').length, 10);
    });
  });

  group('SSO di aplikasi', () {
    testWidgets('akun bebas: login jalan, catatan aktif perangkat ini dibuat', (tester) async {
      await _bukaAplikasi(tester);
      expect(find.byType(LoginKasirScreen), findsOneWidget);
      await _login(tester, 'Della', '1234');
      expect(find.byType(LoginKasirScreen), findsNothing);
      final catatan = await _catatanTersimpan();
      final aktif = catatan.where((c) => c.aktif).toList();
      expect(aktif.length, 1);
      expect(aktif.single.namaAkun, 'Della');
      expect(aktif.single.deviceId, _deviceSaya);
      expect(aktif.single.namaPerangkat, 'Tablet Kasir');
    });

    testWidgets('akun dipegang perangkat lain ditolak; sesudah keluar boleh', (tester) async {
      var pegangan = _catatan();
      jahitanTarikCatatanLogin = (_) async => [pegangan];
      await _bukaAplikasi(tester);
      await _login(tester, 'Della', '1234');
      expect(find.byType(LoginKasirScreen), findsOneWidget, reason: 'tetap di layar login');
      expect(find.textContaining('sedang masuk di HP Della'), findsOneWidget);
      // Perangkat lain keluar → pemeriksaan berikutnya lolos.
      pegangan = _catatan(keluarPada: DateTime.now(), caraKeluar: 'sendiri');
      // Masih di langkah PIN yang sama: ketik PIN lagi.
      for (final d in '1234'.split('')) {
        await tester.tap(find.text(d));
        await tester.pump(const Duration(milliseconds: 150));
      }
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump();
      expect(find.byType(LoginKasirScreen), findsNothing);
      final aktif = (await _catatanTersimpan()).where((c) => c.aktif).toList();
      expect(aktif.single.deviceId, _deviceSaya);
    });

    testWidgets('offline: cache dipegang lain tetap ditolak, cache bebas boleh', (tester) async {
      jahitanTarikCatatanLogin = (_) async => null; // awan tak terjangkau
      await _bukaAplikasi(tester, catatanAwal: [_catatan()]);
      await _login(tester, 'Della', '1234');
      expect(find.textContaining('sedang masuk di HP Della'), findsOneWidget);
      // Akun lain yang bebas tetap bisa masuk offline.
      await tester.tap(find.text('Bukan saya — ganti nama'));
      await tester.pump(const Duration(milliseconds: 400));
      await _login(tester, 'Bang', '1111');
      expect(find.byType(LoginKasirScreen), findsNothing);
    });

    testWidgets('login ulang perangkat sama boleh, catatan aktif tidak menumpuk', (tester) async {
      jahitanTarikCatatanLogin = (_) async => null;
      await _bukaAplikasi(tester, catatanAwal: [_catatan(deviceId: _deviceSaya, namaPerangkat: 'Tablet Kasir')]);
      await _login(tester, 'Della', '1234');
      expect(find.byType(LoginKasirScreen), findsNothing);
      final catatan = await _catatanTersimpan();
      expect(catatan.where((c) => c.aktif && c.akunId == 'k-della').length, 1);
      expect(catatan.where((c) => !c.aktif && c.caraKeluar == 'sendiri').length, 1);
    });

    testWidgets('dikeluarkan Owner: keluar sendiri saat sinkron, keranjang utuh', (tester) async {
      jahitanTarikCatatanLogin = (_) async => [];
      await _bukaAplikasi(tester, prefsTambahan: {
        'avoera.keranjang.v1': jsonEncode({
          'items': [
            {'menuId': 'k1', 'qty': 1, 'unitPrice': 18000},
          ],
          'counter': 1043,
          'jenis': 'Dine-in',
        }),
      });
      await _login(tester, 'Della', '1234');
      expect(find.byType(LoginKasirScreen), findsNothing);
      // Owner mengeluarkan dari perangkat lain; sinkron
      // berkala berikutnya membawa kabarnya.
      jahitanSinkron = () => _hasilEcho(paksaTutupSaya: true);
      await tester.pump(const Duration(seconds: 46));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump();
      expect(find.byType(LoginKasirScreen), findsOneWidget, reason: 'keluar sendiri ke layar login');
      expect(find.textContaining('dikeluarkan oleh Owner'), findsWidgets);
      final prefs = await SharedPreferences.getInstance();
      final draf = jsonDecode(prefs.getString('avoera.keranjang.v1')!) as Map<String, dynamic>;
      expect((draf['items'] as List).length, 1, reason: 'keranjang tidak dibersihkan');
      // Toast 6 detik dibiarkan lewat supaya tidak menggantung.
      await tester.pump(const Duration(seconds: 7));
    });
  });

  group('halaman log + tutup kasir', () {
    testWidgets('Owner: log tampil, keluarkan paksa, ganti nama perangkat', (tester) async {
      jahitanTarikCatatanLogin = (_) async => [];
      await _bukaAplikasi(tester, catatanAwal: [
        _catatan(),
        _catatan(
          id: 'l-lama',
          akunId: 'k-bang',
          namaAkun: 'Bang',
          deviceId: 'd-hp-owner',
          namaPerangkat: 'HP Owner',
          masukPada: DateTime.now().subtract(const Duration(days: 1)),
          keluarPada: DateTime.now().subtract(const Duration(hours: 20)),
          caraKeluar: 'sendiri',
        ),
      ]);
      await _login(tester, 'Bang', '1111');
      await tester.tap(find.text('Pengaturan').first);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.scrollUntilVisible(
        find.text('Perangkat & Log Masuk'),
        200,
        scrollable: find.descendant(of: find.byType(PengaturanScreen), matching: find.byType(Scrollable)),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('Perangkat & Log Masuk'));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(PerangkatLogScreen), findsOneWidget);
      expect(find.textContaining('Della · HP Della'), findsWidgets);
      expect(find.textContaining('Bang · HP Owner'), findsWidgets);
      expect(find.textContaining('keluar sendiri'), findsWidgets);
      // Keluarkan Della yang nyangkut di HP-nya.
      await tester.tap(find.text('Keluarkan').first);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text('Keluarkan').last);
      await tester.pump(const Duration(milliseconds: 600));
      final catatan = await _catatanTersimpan();
      final della = catatan.firstWhere((c) => c.id == 'l1');
      expect(della.aktif, isFalse);
      expect(della.caraKeluar, 'owner');
      // Ganti nama perangkat ini.
      await tester.tap(find.text('Tablet Kasir').first);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.enterText(find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField)), 'Tablet Depan');
      await tester.tap(find.text('Simpan'));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Tablet Depan'), findsWidgets);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('avoera.namaperangkat.v1'), 'Tablet Depan');
    });

    testWidgets('kasir tidak melihat menu Perangkat & Log Masuk', (tester) async {
      jahitanTarikCatatanLogin = (_) async => [];
      await _bukaAplikasi(tester);
      await _login(tester, 'Della', '1234');
      await tester.tap(find.text('Pengaturan').first);
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Perangkat & Log Masuk'), findsNothing);
    });

    testWidgets('lembar sukses hanya bila tutup benar-benar berhasil', (tester) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final sesi = SesiKasir(branchId: 'c1', dibukaPada: DateTime(2026, 12, 19, 8), modalAwal: 200000, namaKasir: 'Della');
      const ringkasan = RingkasanSesi(jumlahTransaksi: 0, totalPenjualan: 0, totalTunai: 0, totalQris: 0, totalDiskon: 0, totalPengeluaran: 0);
      var hasilTutup = false;
      await tester.pumpWidget(MaterialApp(
        theme: buildTheme(),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => Center(
              child: ElevatedButton(
                onPressed: () => showTutupKasirSheet(
                  ctx,
                  sesi: sesi,
                  ringkasan: ringkasan,
                  onTutup: (_, __, ___, ____) => hasilTutup,
                  onCetakLaporan: (_, __) async => null,
                ),
                child: const Text('Pemicu'),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('Pemicu'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '200000');
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.byType(PrimaryButton)));
      await tester.pumpAndSettle();
      expect(find.text('Kasir Ditutup'), findsNothing, reason: 'tutup gagal tidak boleh mengaku sukses');
      expect(find.textContaining('sudah tertutup'), findsWidgets);
      await tester.pump(const Duration(seconds: 6));
      // Tutup yang berhasil memunculkan lembar sukses.
      hasilTutup = true;
      await tester.tap(find.text('Pemicu'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '200000');
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.byType(PrimaryButton)));
      await tester.pumpAndSettle();
      expect(find.text('Kasir Ditutup'), findsOneWidget);
      await tester.tap(find.text('Lewati'));
      await tester.pump(const Duration(milliseconds: 600));
    });

    testWidgets('detail sesi menampilkan perangkat buka/tutup', (tester) async {
      final sesi = SesiKasir(
        branchId: 'c1',
        dibukaPada: DateTime(2026, 12, 19, 8),
        modalAwal: 200000,
        namaKasir: 'Della',
        ditutupPada: DateTime(2026, 12, 19, 17),
        tunaiFisik: 200000,
        pengeluaranLaci: 0,
        ditutupOleh: 'Bang',
        perangkatBuka: 'Tablet Kasir',
        perangkatTutup: 'HP Owner',
      );
      await tester.pumpWidget(MaterialApp(
        theme: buildTheme(),
        home: DetailSesiScreen(sesi: sesi, transactions: const [], expenses: const []),
      ));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Dibuka dari'), findsOneWidget);
      expect(find.text('Tablet Kasir'), findsOneWidget);
      expect(find.text('Ditutup dari'), findsOneWidget);
      expect(find.text('HP Owner'), findsOneWidget);
    });

    testWidgets('Produk tidak kosong: Bara + skala huruf besar + tablet potret', (tester) async {
      tester.view.physicalSize = const Size(800, 1280);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      AppColors.terapkanOverride(presetWarnaTema.firstWhere((p) => p.nama == 'Bara').peta);
      await tester.pumpWidget(MaterialApp(
        theme: buildTheme(),
        home: Scaffold(
          body: ProdukScreen(
            menus: seedMenus(),
            onAdd: (_) {},
            onChanged: (_) {},
            onDelete: (_) {},
            branchName: 'Avorea Cafe & Resto',
            ingredients: seedIngredients(),
            onBulkPrice: (_) {},
            onImport: (_) {},
            businessName: 'Avorea Cafe & Resto',
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
      expect(find.text('Produk'), findsWidgets);
      expect(find.textContaining('Kopi Susu'), findsWidgets);
    });
  });
}
