// Patch v0.49.0 — Buka Kasir jadi HALAMAN PENUH.
//
// Riwayatnya: dialog tengah layar (v0.43.0) dilebarkan dua
// kali (v0.47.0 inset 16, v0.48.0 inset 8) tapi Adnan tetap
// bilang card-nya belum lebar — akhirnya: "jadikan 1
// halaman aja, jangan popup". Tes ini mengunci bentuk
// barunya: BukaKasirScreen selebar layar penuh, tidak ada
// AlertDialog, dan alur buka kasirnya tetap jalan.

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:avoera_pos/screens/sesi_kasir_screen.dart';
import 'package:avoera_pos/widgets.dart';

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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await _muatFont();
  });

  testWidgets('Buka Kasir = halaman selebar layar, bukan popup', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    String? nama;
    int? modal;
    await tester.pumpWidget(MaterialApp(
      home: SesiKasirScreen(
        sesi: const [],
        transactions: const [],
        expenses: const [],
        branchId: 'utama',
        branchName: 'Cabang Utama',
        onBuka: (n, m) {
          nama = n;
          modal = m;
        },
        onTutup: (_, __, ___, ____, _____) => true,
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Buka Kasir'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(BukaKasirScreen), findsOneWidget);
    final ukuran = tester.getSize(find.byType(BukaKasirScreen));
    expect(ukuran.width, 390, reason: 'halaman harus selebar layar penuh');
    expect(find.text('Rp 100K'), findsOneWidget);
    expect(find.text('Rp 1M'), findsOneWidget);

    // Alurnya tetap jalan: pilih chip lalu buka kasir.
    await tester.tap(find.text('Rp 200K'));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(BukaKasirScreen), matching: find.byType(PrimaryButton)));
    await tester.pumpAndSettle();
    expect(nama, '');
    expect(modal, 200000);
    expect(find.byType(BukaKasirScreen), findsNothing);
  });
}
