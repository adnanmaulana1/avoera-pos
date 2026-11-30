// Tes v0.26.0 (diminta Adnan 2026-11-29: menu khusus
// HPP & Margin lengkap dengan grafik, simulasi, dan
// pengaturannya, masuk sidebar): fungsi murni ambang,
// saran harga & simulasi; ambang tersimpan; layar
// menampilkan angka contoh yang dihitung tangan; simulasi
// menggeser hasil; lembar rincian menyimpan harga baru;
// menu tampil di sidebar aplikasi penuh.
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

  final bahan = Ingredient(id: 'b1', name: 'Bubuk Kopi', stock: 100, unit: 'gram', minStock: 1, maxStock: 1000, costPerUnit: 100);
  MenuItem menuKopi() => MenuItem(id: 'm1', name: 'Kopi Uji', category: 'Kopi', price: 10000, color: Colors.brown, icon: Ikon.coffee, recipe: [RecipeLine(ingredientId: 'b1', qty: 20)]);
  MenuItem menuTeh() => MenuItem(id: 'm2', name: 'Teh Uji', category: 'Non-Kopi', price: 8000, color: Colors.green, icon: Ikon.coffee);
  // Kopi Uji: HPP = 20 × Rp100 = Rp2.000; margin = 80%.

  Widget bungkusHalaman(Widget anak) => MaterialApp(theme: buildTheme(), home: Scaffold(body: anak));

  HppMarginScreen layar({void Function(MenuItem, int)? onHarga}) => HppMarginScreen(
        menus: [menuKopi(), menuTeh()],
        ingredients: [bahan],
        transactions: const [],
        branchId: 'c1',
        batasTipis: 15,
        batasCukup: 30,
        targetMargin: 40,
        onSimpanPengaturan: (_, __, ___) {},
        onUbahHarga: onHarga ?? (_, __) {},
      );

  test('murni: kelas margin menurut ambang + harga saran dibulatkan ke atas', () {
    expect(kelasMargin(10), KelasMargin.tipis);
    expect(kelasMargin(15), KelasMargin.cukup);
    expect(kelasMargin(29.9), KelasMargin.cukup);
    expect(kelasMargin(30), KelasMargin.tebal);
    expect(kelasMargin(10, batasTipis: 5, batasCukup: 20), KelasMargin.cukup);
    expect(hargaUntukMargin(6000, 40), 10000); // 6000 / 0,6 pas
    expect(hargaUntukMargin(7000, 40), 12000); // 11.666 → naik ke kelipatan 500
    expect(hargaUntukMargin(2000, 40), 3500); // 3.333 → 3.500
    expect(hargaUntukMargin(0, 40), 0);
  });

  test('murni: simulasi margin global menggeser harga & bahan tanpa mengubah data', () {
    final menus = [menuKopi(), menuTeh()];
    final hasil = simulasiMargin(menus: menus, ingredients: [bahan], persenHarga: 10, persenBahan: 50);
    final kopi = hasil.perMenu.firstWhere((s) => s.menu.id == 'm1');
    expect(kopi.hargaBaru, 11000);
    expect(kopi.hppBaru, 3000);
    expect(kopi.persenBaru!, closeTo(72.7, 0.1));
    expect(hasil.perMenu.firstWhere((s) => s.menu.id == 'm2').persenBaru, isNull);
    expect(hasil.rataRataPersen, closeTo(72.7, 0.1));
    expect(hasil.jumlahTipis, 0);
    expect(menus.first.price, 10000); // data asli tidak berubah
  });

  test('AppSettings: ambang margin pulang-pergi JSON; data lama dapat bawaan', () {
    final s = AppSettings(batasMarginTipis: 10, batasMarginCukup: 25, targetMargin: 50);
    final balik = AppSettings.fromJson(s.toJson());
    expect(balik.batasMarginTipis, 10);
    expect(balik.batasMarginCukup, 25);
    expect(balik.targetMargin, 50);
    final lama = AppSettings.fromJson({'businessName': 'X'});
    // Sejak v0.30.0 bawaan ambang = standar F&B 50/65/65.
    expect(lama.batasMarginTipis, 50);
    expect(lama.batasMarginCukup, 65);
    expect(lama.targetMargin, 65);
  });

  testWidgets('layar ringkasan: angka contoh, grafik, dan menu belum terhitung tampil', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(bungkusHalaman(layar()));
    await tester.pumpAndSettle();
    expect(find.text('HPP & Margin'), findsOneWidget);
    expect(find.text('Rata-rata margin'), findsOneWidget);
    expect(find.text('80%'), findsWidgets); // rata-rata + bar grafik
    expect(find.text('Grafik margin per menu'), findsOneWidget);
    expect(find.text('Kopi Uji'), findsWidgets);
    expect(find.text('Belum ada resep'), findsOneWidget);
  });

  testWidgets('simulasi menggeser hasil; lembar rincian menyimpan harga saran', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    int? hargaTersimpan;
    await tester.pumpWidget(bungkusHalaman(layar(onHarga: (m, h) => hargaTersimpan = h)));
    await tester.pumpAndSettle();
    // --- Simulasi: geser slider harga jual mentok ke kanan (+100%).
    await tester.tap(find.text('Simulasi'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Slider).first, const Offset(500, 0));
    await tester.pumpAndSettle();
    // Harga 10.000 → 20.000, HPP tetap 2.000 → margin 90%.
    expect(find.text('80% → 90%'), findsOneWidget);
    // --- Per Menu: buka rincian Kopi Uji.
    await tester.tap(find.text('Per Menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kopi Uji'));
    await tester.pumpAndSettle();
    expect(find.text('Rincian bahan'), findsOneWidget);
    expect(find.text('Bubuk Kopi'), findsOneWidget);
    expect(find.text('Harga saran untuk margin 40%: Rp3.500'), findsOneWidget);
    await tester.tap(find.text('Pakai'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Margin pada harga ini: 42,9%'), findsOneWidget);
    await tester.tap(find.text('Simpan Harga'));
    await tester.pumpAndSettle();
    // Sejak v0.30.0 ada dialog konfirmasi sebelum harga disimpan.
    expect(find.text('Simpan Harga Baru?'), findsOneWidget);
    await tester.tap(find.text('Ubah Harga'));
    await tester.pumpAndSettle();
    expect(hargaTersimpan, 3500);
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('aplikasi penuh: HPP & Margin ada di sidebar dan terbuka', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final s = AppSettings();
    s.onboarded = true;
    await LocalStore.saveSettings(s);
    await tester.pumpWidget(const KasirFnbApp());
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    await tester.tap(find.text('HPP & Margin').last);
    await tester.pumpAndSettle();
    expect(find.byType(HppMarginScreen), findsOneWidget);
    await tester.pump(const Duration(seconds: 30));
  });
}
