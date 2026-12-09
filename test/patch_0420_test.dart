// Patch v0.42.0 — tombol Tutup Kasir langsung di halaman
// Kasir (permintaan Adnan 2026-12-09, dari tangkapan layar
// halaman Kasir): kasir tidak perlu membuka halaman Sesi
// Kasir hanya untuk menutup sesi. Tombol membuka lembar
// Tutup Kasir yang sama; tampil hanya saat sesi terbuka.

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:avoera_pos/data.dart';
import 'package:avoera_pos/screens/kasir_screen.dart';
import 'package:avoera_pos/theme.dart';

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

Widget _bungkus({required bool sesiTerbuka, VoidCallback? onTutupKasir}) {
  return MaterialApp(
    theme: buildTheme(),
    home: Scaffold(
      body: KasirScreen(
        cart: const [],
        menus: const [],
        servicePercent: 0,
        taxPercent: 0,
        kitchenEnabled: false,
        onAdd: (_, _, _, _) {},
        onInc: (_) {},
        onDec: (_) {},
        onRemove: (_) {},
        onCheckout: (m, o, p, {int? tamu, String? namaPelanggan, List<BagianBayar>? bagian}) {},
        promos: const [],
        sesiTerbuka: sesiTerbuka,
        onTutupKasir: onTutupKasir,
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await _muatFont();
  });

  testWidgets('sesi terbuka: tombol Tutup Kasir tampil di kepala Kasir dan bisa diketuk', (tester) async {
    var diketuk = 0;
    await tester.pumpWidget(_bungkus(sesiTerbuka: true, onTutupKasir: () => diketuk++));
    await tester.pump();
    final tombol = find.widgetWithText(OutlinedButton, 'Tutup Kasir');
    expect(tombol, findsOneWidget);
    await tester.tap(tombol);
    await tester.pump();
    expect(diketuk, 1);
  });

  testWidgets('sesi tertutup: tombol Tutup Kasir tidak tampil', (tester) async {
    await tester.pumpWidget(_bungkus(sesiTerbuka: false, onTutupKasir: () {}));
    await tester.pump();
    expect(find.widgetWithText(OutlinedButton, 'Tutup Kasir'), findsNothing);
    expect(find.textContaining('Kasir belum dibuka'), findsOneWidget);
  });

  testWidgets('tanpa callback: tombol tidak tampil walau sesi terbuka', (tester) async {
    await tester.pumpWidget(_bungkus(sesiTerbuka: true, onTutupKasir: null));
    await tester.pump();
    expect(find.widgetWithText(OutlinedButton, 'Tutup Kasir'), findsNothing);
  });
}
