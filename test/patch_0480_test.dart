// Patch v0.48.0 — popup Buka Kasir dilebarkan LAGI.
//
// v0.47.0 mengurangi inset dialog dari bawaan 40 ke 16,
// tapi di HP Adnan popupnya masih terasa sempit (chip
// nominal Rp100K–1M seperti tertekuk). v0.48.0: inset 8 +
// padding isi 12 → popup hampir selebar layar di HP.
// Tes ini mengunci lebarnya supaya tidak menyempit lagi:
// di layar 390 lebar dialog harus minimal 360.

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await _muatFont();
  });

  testWidgets('dialog Buka Kasir hampir selebar layar HP', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      home: SesiKasirScreen(
        sesi: const [],
        transactions: const [],
        expenses: const [],
        branchId: 'utama',
        branchName: 'Cabang Utama',
        onBuka: (_, __) {},
        onTutup: (_, __, ___, ____) {},
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Buka Kasir'));
    await tester.pumpAndSettle();

    final ukuran = tester.getSize(find.byType(AlertDialog));
    expect(ukuran.width, greaterThanOrEqualTo(360), reason: 'lebar dialog ${ukuran.width} dari layar 390 — harus hampir selebar layar');
    await tester.pump(const Duration(milliseconds: 600));
  });
}
