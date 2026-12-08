// Patch v0.38.0 — fitur Meja DIHAPUS TOTAL (perintah Adnan
// 2026-12-08: "hapus penuh fitur meja, hapus total tanpa
// tersisa dan relasinya tapi jangan sampai mengganggu yang
// lain"):
// - KitchenOrder.tableLabel berganti nama jadi `label`:
//   toJson menulis 'label'; data lama berkunci 'tableLabel'
//   tetap terbaca.
// - Tombol jenis Dine-in/Bungkus di Kasir selalu aktif
//   (tidak ada lagi kunci dari meja terpilih).
// - Ujung ke ujung tanpa meja: checkout tersimpan normal,
//   label tiket dapur = nama 'Atas nama', dan tidak ada
//   teks 'Meja' di bar navigasi maupun drawer.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:avoera_pos/data.dart';
import 'package:avoera_pos/ikon.dart';
import 'package:avoera_pos/main.dart';
import 'package:avoera_pos/screens/kasir_screen.dart';
import 'package:avoera_pos/screens/pembayaran_screen.dart';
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await _muatFont();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('KitchenOrder: toJson menulis label; data lama tableLabel tetap terbaca', () {
    final order = KitchenOrder(
      id: 'A-3001',
      label: 'Sinta',
      lines: const [KitchenOrderLine('Caffe Latte', 1)],
      status: KitchenStatus.baru,
      time: '10:00',
      orderType: 'Takeaway',
    );
    final j = order.toJson();
    expect(j['label'], 'Sinta');
    expect(j.containsKey('tableLabel'), isFalse, reason: 'Kunci lama tidak boleh ditulis lagi');
    expect(KitchenOrder.fromJson(j).label, 'Sinta');
    // Data lama (tersimpan sebelum v0.38.0) berkunci tableLabel.
    final lama = KitchenOrder.fromJson({
      'id': 'A-2000',
      'tableLabel': 'Meja 3',
      'lines': <dynamic>[],
      'status': 'baru',
      'time': '09:00',
      'orderType': 'Dine-in',
    });
    expect(lama.label, 'Meja 3', reason: 'Tiket lama tidak boleh kehilangan labelnya');
    // Kunci baru menang bila keduanya ada.
    final campuran = KitchenOrder.fromJson({'id': 'A-2001', 'label': 'Baru', 'tableLabel': 'Lama', 'lines': <dynamic>[], 'status': 'baru', 'time': '09:30'});
    expect(campuran.label, 'Baru');
  });

  testWidgets('kasir: tombol Dine-in/Bungkus aktif, bisa diganti, checkout membawa jenisnya', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    String? metodeCheckout;
    String? jenisCheckout;
    final menu = MenuItem(id: 'm-uji', name: 'Kopi Uji', category: 'Kopi', price: 10000, color: Colors.brown, icon: Ikon.coffee);
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: Scaffold(
        body: KasirScreen(
          cart: [CartItem(menu: menu, variant: 'Reguler', qty: 1, unitPrice: 10000)],
          menus: [menu],
          servicePercent: 0,
          taxPercent: 0,
          kitchenEnabled: false,
          onAdd: (_, _, _, _) {},
          onInc: (_) {},
          onDec: (_) {},
          onRemove: (_) {},
          onCheckout: (m, o, p, {int? tamu, String? namaPelanggan, List<BagianBayar>? bagian}) {
            metodeCheckout = m;
            jenisCheckout = o;
          },
          promos: const [],
        ),
      ),
    ));
    await tester.pump();
    final seg = tester.widget<SegmentedButton<String>>(find.byType(SegmentedButton<String>));
    expect(seg.onSelectionChanged, isNotNull, reason: 'Tidak ada lagi kunci jenis dari meja');
    expect(seg.selected, {'Dine-in'});
    await tester.tap(find.text('Bungkus'));
    await tester.pump();
    expect(tester.widget<SegmentedButton<String>>(find.byType(SegmentedButton<String>)).selected, {'Bungkus'});
    // Bayar lewat panel keranjang (layout lebar).
    await tester.tap(find.text('Bayar Sekarang'));
    await tester.pumpAndSettle();
    final gulirBayar = find.descendant(of: find.byType(PembayaranScreen), matching: find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(find.text('Uang pas'), 150, scrollable: gulirBayar);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Uang pas'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Proses Bayar'), 150, scrollable: gulirBayar);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Proses Bayar'));
    await tester.pumpAndSettle();
    expect(metodeCheckout, 'Tunai');
    expect(jenisCheckout, 'Takeaway', reason: 'Bungkus diteruskan ke checkout sebagai Takeaway');
    expect(find.text('Pembayaran Berhasil'), findsOneWidget);
    await tester.tap(find.text('Selesai'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('ujung ke ujung: checkout tanpa meja tersimpan + tidak ada teks Meja di navigasi', (tester) async {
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
    // Bar bawah: Beranda, Kasir, Produk, Dapur, Lainnya — tanpa Meja.
    expect(find.descendant(of: find.byType(BarNavigasiBawah), matching: find.text('Meja')), findsNothing);
    expect(find.descendant(of: find.byType(BarNavigasiBawah), matching: find.text('Dapur')), findsOneWidget);
    await tester.tap(find.descendant(of: find.byType(BarNavigasiBawah), matching: find.text('Kasir')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bungkus').first);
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
    await tester.enterText(find.byType(TextField).first, 'Sinta');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Uang pas'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Uang pas'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Proses Bayar'));
    await tester.pumpAndSettle();
    expect(find.text('Pembayaran Berhasil'), findsOneWidget);
    await tester.tap(find.text('Selesai'));
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('avoera.tx.v1'), contains('"jenis":"Bungkus"'));
    expect(prefs.getString('avoera.tx.v1'), contains('"namaPelanggan":"Sinta"'));
    // Tiket dapur: label = nama pelanggan, jenis tampil 'Bungkus'.
    await tester.tap(find.descendant(of: find.byType(BarNavigasiBawah), matching: find.text('Dapur')));
    await tester.pumpAndSettle();
    expect(find.text('Sinta'), findsOneWidget, reason: 'Label tiket dapur harus nama Atas nama');
    expect(find.text('Bungkus'), findsWidgets);
    // Drawer 'Lainnya' juga tanpa Meja.
    await tester.tap(find.descendant(of: find.byType(BarNavigasiBawah), matching: find.text('Beranda')));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(BarNavigasiBawah), matching: find.text('Lainnya')));
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byType(Drawer), matching: find.text('Meja')), findsNothing);
    expect(find.descendant(of: find.byType(Drawer), matching: find.text('Laporan')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 600));
  });
}
