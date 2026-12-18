import 'dart:io';

import 'package:avoera_pos/main.dart';
import 'package:avoera_pos/screens/masuk_awal_screen.dart';
import 'package:avoera_pos/screens/onboarding_screen.dart' show hashPin;
import 'package:avoera_pos/store.dart';
import 'package:avoera_pos/sync.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Uji masuk pertama (v0.54.0): pemasangan baru membuka satu
// layar pilihan — Sudah Punya Usaha / Usaha Baru — bukan
// wizard panjang. Jalur Usaha Baru: nama usaha + akun Owner
// pertama (PIN 4 angka) → Kode Usaha dibuatkan → masuk
// Beranda siap isi menu. Rincian gabung/QR/keluar usaha
// dikunci di patch_0540_test.dart.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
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
    // Huruf khas v0.12.0 ikut dimuat — tanpa ini judul/angka
    // jatuh ke font uji raksasa dan lebar teksnya mengecoh.
    final jakarta = FontLoader('Plus Jakarta Sans');
    for (final f in ['PlusJakartaSans-Regular.ttf', 'PlusJakartaSans-Medium.ttf', 'PlusJakartaSans-SemiBold.ttf', 'PlusJakartaSans-Bold.ttf', 'PlusJakartaSans-ExtraBold.ttf']) {
      jakarta.addFont(Future.value(ByteData.view((await File('/home/hatch/workspace/projects/avoera-pos/assets/fonts/$f').readAsBytes()).buffer)));
    }
    await jakarta.load();
    final lucide = FontLoader('Lucide');
    final lucideBytes = await File('/home/hatch/workspace/projects/avoera-pos/assets/fonts/Lucide.ttf').readAsBytes();
    lucide.addFont(Future.value(ByteData.view(lucideBytes.buffer)));
    await lucide.load();
  });

  tearDown(() {
    jahitanSinkron = null;
    jahitanSinkronTarikDulu = null;
    jahitanPeriksaKodeUsaha = null;
  });

  testWidgets('Install pertama: layar pilihan → Usaha Baru → masuk Beranda', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1170, 3600);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    // Awan simulasi: kode calon selalu bebas, sinkron
    // pertama berhasil tanpa mengubah data lokal.
    jahitanPeriksaKodeUsaha = (kode) async => const InfoKodeUsaha(ada: false);
    jahitanSinkron = () async {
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

    await tester.pumpWidget(const KasirFnbApp());
    // Splash 1,5 detik + muat data lokal.
    await tester.pump(const Duration(milliseconds: 1700));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();

    expect(find.byType(LayarMasukAwal), findsOneWidget);
    expect(find.text('Sudah Punya Usaha'), findsOneWidget);
    expect(find.text('Usaha Baru'), findsOneWidget);

    await tester.tap(find.text('Usaha Baru'));
    await tester.pump();
    expect(find.text('Buat Usaha & Mulai'), findsOneWidget);

    final kolom = find.byType(TextField);
    await tester.enterText(kolom.at(0), 'Kopi Uji');
    await tester.enterText(kolom.at(1), 'Adnan');
    await tester.enterText(kolom.at(2), '1234');
    await tester.enterText(kolom.at(3), '9999');
    await tester.pump();
    await tester.tap(find.text('Buat Usaha & Mulai'));
    await tester.pump();
    expect(find.text('Ulangi PIN tidak sama.'), findsOneWidget, reason: 'PIN beda harus ditolak');

    await tester.enterText(kolom.at(3), '1234');
    await tester.pump();
    await tester.tap(find.text('Buat Usaha & Mulai'));
    // Perayaan sambutan 2,3 detik, lalu Beranda.
    for (var i = 0; i < 20 && find.text('Penjualan hari ini').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(find.text('Penjualan hari ini'), findsOneWidget);
    expect(find.text('Cabang Utama'), findsWidgets);

    final data = await LocalStore.load();
    expect(data.settings.onboarded, isTrue);
    expect(data.settings.businessName, 'Kopi Uji');
    expect(data.settings.businessKey, matches(RegExp(r'^kopi-uji-[a-z0-9]{4}$')));
    expect(data.settings.branches.single.name, 'Cabang Utama');
    expect(data.settings.pinHash, hashPin('1234'));
    expect(data.settings.pinHash.contains('1234'), isFalse, reason: 'PIN mentah tidak boleh tersimpan');
    expect(data.kasir.single.nama, 'Adnan');
    expect(data.kasir.single.isOwner, isTrue);
    expect(data.menus, isEmpty, reason: 'usaha baru siap isi menu, bukan data contoh');
    await tester.pump(const Duration(seconds: 5));
  });
}
