// Patch v0.40.0 — varian menu MODEL B (keputusan Adnan
// 2026-12-08; permintaan klien pilot yang memakai 3 ukuran
// cup — tiap ukuran beda harga, resep, HPP & margin):
// - VarianMenu + MenuItem.varian: JSON round-trip, data lama
//   tanpa kunci 'varian' tetap terbaca.
// - Rantai HPP sadar varian: kebutuhanBahan & rincianHppMenu
//   memakai resep + kemasan + waste varian yang cocok.
// - hitungMarginMenu: satu entri PER VARIAN untuk menu
//   bervarian (label 'Menu · Varian'), satu entri untuk menu
//   biasa.
// - Kasir: sheet menu bervarian menampilkan chip varian;
//   memilih varian kedua meneruskan nama & harga varian itu
//   ke onAdd; tambah cepat menu bervarian membuka sheet.
// - Ujung ke ujung: menjual varian memotong stok sesuai
//   resep VARIAN yang dipilih — bukan resep dasar menu.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:avoera_pos/data.dart';
import 'package:avoera_pos/ikon.dart';
import 'package:avoera_pos/main.dart';
import 'package:avoera_pos/screens/kasir_screen.dart';
import 'package:avoera_pos/store.dart';
import 'package:avoera_pos/theme.dart';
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

// Bahan contoh: satuan resep = satuan stok supaya hitungan
// tangan sederhana (faktor konversi 1).
Ingredient _alpukat({double stok = 1000}) => Ingredient(id: 'alpukat', name: 'Alpukat', stock: stok, unit: 'gram', minStock: 0, maxStock: 5000, costPerUnit: 50);
Ingredient _gula({double stok = 500}) => Ingredient(id: 'gula', name: 'Gula', stock: stok, unit: 'gram', minStock: 0, maxStock: 5000, costPerUnit: 20);
Ingredient _susu({double stok = 300}) => Ingredient(id: 'susu', name: 'Susu', stock: stok, unit: 'ml', minStock: 0, maxStock: 5000, costPerUnit: 30);

/// Menu contoh 2 varian. Resep dasar SENGAJA dibuat beda
/// jauh (alpukat 999) untuk membuktikan resep dasar TIDAK
/// dipakai bila nama varian cocok.
///
/// Hitungan tangan:
/// - Kecil (15.000): bahan 100×50 + 10×20 = 5.200; waste 0;
///   kemasan DI 500, TA 0 → HPP utama 5.700.
/// - Besar (25.000): bahan 200×50 + 20×20 + 50×30 = 11.900;
///   waste 10% → susut 1.190; kemasan DI 500, TA 1.000 →
///   HPP utama 14.090, HPP dine-in 13.590.
MenuItem _jusAlpukat() => MenuItem(
      id: 'jus',
      name: 'Jus Alpukat',
      category: 'Minuman',
      price: 20000,
      color: Colors.green,
      icon: Ikon.coffee,
      recipe: [RecipeLine(ingredientId: 'alpukat', qty: 999)],
      varian: [
        VarianMenu(
          id: 'v-kecil',
          nama: 'Kecil',
          harga: 15000,
          hargaOjol: 16000,
          resep: [RecipeLine(ingredientId: 'alpukat', qty: 100), RecipeLine(ingredientId: 'gula', qty: 10)],
          biayaKemasanDineIn: 500,
        ),
        VarianMenu(
          id: 'v-besar',
          nama: 'Besar',
          harga: 25000,
          resep: [
            RecipeLine(ingredientId: 'alpukat', qty: 200),
            RecipeLine(ingredientId: 'gula', qty: 20),
            RecipeLine(ingredientId: 'susu', qty: 50),
          ],
          biayaKemasanDineIn: 500,
          biayaKemasanTakeAway: 1000,
          persenWaste: 10,
        ),
      ],
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await _muatFont();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('VarianMenu & MenuItem: JSON round-trip + data lama tanpa varian', () {
    final menu = _jusAlpukat();
    final j = menu.toJson();
    expect(j['varian'], isA<List<dynamic>>());
    expect((j['varian'] as List).length, 2);
    final balik = MenuItem.fromJson(j);
    expect(balik.bervarian, isTrue);
    expect(balik.varian.length, 2);
    final besar = balik.varianDariNama('Besar');
    expect(besar, isNotNull);
    expect(besar!.harga, 25000);
    expect(besar.hargaOjol, 0);
    expect(besar.hargaOjolEfektif, 25000, reason: 'hargaOjol 0 = sama dengan harga');
    expect(besar.biayaKemasanTakeAway, 1000);
    expect(besar.persenWaste, 10);
    expect(besar.resep.length, 3);
    expect(besar.resep.first.qty, 200);
    final kecil = balik.varianDariNama('Kecil');
    expect(kecil!.hargaOjolEfektif, 16000);
    // Harga tampil = harga termurah; ojol tampil = ojol efektif termurah.
    expect(balik.hargaTampil, 15000);
    expect(balik.hargaOjolTampil, 16000);
    // Nama tak dikenal → null (jatuh ke resep dasar).
    expect(balik.varianDariNama('Reguler'), isNull);
    expect(balik.resepEfektif('Reguler').single.qty, 999);
    expect(balik.resepEfektif('Kecil').length, 2);

    // Data lama: JSON tanpa kunci 'varian' sama sekali.
    final lama = MenuItem.fromJson({
      'id': 'm-lama',
      'name': 'Kopi Lama',
      'category': 'Kopi',
      'price': 12000,
      'color': 0xFF795548,
      'icon': 0xe000,
      'recipe': <dynamic>[],
      'bundle': <dynamic>[],
    });
    expect(lama.varian, isEmpty);
    expect(lama.bervarian, isFalse);
    expect(lama.hargaTampil, 12000);
  });

  test('namaVarianDariTeks: bagian sebelum " · " pertama', () {
    expect(namaVarianDariTeks('Besar · Less sugar'), 'Besar');
    expect(namaVarianDariTeks('Besar'), 'Besar');
    expect(namaVarianDariTeks('Reguler · Normal sugar'), 'Reguler');
    expect(namaVarianDariTeks(''), '');
  });

  test('kebutuhanBahan & rincianHppMenu per varian (hitungan tangan)', () {
    final menu = _jusAlpukat();
    final bahan = [_alpukat(), _gula(), _susu()];
    final menus = [menu];

    // Tanpa nama varian → resep dasar.
    final dasar = kebutuhanBahan(menu, menus, ingredients: bahan);
    expect(dasar, {'alpukat': 999.0});

    // Varian Kecil.
    final kecil = kebutuhanBahan(menu, menus, ingredients: bahan, namaVarian: 'Kecil');
    expect(kecil, {'alpukat': 100.0, 'gula': 10.0});
    final rKecil = rincianHppMenu(menu, menus, bahan, namaVarian: 'Kecil');
    expect(rKecil.bahan, 5200);
    expect(rKecil.susut, 0);
    expect(rKecil.kemasanDineIn, 500);
    expect(rKecil.kemasanTakeAway, 0);
    expect(rKecil.hppUtama, 5700);

    // Varian Besar — angka beda dari Kecil & dari dasar.
    final besar = kebutuhanBahan(menu, menus, ingredients: bahan, namaVarian: 'Besar');
    expect(besar, {'alpukat': 200.0, 'gula': 20.0, 'susu': 50.0});
    final rBesar = rincianHppMenu(menu, menus, bahan, namaVarian: 'Besar');
    expect(rBesar.bahan, 11900);
    expect(rBesar.susut, 1190);
    expect(rBesar.kemasanDineIn, 500);
    expect(rBesar.kemasanTakeAway, 1000);
    expect(rBesar.hppUtama, 14090);
    expect(rBesar.hppDineIn, 13590);

    // Nama tak dikenal → resep dasar (kompat data lama).
    final reguler = kebutuhanBahan(menu, menus, ingredients: bahan, namaVarian: 'Reguler');
    expect(reguler, {'alpukat': 999.0});
  });

  test('hitungMarginMenu: satu entri per varian, status & angka benar', () {
    final menu = _jusAlpukat();
    final biasa = MenuItem(id: 'kopi', name: 'Kopi Tubruk', category: 'Kopi', price: 10000, color: Colors.brown, icon: Ikon.coffee);
    final hasil = hitungMarginMenu(menus: [menu, biasa], ingredients: [_alpukat(), _gula(), _susu()]);
    expect(hasil.length, 3, reason: '2 varian + 1 menu biasa');
    // Urut margin terkecil dulu: Besar 43,64% < Kecil 62%.
    final besar = hasil[0];
    expect(besar.label, 'Jus Alpukat · Besar');
    expect(besar.varian?.id, 'v-besar');
    expect(besar.harga, 25000);
    expect(besar.hpp, 14090);
    expect(besar.untung, 10910);
    expect(besar.persen, closeTo(43.64, 0.01));
    expect(besar.status, StatusMargin.terhitung);
    final kecil = hasil[1];
    expect(kecil.label, 'Jus Alpukat · Kecil');
    expect(kecil.harga, 15000);
    expect(kecil.hpp, 5700);
    expect(kecil.persen, closeTo(62.0, 0.01));
    expect(kecil.status, StatusMargin.terhitung);
    final kopi = hasil[2];
    expect(kopi.label, 'Kopi Tubruk');
    expect(kopi.varian, isNull);
    expect(kopi.status, StatusMargin.tanpaResep);
  });

  testWidgets('kasir: sheet menu bervarian — pilih varian kedua, harga & nama varian diteruskan', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final menu = _jusAlpukat();
    MenuItem? menuAdd;
    String? varianAdd;
    int? hargaAdd;
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: Scaffold(
        body: KasirScreen(
          cart: const [],
          menus: [menu],
          servicePercent: 0,
          taxPercent: 0,
          kitchenEnabled: false,
          onAdd: (m, v, harga, _) {
            menuAdd = m;
            varianAdd = v;
            hargaAdd = harga;
          },
          onInc: (_) {},
          onDec: (_) {},
          onRemove: (_) {},
          onCheckout: (_, _, _, {int? tamu, String? namaPelanggan, List<BagianBayar>? bagian}) {},
          promos: const [],
        ),
      ),
    ));
    await tester.pump();
    // Kartu menampilkan harga termurah dengan awalan 'Mulai'.
    expect(find.text('Mulai Rp15.000'), findsOneWidget);
    // Ketuk kartu → sheet dengan chip varian; bawaan varian
    // pertama (Kecil).
    await tester.tap(find.text('Jus Alpukat'));
    await tester.pumpAndSettle();
    expect(find.text('Kecil · Rp15.000'), findsOneWidget);
    expect(find.text('Besar · Rp25.000'), findsOneWidget);
    expect(find.text('Tambah · Rp15.000'), findsOneWidget);
    // Pilih varian kedua → tombol mengikuti harga varian itu.
    await tester.tap(find.text('Besar · Rp25.000'));
    await tester.pumpAndSettle();
    expect(find.text('Tambah · Rp25.000'), findsOneWidget);
    await tester.tap(find.text('Tambah · Rp25.000'));
    await tester.pumpAndSettle();
    expect(menuAdd?.id, 'jus');
    expect(varianAdd, 'Besar');
    expect(hargaAdd, 25000);
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('kasir: tambah cepat menu bervarian membuka sheet, tidak menebak varian', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final menu = _jusAlpukat();
    var jumlahAdd = 0;
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: Scaffold(
        body: KasirScreen(
          cart: const [],
          menus: [menu],
          servicePercent: 0,
          taxPercent: 0,
          kitchenEnabled: false,
          onAdd: (_, _, _, _) => jumlahAdd++,
          onInc: (_) {},
          onDec: (_) {},
          onRemove: (_) {},
          onCheckout: (_, _, _, {int? tamu, String? namaPelanggan, List<BagianBayar>? bagian}) {},
          promos: const [],
        ),
      ),
    ));
    await tester.pump();
    final kartu = find.ancestor(of: find.text('Jus Alpukat'), matching: find.byType(Material)).first;
    await tester.tap(find.descendant(of: kartu, matching: find.widgetWithIcon(IconButton, Ikon.add)));
    await tester.pumpAndSettle();
    expect(jumlahAdd, 0, reason: 'Tombol + pada menu bervarian TIDAK boleh langsung menambah');
    expect(find.text('Besar · Rp25.000'), findsOneWidget, reason: 'Sheet varian harus terbuka');
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('ujung ke ujung: jual varian Besar — stok terpotong sesuai resep varian, bukan resep dasar', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({'avoera.settings.v1': '{"onboarded":true}'});
    await LocalStore.saveMenus([_jusAlpukat()]);
    await LocalStore.saveIngredients([_alpukat(), _gula(), _susu()]);
    await tester.pumpWidget(const KasirFnbApp());
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(BarNavigasiBawah), matching: find.text('Kasir')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Jus Alpukat'), 200, scrollable: find.byType(Scrollable).last);
    await tester.tap(find.text('Jus Alpukat'));
    await tester.pumpAndSettle();
    // Pilih varian Besar di sheet.
    await tester.tap(find.text('Besar · Rp25.000'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Tambah ·'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lihat Keranjang'));
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byType(BottomSheet), matching: find.text('Besar')), findsOneWidget, reason: 'Keterangan keranjang harus nama varian');
    await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.text('Bayar Sekarang')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Uang pas'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Uang pas'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Proses Bayar'));
    await tester.pumpAndSettle();
    expect(find.text('Pembayaran Berhasil'), findsOneWidget);
    await tester.tap(find.text('Selesai'));
    await tester.pumpAndSettle();
    // Stok sesudah jual 1× varian Besar: alpukat 1000−200,
    // gula 500−20, susu 300−50. Resep dasar (alpukat 999)
    // TIDAK boleh terpakai.
    final loaded = await LocalStore.load();
    final stok = {for (final i in loaded.ingredients) i.id: i.stock};
    expect(stok['alpukat'], 800, reason: 'Resep varian Besar: alpukat 200 gram');
    expect(stok['gula'], 480, reason: 'Resep varian Besar: gula 20 gram');
    expect(stok['susu'], 250, reason: 'Resep varian Besar: susu 50 ml');
    expect(loaded.transactions.single.lines.single.total, 25000, reason: 'Harga baris = harga varian Besar');
    expect(loaded.transactions.single.lines.single.keterangan, 'Besar');
    await tester.pump(const Duration(milliseconds: 600));
  });
}
