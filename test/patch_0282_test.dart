// Tes v0.28.2 (dari tangkapan layar Adnan: rincian menu
// yang resepnya ada tapi harga bahannya kosong adalah
// jalan buntu — tidak menyebut bahan yang mana dan tidak
// bisa mengedit apa pun): daftar bahan kosong + tombol
// Isi Harga di lembar yang sama, HPP terhitung ulang
// seketika sesudah harga diisi, dan tombol Ubah Resep
// ikut tampil untuk status ini.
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

  Ingredient bahan() => Ingredient(id: 'b1', name: 'Biji Kopi Blend', stock: 5, unit: 'kg', minStock: 1, maxStock: 100, costPerUnit: 0);
  MenuItem menuAmericano() => MenuItem(
        id: 'm1',
        name: 'Americano Uji',
        category: 'Kopi',
        price: 15000,
        color: Colors.brown,
        icon: Ikon.coffee,
        recipe: [RecipeLine(ingredientId: 'b1', qty: 0.1)],
      );

  Widget bungkus(Widget anak) => MaterialApp(theme: buildTheme(), home: Scaffold(body: anak));

  HppMarginScreen layar({void Function(MenuItem)? onResep, void Function(Ingredient, int)? onIsi, required Ingredient b}) => HppMarginScreen(
        menus: [menuAmericano()],
        ingredients: [b],
        transactions: const [],
        branchId: 'c1',
        batasTipis: 15,
        batasCukup: 30,
        targetMargin: 40,
        onSimpanPengaturan: (_, __, ___) {},
        onUbahHarga: (_, __) {},
        onAturResep: onResep,
        onIsiHargaBahan: onIsi,
      );

  Future<void> bukaRincian(WidgetTester tester) async {
    await tester.tap(find.text('Per Menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Americano Uji'));
    await tester.pumpAndSettle();
  }

  testWidgets('isi harga dari lembar: HPP langsung terhitung ulang', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final b = bahan();
    await tester.pumpWidget(bungkus(layar(
      b: b,
      onIsi: (bahan, harga) => bahan.costPerUnit = harga,
    )));
    await tester.pumpAndSettle();
    await bukaRincian(tester);
    expect(find.text('Biji Kopi Blend — harga belum diisi'), findsOneWidget);
    expect(find.text('Isi Harga'), findsOneWidget);
    expect(find.text('Belum bisa dihitung'), findsOneWidget);
    await tester.tap(find.text('Isi Harga'));
    await tester.pumpAndSettle();
    expect(find.text('Harga beli Biji Kopi Blend'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, '135000');
    await tester.tap(find.widgetWithText(FilledButton, 'Simpan'));
    await tester.pumpAndSettle();
    expect(b.costPerUnit, 135000);
    // Lembar menghitung ulang: HPP 0,1 kg × Rp135.000.
    expect(find.text('Rp13.500'), findsWidgets);
    expect(find.text('Isi Harga'), findsNothing);
    expect(find.text('Belum bisa dihitung'), findsNothing);
    await tester.pump(const Duration(milliseconds: 700));
  });

  testWidgets('status harga kosong: tombol Ubah Resep tampil & memanggil callback', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    MenuItem? dipanggil;
    final b = bahan();
    await tester.pumpWidget(bungkus(layar(
      b: b,
      onResep: (m) => dipanggil = m,
      onIsi: (_, __) {},
    )));
    await tester.pumpAndSettle();
    await bukaRincian(tester);
    expect(find.text('Ubah Resep'), findsOneWidget);
    await tester.tap(find.text('Ubah Resep'));
    await tester.pumpAndSettle();
    expect(dipanggil?.id, 'm1');
    await tester.pump(const Duration(milliseconds: 700));
  });
}
