// Tes v0.44.0 (permintaan Adnan 2026-12-10 dari contoh
// aplikasi Kasaba): sesudah Tutup Kasir berhasil, tampil
// lembar sukses "Kasir Ditutup" — total Penjualan & jumlah
// Transaksi dari ringkasan sesi yang sama, tombol "Cetak
// Laporan" lewat jalur cetak yang ada, tautan "Lewati".
// Lembar yang dibatalkan TIDAK memunculkan lembar sukses.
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

  SesiKasir sesiBaru() => SesiKasir(
        branchId: 'utama',
        dibukaPada: DateTime(2026, 12, 10, 8, 0),
        modalAwal: 200000,
        namaKasir: 'Sari',
      );

  const ringkasan = RingkasanSesi(
    jumlahTransaksi: 7,
    totalPenjualan: 450000,
    totalTunai: 300000,
    totalQris: 150000,
    totalDiskon: 0,
    totalPengeluaran: 0,
  );

  Widget bungkusPemicu({
    required SesiKasir sesi,
    required bool Function(int, int, int, String) onTutup,
    Future<String?> Function(SesiKasir, RingkasanSesi)? onCetakLaporan,
  }) {
    return MaterialApp(
      theme: buildTheme(),
      home: Scaffold(
        body: Builder(
          builder: (ctx) => Center(
            child: ElevatedButton(
              onPressed: () => showTutupKasirSheet(ctx, sesi: sesi, ringkasan: ringkasan, onTutup: onTutup, onCetakLaporan: onCetakLaporan),
              child: const Text('Pemicu'),
            ),
          ),
        ),
      ),
    );
  }

  bool Function(int, int, int, String) penutup(SesiKasir sesi) => (fisik, keluar, potongan, catatan) {
        sesi.ditutupPada = DateTime(2026, 12, 10, 21, 0);
        sesi.tunaiFisik = fisik;
        sesi.pengeluaranLaci = keluar;
        sesi.catatan = catatan;
        return true;
      };

  Future<void> bukaDanTutup(WidgetTester tester) async {
    await tester.tap(find.text('Pemicu'));
    await tester.pumpAndSettle();
    // Kolom pertama = hitung fisik. Seharusnya di laci:
    // modal 200rb + tunai 300rb − keluar 0 = 500rb → Pas.
    await tester.enterText(find.byType(TextField).first, '500000');
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.byType(PrimaryButton)));
    await tester.pumpAndSettle();
  }

  group('Lembar sukses Kasir Ditutup v0.44.0', () {
    testWidgets('Sesudah tutup berhasil: judul + angka penjualan & transaksi benar', (tester) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final sesi = sesiBaru();
      await tester.pumpWidget(bungkusPemicu(sesi: sesi, onTutup: penutup(sesi), onCetakLaporan: (_, __) async => null));
      await bukaDanTutup(tester);
      expect(sesi.terbuka, isFalse);
      expect(find.text('Kasir Ditutup'), findsOneWidget);
      expect(find.text('Rp450.000'), findsOneWidget);
      expect(find.text('Penjualan'), findsOneWidget);
      expect(find.text('7'), findsOneWidget);
      expect(find.text('Transaksi'), findsOneWidget);
      expect(find.text('Cetak Laporan'), findsOneWidget);
      expect(find.text('Lewati'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 600));
    });

    testWidgets('Lewati menutup lembar sukses', (tester) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final sesi = sesiBaru();
      await tester.pumpWidget(bungkusPemicu(sesi: sesi, onTutup: penutup(sesi), onCetakLaporan: (_, __) async => null));
      await bukaDanTutup(tester);
      expect(find.text('Kasir Ditutup'), findsOneWidget);
      await tester.tap(find.text('Lewati'));
      await tester.pumpAndSettle();
      expect(find.text('Kasir Ditutup'), findsNothing);
      await tester.pump(const Duration(milliseconds: 600));
    });

    testWidgets('Cetak Laporan memanggil jalur cetak dengan sesi & ringkasan yang sama', (tester) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final sesi = sesiBaru();
      SesiKasir? sesiDicetak;
      RingkasanSesi? ringkasanDicetak;
      await tester.pumpWidget(bungkusPemicu(
        sesi: sesi,
        onTutup: penutup(sesi),
        onCetakLaporan: (s, r) async {
          sesiDicetak = s;
          ringkasanDicetak = r;
          return null;
        },
      ));
      await bukaDanTutup(tester);
      await tester.tap(find.text('Cetak Laporan'));
      await tester.pumpAndSettle();
      expect(sesiDicetak?.id, sesi.id);
      expect(ringkasanDicetak?.totalPenjualan, 450000);
      expect(ringkasanDicetak?.jumlahTransaksi, 7);
      expect(find.text('Kasir Ditutup'), findsNothing);
      expect(find.textContaining('Laporan terkirim ke printer.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('Lembar tutup dibatalkan → lembar sukses TIDAK tampil', (tester) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final sesi = sesiBaru();
      await tester.pumpWidget(bungkusPemicu(sesi: sesi, onTutup: penutup(sesi), onCetakLaporan: (_, __) async => null));
      await tester.tap(find.text('Pemicu'));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(sesi.terbuka, isTrue);
      expect(find.text('Kasir Ditutup'), findsNothing);
      await tester.pump(const Duration(milliseconds: 600));
    });

    testWidgets('showKasirDitutupSheet langsung: angka dari ringkasan yang diberikan', (tester) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final sesi = sesiBaru()..ditutupPada = DateTime(2026, 12, 10, 21, 0);
      await tester.pumpWidget(MaterialApp(
        theme: buildTheme(),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => Center(
              child: ElevatedButton(
                onPressed: () => showKasirDitutupSheet(ctx, sesi: sesi, ringkasan: ringkasan, onCetak: () async => 'Printer belum diatur.'),
                child: const Text('Pemicu'),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('Pemicu'));
      await tester.pumpAndSettle();
      expect(find.text('Kasir Ditutup'), findsOneWidget);
      expect(find.text('Rp450.000'), findsOneWidget);
      // Cetak gagal (printer belum diatur) → pesan jujurnya
      // tampil sebagai toast, sama seperti cetak struk.
      await tester.tap(find.text('Cetak Laporan'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Printer belum diatur.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
    });
  });

  group('Isi laporan tutup kasir (struk.dart)', () {
    test('susunLaporanTutupKasir memuat total, transaksi, dan rekonsiliasi', () {
      final sesi = sesiBaru()
        ..ditutupPada = DateTime(2026, 12, 10, 21, 0)
        ..tunaiFisik = 500000
        ..pengeluaranLaci = 0;
      final teks = strukKeTeks(
        susunLaporanTutupKasir(
          sesi: sesi,
          ringkasan: ringkasan,
          desain: DesainStruk(),
          namaUsaha: 'Avorea',
          alamat: '',
          telepon: '',
          branchName: 'Cabang Utama',
        ),
        32,
      );
      expect(teks, contains('TUTUP KASIR'));
      expect(teks, contains('Sari'));
      expect(teks, contains('TOTAL PENJUALAN'));
      expect(teks, contains('Rp450.000'));
      expect(teks, contains('7 transaksi'));
      expect(teks, contains('Penjualan tunai'));
      expect(teks, contains('Rp300.000'));
      expect(teks, contains('Penjualan QRIS'));
      expect(teks, contains('Rp150.000'));
      expect(teks, contains('Seharusnya di laci'));
      expect(teks, contains('Selisih'));
      expect(teks, contains('Pas'));
    });
  });
}
