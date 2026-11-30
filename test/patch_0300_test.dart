// Tes v0.30.0 — peningkatan HPP & Margin sesuai spesifikasi
// Adnan 2026-11-30: chip saring Belum Ada Resep, format
// ribuan & Reset pada Coba Harga, konfirmasi Simpan Harga,
// rincian bahan dalam satuan resep, kemasan dine-in/
// take-away + waste, ambang margin bawaan F&B 50/65 +
// migrasi, simulasi ojol, dan matriks menu engineering.
import 'dart:io';

import 'package:avoera_pos/data.dart';
import 'package:avoera_pos/ikon.dart';
import 'package:avoera_pos/screens/hpp_margin_screen.dart';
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

  group('data: kemasan, waste, ambang', () {
    test('rincian HPP: bahan + waste + kemasan; status dari bahan', () {
      final kopi = Ingredient(id: 'b1', name: 'Biji Kopi', stock: 5, unit: 'kg', minStock: 1, maxStock: 100, costPerUnit: 100000, satuanResep: 'gram');
      final menu = MenuItem(
        id: 'm1', name: 'Kopi Susu', category: 'Kopi', price: 15000, color: Colors.brown, icon: Ikon.coffee,
        recipe: [RecipeLine(ingredientId: 'b1', qty: 20)],
        biayaKemasanDineIn: 500, biayaKemasanTakeAway: 1000, persenWaste: 5,
      );
      final r = rincianHppMenu(menu, [menu], [kopi]);
      expect(r.bahan, 2000); // 20 gram × Rp100.000/kg
      expect(r.susut, 100); // 5% dari bahan
      expect(r.hppDineIn, 2600);
      expect(r.hppTakeAway, 3100);
      expect(r.hppUtama, 3100); // utama = take-away
      expect(hppMenu(menu, [menu], [kopi]), 3100);
      // Kemasan diisi tapi harga bahan kosong → tetap belum terhitung.
      final kosong = MenuItem(
        id: 'm2', name: 'Teh', category: 'Teh', price: 8000, color: Colors.brown, icon: Ikon.coffee,
        recipe: [RecipeLine(ingredientId: 'b2', qty: 1)],
        biayaKemasanTakeAway: 1000,
      );
      final gula = Ingredient(id: 'b2', name: 'Gula', stock: 1, unit: 'kg', minStock: 0, maxStock: 10, costPerUnit: 0);
      final hasil = hitungMarginMenu(menus: [kosong], ingredients: [gula]);
      expect(hasil.single.status, StatusMargin.hargaBahanKosong);
      // JSON pulang-pergi.
      final pulang = MenuItem.fromJson(menu.toJson());
      expect(pulang.biayaKemasanDineIn, 500);
      expect(pulang.biayaKemasanTakeAway, 1000);
      expect(pulang.persenWaste, 5);
    });

    test('ambang bawaan baru 50/65/65 + migrasi data lama', () {
      expect(AppSettings().batasMarginTipis, 50);
      expect(AppSettings().batasMarginCukup, 65);
      expect(AppSettings().targetMargin, 65);
      final lama = AppSettings.fromJson({'batasMarginTipis': 15, 'batasMarginCukup': 30, 'targetMargin': 40});
      expect(lama.batasMarginTipis, 50);
      expect(lama.batasMarginCukup, 65);
      expect(lama.targetMargin, 65);
      expect(lama.versiAmbangMargin, 1);
      // Nilai ubahan pemilik tidak disentuh.
      final ubahan = AppSettings.fromJson({'batasMarginTipis': 20, 'batasMarginCukup': 45, 'targetMargin': 50});
      expect(ubahan.batasMarginTipis, 20);
      expect(ubahan.batasMarginCukup, 45);
      expect(ubahan.targetMargin, 50);
      // Sesudah bermigrasi, pulang-pergi stabil.
      final pulang = AppSettings.fromJson(lama.toJson());
      expect(pulang.batasMarginTipis, 50);
    });
  });

  Ingredient kopiGram() => Ingredient(id: 'b1', name: 'Biji Kopi Blend', stock: 5, unit: 'kg', minStock: 1, maxStock: 100, costPerUnit: 135000, satuanResep: 'gram');
  MenuItem menuKopi() => MenuItem(
        id: 'm1', name: 'Kopi Uji', category: 'Kopi', price: 15000, color: Colors.brown, icon: Ikon.coffee,
        recipe: [RecipeLine(ingredientId: 'b1', qty: 15)],
      );

  Widget bungkus(Widget anak) => MaterialApp(theme: buildTheme(), home: Scaffold(body: anak));

  HppMarginScreen layar({
    List<MenuItem>? menus,
    List<Ingredient>? ingredients,
    List<TxRecord>? transactions,
    void Function(MenuItem, int)? onHarga,
    void Function(MenuItem, int, int, double)? onBiaya,
    void Function(MenuItem, int)? onOjol,
  }) =>
      HppMarginScreen(
        menus: menus ?? [menuKopi()],
        ingredients: ingredients ?? [kopiGram()],
        transactions: transactions ?? const [],
        branchId: 'c1',
        batasTipis: 50,
        batasCukup: 65,
        targetMargin: 40,
        onSimpanPengaturan: (_, __, ___) {},
        onUbahHarga: onHarga ?? (_, __) {},
        onAturResep: (_) {},
        onSimpanBiaya: onBiaya,
        onUbahHargaOjol: onOjol,
      );

  Future<void> bukaRincian(WidgetTester tester, String nama) async {
    await tester.tap(find.text('Per Menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(nama));
    await tester.pumpAndSettle();
  }

  Finder kolomHarga() => find.byWidgetPredicate((w) => w is TextField && w.decoration?.prefixText == 'Rp ');

  group('lembar rincian', () {
    testWidgets('rincian satuan resep, format ribuan awal, Reset', (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(bungkus(layar()));
      await tester.pumpAndSettle();
      await bukaRincian(tester, 'Kopi Uji');
      // Rincian bahan dalam satuan resep, bukan desimal kg.
      expect(find.textContaining('15 gram × Rp135.000/kg'), findsOneWidget);
      // Kolom Coba harga dibuka sudah berformat ribuan.
      expect(tester.widget<TextField>(kolomHarga()).controller?.text, '15.000');
      await tester.enterText(kolomHarga(), '20000');
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(kolomHarga()).controller?.text, '20.000');
      await tester.tap(find.text('Reset'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(kolomHarga()).controller?.text, '15.000');
      await tester.pump(const Duration(milliseconds: 700));
    });

    testWidgets('Simpan Harga meminta konfirmasi; Batal membatalkan', (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      int? tersimpan;
      await tester.pumpWidget(bungkus(layar(onHarga: (_, h) => tersimpan = h)));
      await tester.pumpAndSettle();
      await bukaRincian(tester, 'Kopi Uji');
      await tester.enterText(kolomHarga(), '12000');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Simpan Harga'));
      await tester.pumpAndSettle();
      expect(find.text('Simpan Harga Baru?'), findsOneWidget);
      expect(find.textContaining('dari Rp15.000 menjadi Rp12.000'), findsOneWidget);
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(tersimpan, isNull);
      expect(find.text('Rincian bahan'), findsOneWidget); // lembar masih terbuka
      await tester.tap(find.text('Simpan Harga'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ubah Harga'));
      await tester.pumpAndSettle();
      expect(tersimpan, 12000);
      expect(find.text('Rincian bahan'), findsNothing);
      await tester.pump(const Duration(milliseconds: 700));
    });

    testWidgets('kemasan & waste tersimpan dan HPP menghitung ulang', (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final menu = menuKopi();
      await tester.pumpWidget(bungkus(layar(
        menus: [menu],
        onBiaya: (m, di, ta, w) {
          m.biayaKemasanDineIn = di;
          m.biayaKemasanTakeAway = ta;
          m.persenWaste = w;
        },
      )));
      await tester.pumpAndSettle();
      await bukaRincian(tester, 'Kopi Uji');
      expect(find.text('Kemasan & penyusutan per porsi'), findsOneWidget);
      final kolom = find.byType(TextField);
      await tester.enterText(kolom.at(0), '500');
      await tester.enterText(kolom.at(1), '1000');
      await tester.enterText(kolom.at(2), '5');
      await tester.tap(find.text('Simpan Kemasan'));
      await tester.pumpAndSettle();
      expect(menu.biayaKemasanTakeAway, 1000);
      expect(menu.persenWaste, 5);
      // HPP baru: bahan 2.025 + waste 101 + take-away 1.000.
      expect(find.text('Subtotal bahan'), findsOneWidget);
      expect(find.text('Rp3.126'), findsWidgets);
      await tester.pump(const Duration(milliseconds: 700));
    });

    testWidgets('simulasi ojol: diterima bersih, margin, harga saran', (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      int? ojolTersimpan;
      await tester.pumpWidget(bungkus(layar(onOjol: (_, h) => ojolTersimpan = h)));
      await tester.pumpAndSettle();
      await bukaRincian(tester, 'Kopi Uji');
      await tester.ensureVisible(find.text('Simulasi Harga Ojol'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      // Harga coba 15.000, komisi 20% + 1.000 → diterima 11.000.
      expect(find.text('Rp11.000'), findsOneWidget);
      expect(find.text('59,8%'), findsOneWidget);
      // Saran margin 40%: (2.025 + 1.000) / 0,4 → dibulatkan ke 8.000.
      expect(find.textContaining('Rp8.000'), findsWidgets);
      await tester.tap(find.text('Pakai Harga Ojol'));
      await tester.pumpAndSettle();
      expect(ojolTersimpan, 8000);
      await tester.pump(const Duration(milliseconds: 700));
    });
  });

  group('daftar & ringkasan', () {
    testWidgets('chip Belum Ada Resep menyaring daftar', (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final tanpa = MenuItem(id: 'm2', name: 'Teh Uji', category: 'Teh', price: 8000, color: Colors.green, icon: Ikon.coffee);
      await tester.pumpWidget(bungkus(layar(menus: [menuKopi(), tanpa])));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Per Menu'));
      await tester.pumpAndSettle();
      expect(find.text('Belum Ada Resep (1)'), findsOneWidget);
      await tester.tap(find.text('Belum Ada Resep (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Teh Uji'), findsOneWidget);
      expect(find.text('Kopi Uji'), findsNothing);
      await tester.tap(find.text('Belum Ada Resep (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Kopi Uji'), findsOneWidget);
    });

    testWidgets('matriks menu engineering mengelompokkan menu', (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final bubuk = Ingredient(id: 'b1', name: 'Bubuk', stock: 50, unit: 'pcs', minStock: 1, maxStock: 100, costPerUnit: 2000);
      final a = MenuItem(id: 'm1', name: 'Menu A', category: 'Kopi', price: 10000, color: Colors.brown, icon: Ikon.coffee, recipe: [RecipeLine(ingredientId: 'b1', qty: 1)]);
      final b = MenuItem(id: 'm2', name: 'Menu B', category: 'Kopi', price: 10000, color: Colors.brown, icon: Ikon.coffee, recipe: [RecipeLine(ingredientId: 'b1', qty: 4)]);
      final kini = DateTime.now();
      final txs = [
        TxRecord(id: 't1', total: 100000, method: 'Tunai', at: kini, items: 10, branchId: 'c1', status: 'Lunas', lines: [TxLine(nama: 'Menu A', qty: 10, total: 100000)]),
        TxRecord(id: 't2', total: 10000, method: 'Tunai', at: kini, items: 1, branchId: 'c1', status: 'Lunas', lines: [TxLine(nama: 'Menu B', qty: 1, total: 10000)]),
      ];
      await tester.pumpWidget(bungkus(layar(menus: [a, b], ingredients: [bubuk], transactions: txs)));
      await tester.pumpAndSettle();
      expect(find.text('Matriks Menu Engineering'), findsOneWidget);
      expect(find.text('Andalan'), findsOneWidget);
      expect(find.text('Laris Manis'), findsOneWidget);
      expect(find.text('Potensial'), findsOneWidget);
      expect(find.text('Evaluasi'), findsOneWidget);
      expect(find.textContaining('Menu A — margin 80% · terjual 10'), findsOneWidget);
      expect(find.textContaining('Menu B — margin 20% · terjual 1'), findsOneWidget);
    });
  });
}
