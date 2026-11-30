// Tes v0.29.0 — dua permintaan Adnan 2026-11-30:
// (1) halaman Cabang khusus + Tarik Semua Data agar data
// antar cabang sinkron; (2) takaran resep per porsi jangan
// dalam kg — bahan kg ditulis dalam gram, liter dalam ml,
// konversi otomatis ke satuan stok.
import 'dart:io';

import 'package:avoera_pos/data.dart';
import 'package:avoera_pos/ikon.dart';
import 'package:avoera_pos/screens/cabang_screen.dart';
import 'package:avoera_pos/screens/kelola_stok_screen.dart';
import 'package:avoera_pos/theme.dart';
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

  group('satuan resep', () {
    test('faktor konversi & pilihan satuan', () {
      expect(faktorSatuanKeStok('gram', 'kg'), 0.001);
      expect(faktorSatuanKeStok('kg', 'kg'), 1);
      expect(faktorSatuanKeStok('ml', 'liter'), 0.001);
      expect(faktorSatuanKeStok('liter', 'liter'), 1);
      expect(faktorSatuanKeStok('pcs', 'kg'), 1);
      expect(faktorSatuanKeStok('gram', 'liter'), 1);
      expect(pilihanSatuanResep('kg'), ['kg', 'gram']);
      expect(pilihanSatuanResep('liter'), ['liter', 'ml']);
      expect(pilihanSatuanResep('pcs'), isEmpty);
    });

    test('kebutuhan & HPP dikonversi gram → kg', () {
      final kopi = Ingredient(id: 'b1', name: 'Biji Kopi', stock: 5, unit: 'kg', minStock: 1, maxStock: 100, costPerUnit: 135000, satuanResep: 'gram');
      final menu = MenuItem(id: 'm1', name: 'Espresso', category: 'Kopi', price: 15000, color: Colors.brown, icon: Ikon.coffee, recipe: [RecipeLine(ingredientId: 'b1', qty: 15)]);
      final kebutuhan = kebutuhanBahan(menu, [menu], ingredients: [kopi]);
      expect(kebutuhan['b1'], closeTo(0.015, 1e-9));
      // Tanpa daftar bahan: takaran mentah dalam satuan resep.
      expect(kebutuhanBahan(menu, [menu])['b1'], 15);
      // HPP: 15 gram × Rp135.000/kg = Rp2.025.
      expect(hppMenu(menu, [menu], [kopi]), 2025);
    });

    test('JSON satuanResep pulang-pergi; data lama bawaan = satuan stok', () {
      final b = Ingredient(id: 'b1', name: 'Susu', stock: 2, unit: 'liter', minStock: 1, maxStock: 10, satuanResep: 'ml');
      final pulang = Ingredient.fromJson(b.toJson());
      expect(pulang.satuanResep, 'ml');
      final lama = Ingredient.fromJson({'id': 'b2', 'name': 'Gula', 'stock': 1, 'unit': 'kg', 'minStock': 1, 'maxStock': 5, 'costPerUnit': 0});
      expect(lama.satuanResep, 'kg');
    });

    testWidgets('editor bahan: chip gram tampil untuk kg & pilihan tersimpan', (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final ing = Ingredient(id: 'b1', name: 'Biji Kopi Arabika', stock: 5, unit: 'kg', minStock: 1, maxStock: 100, costPerUnit: 135000);
      String? satuanLama;
      await tester.pumpWidget(MaterialApp(
        theme: buildTheme(),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => Center(
              child: ElevatedButton(
                onPressed: () => showIngredientEditor(
                  ctx,
                  initial: ing,
                  onAdd: (_) {},
                  onChanged: () {},
                  onDelete: (_) {},
                  onSatuanResepBerubah: (_, lama) => satuanLama = lama,
                ),
                child: const Text('Buka'),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('Buka'));
      await tester.pumpAndSettle();
      expect(find.text('Satuan Resep — takaran per porsi'), findsOneWidget);
      await tester.ensureVisible(find.text('gram'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('gram'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Simpan Perubahan'));
      await tester.pumpAndSettle();
      expect(ing.satuanResep, 'gram');
      expect(satuanLama, 'kg');
      await tester.pump(const Duration(milliseconds: 700));
    });
  });

  group('halaman cabang', () {
    final kini = DateTime(2026, 11, 30, 10, 0);
    List<TxRecord> transaksi() => [
          TxRecord(id: 't1', total: 10000, method: 'Tunai', at: kini, items: 1, branchId: 'c2', status: 'Lunas'),
          TxRecord(id: 't2', total: 15000, method: 'Tunai', at: kini, items: 2, branchId: 'c2', status: 'Lunas'),
          TxRecord(id: 't3', total: 99000, method: 'Tunai', at: kini, items: 1, branchId: 'c2', status: 'Batal'),
          TxRecord(id: 't4', total: 20000, method: 'Tunai', at: kini, items: 1, branchId: 'c1', status: 'Lunas'),
        ];

    Widget layar({required bool cloudAktif, ValueChanged<Branch>? onSwitch, Future<void> Function()? onTarik}) => MaterialApp(
          theme: buildTheme(),
          home: CabangScreen(
            ambilBranches: () => [Branch(id: 'c1', name: 'Cabang Utama'), Branch(id: 'c2', name: 'Cabang Kedua')],
            ambilActiveBranchId: () => 'c1',
            transactions: transaksi(),
            ambilCloudAktif: () => cloudAktif,
            ambilLabelSinkron: () => '30 Nov 15.40',
            onSwitchBranch: onSwitch ?? (_) {},
            onEditBranch: null,
            onDeleteBranch: (_) {},
            onOpenBranchWizard: () async {},
            onTarikSemuaData: onTarik ?? () async {},
          ),
        );

    testWidgets('daftar + statistik + pindah cabang + tarik data', (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      Branch? pindah;
      var tarik = 0;
      await tester.pumpWidget(layar(
        cloudAktif: true,
        onSwitch: (b) => pindah = b,
        onTarik: () async => tarik++,
      ));
      await tester.pumpAndSettle();
      expect(find.text('Tarik Semua Data'), findsOneWidget);
      expect(find.text('Sinkron terakhir: 30 Nov 15.40'), findsOneWidget);
      expect(find.text('Aktif'), findsOneWidget);
      // Statistik cabang kedua: 2 lunas (yang Batal tidak dihitung), omzet Rp25.000.
      expect(find.textContaining('2 transaksi lunas · omzet Rp25.000'), findsOneWidget);
      await tester.tap(find.text('Cabang Kedua'));
      await tester.pumpAndSettle();
      expect(pindah?.id, 'c2');
      await tester.tap(find.text('Tarik Semua Data'));
      await tester.pumpAndSettle();
      expect(tarik, 1);
      expect(find.text('Selesai — data semua cabang sudah ditarik.'), findsOneWidget);
    });

    testWidgets('awan mati: tombol tarik nonaktif + penjelasan tampil', (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      var tarik = 0;
      await tester.pumpWidget(layar(cloudAktif: false, onTarik: () async => tarik++));
      await tester.pumpAndSettle();
      expect(find.textContaining('Sinkron awan belum menyala'), findsOneWidget);
      await tester.tap(find.text('Tarik Semua Data'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(tarik, 0);
    });
  });
}
