// Patch v0.36.0 — tampilan kembalian dibuat jauh lebih
// kelihatan (kata Adnan 2026-12-06 "bisa di-improve ga biar
// lebih keliatan"):
// - Halaman Pembayaran: kembalian jadi pita emerald penuh
//   dengan angka besar putih + uang diterima di kanan.
// - Dialog Pembayaran Berhasil: pita kembalian besar juga,
//   momen kasir menyerahkan uang kembali ke pelanggan.
// - HasilBayar kini membawa nilai kembalian.

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:avoera_pos/data.dart';
import 'package:avoera_pos/ikon.dart';
import 'package:avoera_pos/main.dart';
import 'package:avoera_pos/screens/pembayaran_screen.dart';
import 'package:avoera_pos/store.dart';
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

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('pembayaran tunai: pita kembalian besar + nilai ikut hasil', (tester) async {
    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    HasilBayar? hasil;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () async {
                hasil = await Navigator.of(context).push<HasilBayar>(
                  MaterialPageRoute(
                    builder: (_) => const PembayaranScreen(
                      subtotal: 20000,
                      service: 1000,
                      tax: 2000,
                      grandTotal: 23000,
                      servicePercent: 5,
                      taxPercent: 10,
                    ),
                  ),
                );
              },
              child: const Text('Buka Bayar'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('Buka Bayar'));
    await tester.pumpAndSettle();
    // Kolom nominal = TextField ber-prefix 'Rp ' yang BUKAN
    // kolom bagian campuran (tanpa ValueKey bagian-).
    final kolom = find.byWidgetPredicate((w) => w is TextField && w.decoration?.prefixText == 'Rp ' && w.key == null);
    await tester.enterText(kolom, '50000');
    await tester.pumpAndSettle();
    expect(find.text('Kembalian'), findsOneWidget);
    expect(find.text('Rp27.000'), findsOneWidget);
    expect(find.text('Diterima'), findsOneWidget);
    await tester.tap(find.text('Proses Bayar'));
    await tester.pumpAndSettle();
    expect(hasil, isNotNull);
    expect(hasil!.kembalian, 27000);
  });

  testWidgets('dialog berhasil menampilkan kembalian besar', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({'avoera.settings.v1': '{"onboarded":true}'});
    await LocalStore.saveMenus([
      MenuItem(id: 'm-uji', name: 'Kopi Uji', category: 'Kopi', price: 10000, color: Colors.brown, icon: Ikon.coffee),
    ]);
    await tester.pumpWidget(const KasirFnbApp());
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(BarNavigasiBawah), matching: find.text('Kasir')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Kopi Uji'), 200, scrollable: find.byType(Scrollable).last);
    await tester.tap(find.text('Kopi Uji'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Tambah ·'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lihat Keranjang'));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.text('Bayar Sekarang')));
    await tester.pumpAndSettle();
    // Total Kopi Uji: 10.000 + layanan 5% + pajak 10% =
    // 11.500. Bayar 50.000 → kembalian 38.500.
    final kolom = find.descendant(
      of: find.byType(PembayaranScreen),
      matching: find.byWidgetPredicate((w) => w is TextField && w.decoration?.prefixText == 'Rp '),
    );
    await tester.scrollUntilVisible(kolom, 150, scrollable: find.descendant(of: find.byType(PembayaranScreen), matching: find.byType(Scrollable)).first);
    await tester.enterText(kolom, '50000');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Proses Bayar'));
    await tester.pumpAndSettle();
    expect(find.text('Pembayaran Berhasil'), findsOneWidget);
    expect(find.descendant(of: find.byType(AlertDialog), matching: find.text('Kembalian')), findsOneWidget);
    expect(find.descendant(of: find.byType(AlertDialog), matching: find.text('Rp38.500')), findsOneWidget);
    await tester.tap(find.text('Selesai'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 600));
  });
}
