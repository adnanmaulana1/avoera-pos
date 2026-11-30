// Tes v0.27.1 (dari tangkapan layar Adnan: rincian menu
// yang SUDAH punya resep tidak punya jalan mengubah
// resepnya dari HPP & Margin): tombol Ubah Resep tampil
// di lembar rincian menu terhitung, menutup lembar &
// memanggil callback; di aplikasi penuh editor menu
// beneran terbuka dari tombol itu.
import 'dart:io';

import 'package:avoera_pos/data.dart';
import 'package:avoera_pos/ikon.dart';
import 'package:avoera_pos/main.dart';
import 'package:avoera_pos/screens/hpp_margin_screen.dart';
import 'package:avoera_pos/store.dart';
import 'package:avoera_pos/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  Ingredient bahan() => Ingredient(id: 'b1', name: 'Biji Kopi Blend', stock: 5, unit: 'kg', minStock: 1, maxStock: 100, costPerUnit: 135000);
  MenuItem menuLatte() => MenuItem(
        id: 'm1',
        name: 'Latte Uji',
        category: 'Kopi',
        price: 15000,
        color: Colors.brown,
        icon: Ikon.coffee,
        recipe: [RecipeLine(ingredientId: 'b1', qty: 0.09)],
      );

  Widget bungkus(Widget anak) => MaterialApp(theme: buildTheme(), home: Scaffold(body: anak));

  HppMarginScreen layar({void Function(MenuItem)? onResep}) => HppMarginScreen(
        menus: [menuLatte()],
        ingredients: [bahan()],
        transactions: const [],
        branchId: 'c1',
        batasTipis: 15,
        batasCukup: 30,
        targetMargin: 40,
        onSimpanPengaturan: (_, __, ___) {},
        onUbahHarga: (_, __) {},
        onAturResep: onResep,
      );

  testWidgets('rincian menu ber-resep: tombol Ubah Resep menutup lembar & memanggil callback', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    MenuItem? dipanggil;
    await tester.pumpWidget(bungkus(layar(onResep: (m) => dipanggil = m)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Per Menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Latte Uji'));
    await tester.pumpAndSettle();
    expect(find.text('Rincian bahan'), findsOneWidget);
    expect(find.text('Ubah Resep'), findsOneWidget);
    await tester.tap(find.text('Ubah Resep'));
    await tester.pumpAndSettle();
    expect(dipanggil?.id, 'm1');
    expect(find.text('Rincian bahan'), findsNothing);
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('aplikasi penuh: Ubah Resep membuka editor menu', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final s = AppSettings();
    s.onboarded = true;
    await LocalStore.saveSettings(s);
    await LocalStore.saveIngredients([bahan()]);
    await LocalStore.saveMenus([menuLatte()]);
    await tester.pumpWidget(const KasirFnbApp());
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    await tester.tap(find.text('HPP & Margin').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Per Menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Latte Uji'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ubah Resep'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('Simpan Perubahan'), findsOneWidget);
    await tester.pump(const Duration(seconds: 30));
  });
}
