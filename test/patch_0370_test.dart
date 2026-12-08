// Patch v0.37.0 — laporan klien 2026-12-08 (grup CUST APK
// KASIR):
// - Jenis pesanan (Dine-in/Bungkus) kini TERSIMPAN di
//   transaksi, tercetak di struk, tampil di Detail
//   Transaksi — supaya gampang dicek saat pesanan selesai.
// - Bug "pilih Bungkus tetap jadi Dine-in": akar paling
//   mungkin = meja terpilih mengunci jenis ke Dine-in tanpa
//   kasir sadar. Kini tombol jenis di Kasir mati + tampil
//   Dine-in selama meja terpilih. (Di v0.38.0 fitur Meja
//   dihapus total — tesnya diganti: tombol jenis selalu
//   aktif & bisa diganti.)
// - Ada Hapus Semua Menu di Pengaturan (menu saja;
//   transaksi/bahan/laporan utuh) buat klien yang mau
//   mengisi ulang menu lengkap dengan resep.

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:avoera_pos/data.dart';
import 'package:avoera_pos/ikon.dart';
import 'package:avoera_pos/main.dart';
import 'package:avoera_pos/screens/kasir_screen.dart';
import 'package:avoera_pos/screens/pengaturan_screen.dart';
import 'package:avoera_pos/store.dart';
import 'package:avoera_pos/struk.dart';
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

  test('jenis bolak-balik JSON & tercetak di struk', () {
    final tx = TxRecord(id: 'A-1', at: DateTime(2026, 12, 8, 10, 0), method: 'Tunai', items: 1, total: 10000, jenis: 'Bungkus');
    expect(TxRecord.fromJson(tx.toJson()).jenis, 'Bungkus');
    final teks = strukKeTeks(
      susunStruk(tx: tx, desain: DesainStruk(), namaUsaha: 'Avorea', alamat: '', telepon: '', branchName: ''),
      32,
    );
    expect(teks, contains('Jenis'));
    expect(teks, contains('Bungkus'));
    // Transaksi lama tanpa kolom → jenis kosong, tanpa baris.
    final lama = TxRecord.fromJson({'id': 'A-0', 'total': 5000, 'at': '2026-01-01T00:00:00.000', 'items': 1});
    expect(lama.jenis, '');
    final teksLama = strukKeTeks(
      susunStruk(tx: lama, desain: DesainStruk(), namaUsaha: 'Avorea', alamat: '', telepon: '', branchName: ''),
      32,
    );
    expect(teksLama, isNot(contains('Jenis')));
  });

  testWidgets('kasir: tombol jenis selalu aktif & bisa diganti', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: Scaffold(
        body: KasirScreen(
          cart: const [],
          menus: const [],
          servicePercent: 0,
          taxPercent: 0,
          kitchenEnabled: false,
          onAdd: (_, _, _, _) {},
          onInc: (_) {},
          onDec: (_) {},
          onRemove: (_) {},
          onCheckout: (m, o, p, {int? tamu, String? namaPelanggan, List<BagianBayar>? bagian}) {},
          promos: const [],
        ),
      ),
    ));
    await tester.pump();
    final seg = tester.widget<SegmentedButton<String>>(find.byType(SegmentedButton<String>));
    expect(seg.onSelectionChanged, isNotNull, reason: 'fitur Meja dihapus (v0.38.0) → tombol jenis tidak pernah terkunci');
    expect(seg.selected, {'Dine-in'});
    await tester.tap(find.text('Bungkus'));
    await tester.pump();
    expect(tester.widget<SegmentedButton<String>>(find.byType(SegmentedButton<String>)).selected, {'Bungkus'});
  });

  testWidgets('dialog Hapus Semua Menu: konfirmasi memanggil callback', (tester) async {
    var terpanggil = false;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: ElevatedButton(
            onPressed: () => showHapusSemuaMenuDialog(context, onKonfirmasi: () => terpanggil = true),
            child: const Text('Buka Dialog'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('Buka Dialog'));
    await tester.pumpAndSettle();
    expect(find.text('Hapus Semua Menu?'), findsOneWidget);
    await tester.tap(find.text('Hapus Menu'));
    await tester.pumpAndSettle();
    expect(terpanggil, isTrue);
  });

  testWidgets('ujung ke ujung: pilih Bungkus → transaksi tersimpan Bungkus', (tester) async {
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
    // Pilih Bungkus di tombol jenis Kasir.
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
    await tester.scrollUntilVisible(find.text('Uang pas'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Uang pas'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Proses Bayar'));
    await tester.pumpAndSettle();
    expect(find.text('Pembayaran Berhasil'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('avoera.tx.v1'), contains('"jenis":"Bungkus"'));
    await tester.tap(find.text('Selesai'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 600));
  });
}
