// Tes v0.32.0 — opname sekaligus semua bahan (permintaan
// Adnan 2026-12-01): satu halaman daftar semua bahan, isi
// hitung fisik per baris, selisih jumlah + rupiah tampil
// langsung, simpan sekali; hanya baris berubah yang dikirim.
import 'dart:io';

import 'package:avoera_pos/data.dart';
import 'package:avoera_pos/screens/opname_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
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
  });

  List<Ingredient> bahanUji() => [
        Ingredient(id: 'bA', name: 'Kopi Bubuk', stock: 10, unit: 'kg', minStock: 1, maxStock: 50, costPerUnit: 20000),
        Ingredient(id: 'bB', name: 'Gula Pasir', stock: 5, unit: 'kg', minStock: 1, maxStock: 50),
        Ingredient(id: 'bC', name: 'Susu Cair', stock: 8, unit: 'liter', minStock: 1, maxStock: 50, costPerUnit: 5000),
      ];

  testWidgets('isi beberapa baris → selisih + total rupiah tampil, simpan mengirim baris berubah saja', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    List<IsiOpname>? terkirim;
    String? catatanTerkirim;
    await tester.pumpWidget(MaterialApp(
      home: OpnameScreen(
        ingredients: bahanUji(),
        onSimpan: (isi, catatan) {
          terkirim = isi;
          catatanTerkirim = catatan;
        },
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Belum ada bahan yang berubah'), findsOneWidget);

    // Kopi 10 → 8: selisih −2 kg = −Rp40.000.
    await tester.enterText(find.byKey(const ValueKey('fisik-bA')), '8');
    await tester.pumpAndSettle();
    expect(find.textContaining('Selisih −2 kg'), findsOneWidget);
    expect(find.textContaining('−Rp40.000'), findsWidgets);
    expect(find.text('1 bahan berubah'), findsOneWidget);

    // Gula 5 → 9 (tanpa harga): +4 kg, nilai rupiah tidak ikut.
    await tester.enterText(find.byKey(const ValueKey('fisik-bB')), '9');
    await tester.pumpAndSettle();
    expect(find.textContaining('Selisih +4 kg'), findsOneWidget);
    expect(find.text('2 bahan berubah'), findsOneWidget);
    expect(find.textContaining('belum punya harga'), findsOneWidget);
    expect(find.text('Total selisih −Rp40.000'), findsOneWidget);

    // Susu diisi sama dengan stok: pas, tidak ikut terkirim.
    await tester.enterText(find.byKey(const ValueKey('fisik-bC')), '8');
    await tester.pumpAndSettle();
    expect(find.text('Pas, tidak ada selisih'), findsOneWidget);
    expect(find.text('2 bahan berubah'), findsOneWidget);

    await tester.tap(find.text('Simpan Opname'));
    await tester.pumpAndSettle();
    expect(terkirim, isNotNull);
    expect(terkirim!.length, 2);
    expect(terkirim!.map((i) => (i.bahan.id, i.fisik)), [('bA', 8.0), ('bB', 9.0)]);
    expect(catatanTerkirim, '');
  });

  testWidgets('isian bukan angka menghalangi simpan', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    var dipanggil = false;
    await tester.pumpWidget(MaterialApp(
      home: OpnameScreen(
        ingredients: bahanUji(),
        onSimpan: (_, _) => dipanggil = true,
      ),
    ));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('fisik-bA')), '8');
    await tester.enterText(find.byKey(const ValueKey('fisik-bB')), 'xyz');
    await tester.pumpAndSettle();
    expect(find.text('Bukan angka yang benar.'), findsOneWidget);
    await tester.tap(find.text('Simpan Opname'));
    await tester.pumpAndSettle();
    expect(find.textContaining('bukan angka — periksa lagi'), findsOneWidget);
    expect(dipanggil, isFalse);
  });
}
