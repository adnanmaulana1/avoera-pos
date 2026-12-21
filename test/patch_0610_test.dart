// Tes v0.61.0 (permintaan klien pilot 21 Des 2026 di grup
// CUST APK KASIR): "Bang boleh ada reset penjualan disni?
// Yg bisa dipilih rentan waktunya dri tgl brpa sampai tgl
// brpa.." — Reset Penjualan di Zona Berbahaya Pengaturan
// dengan rentang tanggal, pratinjau per status, ekspor
// dulu, ketik RESET, penanda anti-bangkit antar perangkat,
// dan stok bahan penjualan Lunas dikembalikan.
import 'dart:io';

import 'package:avoera_pos/data.dart';
import 'package:avoera_pos/ikon.dart';
import 'package:avoera_pos/screens/pengaturan_screen.dart';
import 'package:avoera_pos/screens/reset_penjualan_screen.dart';
import 'package:avoera_pos/sync.dart';
import 'package:avoera_pos/theme.dart';
import 'package:avoera_pos/widgets.dart';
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
    final jakarta = FontLoader('Plus Jakarta Sans');
    for (final f in ['PlusJakartaSans-Regular.ttf', 'PlusJakartaSans-Medium.ttf', 'PlusJakartaSans-SemiBold.ttf', 'PlusJakartaSans-Bold.ttf', 'PlusJakartaSans-ExtraBold.ttf']) {
      jakarta.addFont(Future.value(ByteData.view((await File('/home/hatch/workspace/projects/avoera-pos/assets/fonts/$f').readAsBytes()).buffer)));
    }
    await jakarta.load();
    final lucide = FontLoader('Lucide');
    lucide.addFont(Future.value(ByteData.view((await File('/home/hatch/workspace/projects/avoera-pos/assets/fonts/Lucide.ttf').readAsBytes()).buffer)));
    await lucide.load();
  });

  TxRecord tx(String uuid, DateTime at, int total, {String status = 'Lunas', List<TxLine> lines = const []}) => TxRecord(
        id: 'A-$uuid',
        uuid: uuid,
        total: total,
        method: 'Tunai',
        at: at,
        items: 1,
        status: status,
        lines: lines,
      );

  group('Ringkasan + stok Reset Penjualan v0.61.0', () {
    test('Pratinjau rentang: jumlah + total per status, luar rentang utuh', () {
      final daftar = [
        tx('u1', DateTime(2026, 12, 1, 0, 0), 10000),
        tx('u2', DateTime(2026, 12, 10, 23, 59), 20000),
        tx('u3', DateTime(2026, 12, 5, 12, 0), 5000, status: 'Batal'),
        tx('u4', DateTime(2026, 12, 6, 12, 0), 7000, status: 'Refund'),
        tx('u5', DateTime(2026, 12, 7, 12, 0), 3000, status: 'Belum bayar'),
        tx('u6', DateTime(2026, 11, 30, 23, 59), 99000),
        tx('u7', DateTime(2026, 12, 11, 0, 0), 88000),
      ];
      final r = ringkasResetPenjualan(daftar, DateTime(2026, 12, 1), DateTime(2026, 12, 10));
      expect(r.jumlah, 5);
      expect(r.total, 45000);
      expect(r.perStatus['Lunas'], (jumlah: 2, total: 30000));
      expect(r.perStatus['Batal'], (jumlah: 1, total: 5000));
      expect(r.perStatus['Refund'], (jumlah: 1, total: 7000));
      expect(r.perStatus['Belum bayar'], (jumlah: 1, total: 3000));

      final kosong = ringkasResetPenjualan(daftar, DateTime(2026, 1, 1), DateTime(2026, 1, 31));
      expect(kosong.jumlah, 0);
      expect(kosong.total, 0);
    });

    test('Stok kembali hanya Lunas; Batal/Refund tidak dobel', () {
      final bahan = [
        Ingredient(id: 'alpukat', name: 'Alpukat', stock: 100, unit: 'gram', minStock: 0, maxStock: 5000),
        Ingredient(id: 'gula', name: 'Gula', stock: 100, unit: 'gram', minStock: 0, maxStock: 5000),
      ];
      final menu = MenuItem(
        id: 'jus',
        name: 'Jus Alpukat',
        category: 'Minuman',
        price: 15000,
        color: Colors.green,
        icon: Ikon.coffee,
        recipe: [RecipeLine(ingredientId: 'alpukat', qty: 100), RecipeLine(ingredientId: 'gula', qty: 20)],
      );
      final baris = [TxLine(nama: 'Jus Alpukat', keterangan: '', qty: 2, total: 30000)];
      final kembali = kebutuhanKembaliReset(
        [
          tx('u1', DateTime(2026, 12, 5), 30000, lines: baris),
          tx('u2', DateTime(2026, 12, 5), 30000, status: 'Batal', lines: baris),
          tx('u3', DateTime(2026, 12, 5), 30000, status: 'Refund', lines: baris),
          tx('u4', DateTime(2026, 12, 5), 30000, status: 'Belum bayar', lines: baris),
        ],
        [menu],
        bahan,
      );
      expect(kembali['alpukat'], 200);
      expect(kembali['gula'], 40);
    });

    test('Pengaturan lama tanpa txTerhapus terbaca; round-trip menyimpan penanda', () {
      final lama = AppSettings.fromJson({'businessName': 'Avorea'});
      expect(lama.txTerhapus, isEmpty);
      final baru = AppSettings(txTerhapus: ['u1', 'u2']);
      expect(AppSettings.fromJson(baru.toJson()).txTerhapus, ['u1', 'u2']);
    });
  });

  group('Anti-bangkit dua perangkat v0.61.0', () {
    test('B memegang salinan, A reset: gabungan B membuangnya, tidak bangkit di A', () {
      final dalam = tx('u-dalam', DateTime(2026, 12, 5, 10), 49000);
      final luar = tx('u-luar', DateTime(2026, 12, 20, 10), 12000);
      // A mereset rentang 1–10 Des: u-dalam terhapus lokal,
      // penandanya terpasang. B belum tahu, masih memegang
      // salinan dan mengunggahnya ke awan.
      final penandaA = {'u-dalam'};
      final lokalA = [luar];
      final serverSesudahBUnggah = [dalam, luar];

      // A sinkron lagi: salinan B di awan tidak bangkit di A.
      final hasilA = gabungTransaksi(lokalA, serverSesudahBUnggah, penandaA);
      expect(hasilA.map(kunciTx), ['u-luar']);

      // B sinkron dan menerima penanda: salinannya ikut
      // hilang, yang di luar rentang utuh.
      final hasilB = gabungTransaksi([dalam, luar], [luar], penandaA);
      expect(hasilB.map(kunciTx), ['u-luar']);
    });
  });

  group('Layar Reset Penjualan v0.61.0', () {
    Future<void> pompa(WidgetTester tester, [int ms = 400]) async {
      await tester.pump(Duration(milliseconds: ms));
      await tester.pump(Duration(milliseconds: ms));
    }

    List<TxRecord> txBulanIni() {
      final now = DateTime.now();
      return [
        tx('u1', DateTime(now.year, now.month, 1, 10), 49000),
        tx('u2', DateTime(now.year, now.month, 1, 11), 12000, status: 'Batal'),
        tx('u3', DateTime(now.year - 1, 6, 15, 10), 99000),
      ];
    }

    testWidgets('Pratinjau per status; ketik RESET salah tidak menghapus, benar menghapus', (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      var panggilan = 0;
      await tester.pumpWidget(MaterialApp(
        theme: buildTheme(),
        home: ResetPenjualanScreen(
          transactions: txBulanIni(),
          onReset: (dari, sampai) {
            panggilan++;
            return 2;
          },
        ),
      ));
      await pompa(tester);
      expect(find.text('2 transaksi'), findsOneWidget);
      expect(find.text('Lunas'), findsOneWidget);
      expect(find.text('Batal'), findsOneWidget);
      expect(find.text('Ekspor Dulu Sebelum Reset'), findsOneWidget);

      final tombolReset = find.widgetWithText(PrimaryButton, 'Reset Penjualan');
      await tester.ensureVisible(tombolReset);
      await pompa(tester, 250);
      await tester.tap(tombolReset);
      await pompa(tester);
      expect(find.text('Reset Penjualan?'), findsOneWidget);

      // Ketik salah: tombol konfirmasi mati, tidak menghapus.
      await tester.enterText(find.byType(TextField), 'SALAH');
      await pompa(tester, 250);
      final konfirmasi = tester.widget<PrimaryButton>(find.widgetWithText(PrimaryButton, 'Reset Penjualan').last);
      expect(konfirmasi.onPressed, isNull);
      expect(panggilan, 0);

      await tester.enterText(find.byType(TextField), 'RESET');
      await pompa(tester, 250);
      await tester.tap(find.widgetWithText(PrimaryButton, 'Reset Penjualan').last);
      await pompa(tester);
      expect(panggilan, 1);
      await tester.pump(const Duration(milliseconds: 700));
    });

    testWidgets('Rentang kosong: pesan jelas, tombol ekspor + reset mati', (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: buildTheme(),
        home: ResetPenjualanScreen(
          transactions: [tx('u-lama', DateTime(2020, 1, 1), 10000)],
          onReset: (dari, sampai) => 0,
        ),
      ));
      await pompa(tester);
      expect(find.textContaining('Tidak ada transaksi pada rentang ini'), findsOneWidget);
      final ekspor = tester.widget<PrimaryButton>(find.widgetWithText(PrimaryButton, 'Ekspor Dulu Sebelum Reset'));
      final reset = tester.widget<PrimaryButton>(find.widgetWithText(PrimaryButton, 'Reset Penjualan'));
      expect(ekspor.onPressed, isNull);
      expect(reset.onPressed, isNull);
    });

    testWidgets('Kasir tidak melihat Reset Penjualan di pengaturannya', (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: buildTheme(),
        home: Scaffold(
          body: PengaturanKasirScreen(
            namaKasir: 'cano',
            namaTemaWarna: 'Bawaan',
            onOpenWarnaTema: () {},
            statusPrinter: 'Belum diatur',
            onOpenPrinter: () {},
            statusSesiKasir: 'Belum dibuka',
            onOpenSesiKasir: () {},
            onOpenCabang: () {},
            onGantiKasir: () {},
          ),
        ),
      ));
      await pompa(tester);
      expect(find.text('Reset Penjualan'), findsNothing);
      expect(find.text('Zona Berbahaya'), findsNothing);
    });
  });
}
