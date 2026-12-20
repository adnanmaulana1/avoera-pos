// Tes v0.59.0 (permintaan klien pilot 20 Des 2026 di grup
// CUST APK KASIR): QRIS ikut terkalkulasi di bagian bawah
// lembar Tutup Kasir + isian Potongan QRIS (pajak/biaya
// QRIS yang langsung memotong), terisi awal perkiraan
// 0,7% penjualan QRIS. Skenario persis tangkapan layar
// klien: modal Rp200.000, tunai Rp0, QRIS Rp49.000,
// pengeluaran laci Rp29.000, fisik Rp171.000 → seharusnya
// Rp171.000, selisih laci pas, potongan awal Rp343, QRIS
// bersih Rp48.657, total keseluruhan Rp219.657.
import 'dart:io';

import 'package:avoera_pos/data.dart';
import 'package:avoera_pos/screens/sesi_kasir_screen.dart';
import 'package:avoera_pos/struk.dart';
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

  // Skenario tangkapan layar klien.
  SesiKasir sesiKlien() => SesiKasir(
        branchId: 'utama',
        dibukaPada: DateTime(2026, 12, 20, 8, 0),
        modalAwal: 200000,
        namaKasir: 'cano',
      );

  const ringkasanKlien = RingkasanSesi(
    jumlahTransaksi: 1,
    totalPenjualan: 49000,
    totalTunai: 0,
    totalQris: 49000,
    totalDiskon: 0,
    totalPengeluaran: 29000,
  );

  Widget bungkusPemicu({
    required SesiKasir sesi,
    required RingkasanSesi ringkasan,
    required bool Function(int, int, int, String) onTutup,
  }) {
    return MaterialApp(
      theme: buildTheme(),
      home: Scaffold(
        body: Builder(
          builder: (ctx) => Center(
            child: ElevatedButton(
              onPressed: () => showTutupKasirSheet(ctx, sesi: sesi, ringkasan: ringkasan, onTutup: onTutup),
              child: const Text('Pemicu'),
            ),
          ),
        ),
      ),
    );
  }

  group('Hitungan QRIS v0.59.0', () {
    test('Perkiraan potongan 0,7% dibulatkan', () {
      expect(perkiraanPotonganQris(49000), 343);
      expect(perkiraanPotonganQris(0), 0);
      expect(perkiraanPotonganQris(100000), 700);
    });

    test('Sesi lama tanpa potonganQris terbaca; round-trip menyimpan potongan', () {
      final lama = SesiKasir.fromJson({
        'id': 's1',
        'branchId': 'utama',
        'dibukaPada': '2026-12-19T08:00:00.000',
        'modalAwal': 200000,
        'ditutupPada': '2026-12-19T21:00:00.000',
        'tunaiFisik': 171000,
        'pengeluaranLaci': 29000,
      });
      expect(lama.potonganQris, isNull);
      expect(lama.qrisBersih(ringkasanKlien), 49000);

      final baru = sesiKlien()
        ..ditutupPada = DateTime(2026, 12, 20, 21, 0)
        ..tunaiFisik = 171000
        ..pengeluaranLaci = 29000
        ..potonganQris = 343;
      final pulih = SesiKasir.fromJson(baru.toJson());
      expect(pulih.potonganQris, 343);
      expect(pulih.qrisBersih(ringkasanKlien), 48657);
      expect(pulih.tunaiSeharusnya(ringkasanKlien), 171000);
      expect(pulih.selisih(ringkasanKlien), 0);
      expect(pulih.totalKeseluruhan(ringkasanKlien), 219657);
    });

    test('Bagian QRIS dari pembayaran Multi ikut totalQris ringkasan sesi', () {
      final sesi = sesiKlien();
      final tx = [
        TxRecord(
          id: 'A-1',
          total: 100000,
          method: 'Multi',
          at: DateTime(2026, 12, 20, 10, 0),
          items: 2,
          branchId: 'utama',
          bagianBayar: const [BagianBayar(metode: 'Tunai', jumlah: 51000), BagianBayar(metode: 'QRIS', jumlah: 49000)],
        ),
      ];
      final r = ringkasSesi(sesi: sesi, transactions: tx, expenses: const []);
      expect(r.totalTunai, 51000);
      expect(r.totalQris, 49000);
    });

    test('Cetak laporan tutup kasir memuat potongan, QRIS bersih, total keseluruhan', () {
      final sesi = sesiKlien()
        ..ditutupPada = DateTime(2026, 12, 20, 21, 0)
        ..tunaiFisik = 171000
        ..pengeluaranLaci = 29000
        ..potonganQris = 343;
      final teks = strukKeTeks(
        susunLaporanTutupKasir(
          sesi: sesi,
          ringkasan: ringkasanKlien,
          desain: DesainStruk(),
          namaUsaha: 'Avorea Cafe',
          alamat: '',
          telepon: '',
          branchName: '',
        ),
        32,
      );
      expect(teks, contains('Penjualan QRIS'));
      expect(teks, contains('Potongan QRIS'));
      expect(teks, contains('Rp343'));
      expect(teks, contains('QRIS bersih'));
      expect(teks, contains('Rp48.657'));
      expect(teks, contains('TOTAL KESELURUHAN'));
      expect(teks, contains('Rp219.657'));
      expect(teks, contains('Selisih laci'));
    });
  });

  group('Lembar Tutup Kasir v0.59.0', () {
    testWidgets('Skenario klien: potongan awal 343, bersih + total tampil, tersimpan saat tutup', (tester) async {
      tester.view.physicalSize = const Size(420, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final sesi = sesiKlien();
      int? potonganTersimpan;
      await tester.pumpWidget(bungkusPemicu(
        sesi: sesi,
        ringkasan: ringkasanKlien,
        onTutup: (fisik, keluar, potongan, catatan) {
          sesi.ditutupPada = DateTime(2026, 12, 20, 21, 0);
          sesi.tunaiFisik = fisik;
          sesi.pengeluaranLaci = keluar;
          sesi.potonganQris = potongan;
          potonganTersimpan = potongan;
          return true;
        },
      ));
      await tester.tap(find.text('Pemicu'));
      await tester.pumpAndSettle();

      // Isian potongan terisi awal perkiraan 0,7% x 49.000.
      expect(find.text('Potongan QRIS (Rp)'), findsOneWidget);
      final kolomPotongan = tester.widget<TextField>(find.byType(TextField).at(2));
      expect(kolomPotongan.controller!.text, '343');

      await tester.enterText(find.byType(TextField).first, '171000');
      await tester.pumpAndSettle();
      expect(find.text('Seharusnya di laci: Rp171.000'), findsOneWidget);
      expect(find.text('Selisih laci: Pas — tidak ada selisih.'), findsOneWidget);
      expect(find.text('QRIS bersih masuk rekening: Rp48.657'), findsOneWidget);
      expect(find.text('QRIS Rp49.000 − potongan Rp343'), findsOneWidget);
      expect(find.text('Total keseluruhan: Rp219.657'), findsOneWidget);

      await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.byType(PrimaryButton)));
      await tester.pumpAndSettle();
      expect(potonganTersimpan, 343);
      expect(sesi.potonganQris, 343);
      await tester.pump(const Duration(milliseconds: 600));
    });

    testWidgets('Potongan diubah manual lalu dikosongkan: bersih + total mengikuti', (tester) async {
      tester.view.physicalSize = const Size(420, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(bungkusPemicu(sesi: sesiKlien(), ringkasan: ringkasanKlien, onTutup: (_, __, ___, ____) => true));
      await tester.tap(find.text('Pemicu'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '171000');
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).at(2), '1000');
      await tester.pumpAndSettle();
      expect(find.text('QRIS bersih masuk rekening: Rp48.000'), findsOneWidget);
      expect(find.text('Total keseluruhan: Rp219.000'), findsOneWidget);

      await tester.enterText(find.byType(TextField).at(2), '');
      await tester.pumpAndSettle();
      expect(find.text('QRIS bersih masuk rekening: Rp49.000'), findsOneWidget);
      expect(find.text('Total keseluruhan: Rp220.000'), findsOneWidget);
      // Selisih laci tidak ikut berubah oleh potongan QRIS.
      expect(find.text('Selisih laci: Pas — tidak ada selisih.'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 600));
    });

    testWidgets('Penjualan QRIS Rp0: bagian QRIS disembunyikan, lembar tetap ringkas', (tester) async {
      tester.view.physicalSize = const Size(420, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      const ringkasanTunai = RingkasanSesi(
        jumlahTransaksi: 3,
        totalPenjualan: 90000,
        totalTunai: 90000,
        totalQris: 0,
        totalDiskon: 0,
        totalPengeluaran: 0,
      );
      await tester.pumpWidget(bungkusPemicu(sesi: sesiKlien(), ringkasan: ringkasanTunai, onTutup: (_, __, ___, ____) => true));
      await tester.tap(find.text('Pemicu'));
      await tester.pumpAndSettle();
      expect(find.text('Potongan QRIS (Rp)'), findsNothing);
      expect(find.textContaining('QRIS bersih'), findsNothing);
      expect(find.textContaining('Total keseluruhan'), findsNothing);
      await tester.enterText(find.byType(TextField).first, '290000');
      await tester.pumpAndSettle();
      expect(find.text('Seharusnya di laci: Rp290.000'), findsOneWidget);
      expect(find.text('Selisih laci: Pas — tidak ada selisih.'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 600));
    });

    testWidgets('Detail Sesi menampilkan potongan, QRIS bersih, total keseluruhan', (tester) async {
      tester.view.physicalSize = const Size(420, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final sesi = sesiKlien()
        ..ditutupPada = DateTime(2026, 12, 20, 21, 0)
        ..tunaiFisik = 171000
        ..pengeluaranLaci = 29000
        ..potonganQris = 343;
      final tx = [
        TxRecord(id: 'A-1', total: 49000, method: 'QRIS', at: DateTime(2026, 12, 20, 10, 0), items: 1, branchId: 'utama'),
      ];
      final keluar = [Pengeluaran(tanggal: DateTime(2026, 12, 20, 9, 0), kategori: 'Lainnya', jumlah: 29000, branchId: 'utama')];
      await tester.pumpWidget(MaterialApp(
        theme: buildTheme(),
        home: DetailSesiScreen(sesi: sesi, transactions: tx, expenses: keluar),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Potongan QRIS'), findsOneWidget);
      expect(find.text('Rp343'), findsOneWidget);
      expect(find.text('QRIS bersih masuk rekening'), findsOneWidget);
      expect(find.text('Rp48.657'), findsOneWidget);
      expect(find.text('Total keseluruhan'), findsOneWidget);
      expect(find.text('Rp219.657'), findsOneWidget);
      expect(find.text('Selisih laci'), findsOneWidget);
    });
  });
}
