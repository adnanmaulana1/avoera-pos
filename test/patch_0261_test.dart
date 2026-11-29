// Tes v0.26.1 (dari tangkapan layar Adnan: semua menu
// "Belum ada resep" di HPP & Margin tanpa jalan langsung
// mengisinya): tombol Atur Resep tampil di daftar belum
// terhitung & di lembar rincian, dan di aplikasi penuh
// tombol itu membuka editor menu beneran.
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

  MenuItem menuTeh() => MenuItem(id: 'm2', name: 'Teh Uji', category: 'Non-Kopi', price: 8000, color: Colors.green, icon: Ikon.coffee);

  Widget bungkusHalaman(Widget anak) => MaterialApp(theme: buildTheme(), home: Scaffold(body: anak));

  HppMarginScreen layar({void Function(MenuItem)? onResep}) => HppMarginScreen(
        menus: [menuTeh()],
        ingredients: const [],
        transactions: const [],
        branchId: 'c1',
        batasTipis: 15,
        batasCukup: 30,
        targetMargin: 40,
        onSimpanPengaturan: (_, __, ___) {},
        onUbahHarga: (_, __) {},
        onAturResep: onResep,
        onBukaResep: () {},
      );

  testWidgets('ringkasan: tombol Atur Resep tampil & memanggil callback menu yang benar', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    MenuItem? dipanggil;
    await tester.pumpWidget(bungkusHalaman(layar(onResep: (m) => dipanggil = m)));
    await tester.pumpAndSettle();
    expect(find.text('Atur Resep'), findsOneWidget);
    expect(find.text('Halaman Resep'), findsOneWidget);
    await tester.tap(find.text('Atur Resep'));
    await tester.pumpAndSettle();
    expect(dipanggil?.id, 'm2');
  });

  testWidgets('lembar rincian: tombol Atur Resep menutup lembar & memanggil callback', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    MenuItem? dipanggil;
    await tester.pumpWidget(bungkusHalaman(layar(onResep: (m) => dipanggil = m)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Per Menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Teh Uji'));
    await tester.pumpAndSettle();
    expect(find.text('Rincian bahan'), findsOneWidget);
    // Di lembar ada tombol Atur Resep besar (PrimaryButton).
    final tombol = find.widgetWithText(FilledButton, 'Atur Resep');
    expect(tombol, findsOneWidget);
    await tester.tap(tombol);
    await tester.pumpAndSettle();
    expect(dipanggil?.id, 'm2');
    expect(find.text('Rincian bahan'), findsNothing);
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('aplikasi penuh: Atur Resep membuka editor menu', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final s = AppSettings();
    s.onboarded = true;
    await LocalStore.saveSettings(s);
    await LocalStore.saveMenus([menuTeh()]);
    await tester.pumpWidget(const KasirFnbApp());
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    await tester.tap(find.text('HPP & Margin').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Atur Resep').first);
    await tester.pumpAndSettle();
    // Editor menu terbuka sebagai lembar: ada tombol simpan edit.
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('Simpan Perubahan'), findsOneWidget);
    await tester.pump(const Duration(seconds: 30));
  });
}
