// Patch v0.35.0 — Multi jadi bayar campuran beneran (pilihan
// Adnan 2026-12-06) + Hutang dihapus:
// - TxRecord.bagianBayar bolak-balik JSON.
// - totalPerMetode memecah Multi ke metode asalnya.
// - ringkasSesi: bagian Tunai masuk tunai, bagian QRIS masuk
//   qris, Transfer Bank TIDAK kehitung tunai (perbaikan rumus
//   lama yang menganggap semua non-QRIS = tunai).
// - Halaman Pembayaran: rincian campuran wajib pas total.
// - Struk mencetak rincian bagian di bawah Metode.

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:avoera_pos/data.dart';
import 'package:avoera_pos/screens/pembayaran_screen.dart';
import 'package:avoera_pos/struk.dart';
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

  TxRecord tx(String id, String method, int total, {List<BagianBayar> bagian = const []}) => TxRecord(
        id: id,
        total: total,
        method: method,
        at: DateTime(2026, 12, 6, 10, 0),
        items: 1,
        branchId: 'c1',
        bagianBayar: bagian,
      );

  test('bagianBayar bolak-balik JSON', () {
    final t = tx('A-1', 'Multi', 23000, bagian: const [BagianBayar(metode: 'Tunai', jumlah: 10000), BagianBayar(metode: 'QRIS', jumlah: 13000)]);
    final lagi = TxRecord.fromJson(t.toJson());
    expect(lagi.bagianBayar.length, 2);
    expect(lagi.bagianBayar.first.metode, 'Tunai');
    expect(lagi.bagianBayar.first.jumlah, 10000);
    // Transaksi lama tanpa kolom → kosong.
    final lama = TxRecord.fromJson({'id': 'A-0', 'total': 5000, 'at': '2026-01-01T00:00:00.000', 'items': 1});
    expect(lama.bagianBayar, isEmpty);
  });

  test('totalPerMetode memecah Multi & metode lain utuh', () {
    final pm = totalPerMetode([
      tx('A-1', 'Multi', 23000, bagian: const [BagianBayar(metode: 'Tunai', jumlah: 10000), BagianBayar(metode: 'QRIS', jumlah: 13000)]),
      tx('A-2', 'Transfer Bank', 50000),
      tx('A-3', 'Tunai', 7000),
    ]);
    expect(pm['Tunai'], 17000);
    expect(pm['QRIS'], 13000);
    expect(pm['Transfer Bank'], 50000);
  });

  test('ringkasSesi: campuran terpecah; transfer bukan tunai', () {
    final sesi = SesiKasir(id: 's1', branchId: 'c1', dibukaPada: DateTime(2026, 12, 6, 8, 0), modalAwal: 200000);
    final r = ringkasSesi(
      sesi: sesi,
      transactions: [
        tx('A-1', 'Multi', 23000, bagian: const [BagianBayar(metode: 'Tunai', jumlah: 10000), BagianBayar(metode: 'QRIS', jumlah: 13000)]),
        tx('A-2', 'Transfer Bank', 50000),
      ],
      expenses: const [],
    );
    expect(r.totalPenjualan, 73000);
    expect(r.totalTunai, 10000);
    expect(r.totalQris, 13000);
  });

  test('struk: rincian campuran tercetak di bawah Metode', () {
    final t = tx('A-9', 'Multi', 23000, bagian: const [BagianBayar(metode: 'Tunai', jumlah: 10000), BagianBayar(metode: 'QRIS', jumlah: 13000)]);
    final teks = strukKeTeks(
      susunStruk(tx: t, desain: DesainStruk(), namaUsaha: 'Avorea', alamat: '', telepon: '', branchName: ''),
      32,
    );
    expect(teks, contains('Multi'));
    expect(teks, contains('Tunai'));
    expect(teks, contains('Rp10.000'));
    expect(teks, contains('Rp13.000'));
  });

  testWidgets('pembayaran Multi: wajib pas, hasil bagian tercatat', (tester) async {
    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    HasilBayar? hasil;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () async {
                hasil = await Navigator.of(context).push<HasilBayar>(
                  MaterialPageRoute(
                    builder: (_) => const PembayaranScreen(
                      subtotal: 20000,
                      service: 1000,
                      tax: 2000,
                      grandTotal: 23000,
                      servicePercent: 5,
                      taxPercent: 10,
                    ),
                  ),
                );
              },
              child: const Text('Buka Bayar'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('Buka Bayar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Multi'));
    await tester.pumpAndSettle();
    expect(find.text('Rincian campuran'), findsOneWidget);
    final proses = find.widgetWithText(PrimaryButton, 'Proses Bayar');
    // Belum diisi → terkunci.
    expect(tester.widget<PrimaryButton>(proses).onPressed, isNull);
    await tester.enterText(find.byKey(const ValueKey('bagian-Tunai')), '10000');
    await tester.pumpAndSettle();
    // Baru 10.000 dari 23.000 → masih terkunci + catatan kurang.
    expect(tester.widget<PrimaryButton>(proses).onPressed, isNull);
    expect(find.textContaining('Masih kurang'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('bagian-QRIS')), '13000');
    await tester.pumpAndSettle();
    expect(find.textContaining('Pas. Sudah bisa diproses.'), findsOneWidget);
    expect(tester.widget<PrimaryButton>(proses).onPressed, isNotNull);
    await tester.tap(find.text('Proses Bayar'));
    await tester.pumpAndSettle();
    expect(hasil, isNotNull);
    expect(hasil!.metode, 'Multi');
    expect(hasil!.bagian.length, 2);
    expect(hasil!.bagian.fold<int>(0, (a, b) => a + b.jumlah), 23000);
  });
}
