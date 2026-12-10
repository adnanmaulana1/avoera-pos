// Tes v0.43.0 (permintaan Adnan 2026-12-10 dari contoh
// aplikasi Kasaba): Buka Kasir dengan judul "Kasir Belum
// Dibuka", kotak nominal besar, chip nominal cepat
// (Rp 100K/200K/500K/1M), nama kasir opsional, tombol Buka
// Kasir, tautan "Lihat sesi kasir yang aktif", dan bisa
// ditutup tanpa membuka kasir.
// v0.49.0: tampilannya jadi HALAMAN PENUH (BukaKasirScreen),
// bukan dialog lagi — kata Adnan "jadikan 1 halaman aja,
// jangan popup" sesudah dialog dua kali dilebarkan tetap
// terasa sempit.
import 'dart:io';

import 'package:avoera_pos/ikon.dart';
import 'package:avoera_pos/screens/sesi_kasir_screen.dart';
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

  Widget bungkusPemicu({
    required void Function(String, int) onBuka,
    VoidCallback? onLihatSesi,
  }) {
    return MaterialApp(
      theme: buildTheme(),
      home: Scaffold(
        body: Builder(
          builder: (ctx) => Center(
            child: ElevatedButton(
              onPressed: () => showBukaKasirDialog(ctx, onBuka: onBuka, onLihatSesi: onLihatSesi),
              child: const Text('Pemicu'),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> bukaHalaman(WidgetTester tester) async {
    await tester.tap(find.text('Pemicu'));
    await tester.pumpAndSettle();
  }

  group('Buka Kasir halaman penuh (v0.49.0, dulu dialog v0.43.0)', () {
    testWidgets('Judul, subjudul, chip, dan tautan tampil; halaman penuh, BUKAN dialog/lembar', (tester) async {
      await tester.pumpWidget(bungkusPemicu(onBuka: (_, __) {}));
      await bukaHalaman(tester);
      expect(find.byType(BukaKasirScreen), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.text('Kasir Belum Dibuka'), findsOneWidget);
      expect(find.text('Buka kasir untuk mulai transaksi'), findsOneWidget);
      expect(find.text('Nama kasir (boleh kosong)'), findsOneWidget);
      expect(find.text('Rp 100K'), findsOneWidget);
      expect(find.text('Rp 200K'), findsOneWidget);
      expect(find.text('Rp 500K'), findsOneWidget);
      expect(find.text('Rp 1M'), findsOneWidget);
      expect(find.text('Lihat sesi kasir yang aktif'), findsOneWidget);
      // Chip TANPA ikon centang (aturan permanen Adnan).
      expect(find.byIcon(Icons.check), findsNothing);
      expect(find.byIcon(Icons.check_circle), findsNothing);
    });

    testWidgets('Chip mengatur nominal; tombol Buka Kasir memanggil callback dengan nominal benar', (tester) async {
      String? nama;
      int? modal;
      await tester.pumpWidget(bungkusPemicu(onBuka: (n, m) {
        nama = n;
        modal = m;
      }));
      await bukaHalaman(tester);
      await tester.tap(find.text('Rp 500K'));
      await tester.pumpAndSettle();
      // Kotak nominal besar ikut berubah (format ribuan).
      expect(find.text('500.000'), findsOneWidget);
      await tester.tap(find.descendant(of: find.byType(BukaKasirScreen), matching: find.byType(PrimaryButton)));
      await tester.pumpAndSettle();
      expect(nama, '');
      expect(modal, 500000);
      expect(find.byType(BukaKasirScreen), findsNothing);
      await tester.pump(const Duration(milliseconds: 600));
    });

    testWidgets('Ketik nominal sendiri + nama kasir terbawa ke callback', (tester) async {
      String? nama;
      int? modal;
      await tester.pumpWidget(bungkusPemicu(onBuka: (n, m) {
        nama = n;
        modal = m;
      }));
      await bukaHalaman(tester);
      final kolom = find.descendant(of: find.byType(BukaKasirScreen), matching: find.byType(TextField));
      await tester.enterText(kolom.at(0), 'Sari');
      await tester.enterText(kolom.at(1), '75000');
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: find.byType(BukaKasirScreen), matching: find.byType(PrimaryButton)));
      await tester.pumpAndSettle();
      expect(nama, 'Sari');
      expect(modal, 75000);
      await tester.pump(const Duration(milliseconds: 600));
    });

    testWidgets('Halaman bisa ditutup tanpa membuka kasir (tombol X)', (tester) async {
      var terpanggil = false;
      await tester.pumpWidget(bungkusPemicu(onBuka: (_, __) => terpanggil = true));
      await bukaHalaman(tester);
      expect(find.byType(BukaKasirScreen), findsOneWidget);
      await tester.tap(find.byIcon(Ikon.close));
      await tester.pumpAndSettle();
      expect(find.byType(BukaKasirScreen), findsNothing);
      expect(terpanggil, isFalse);
      await tester.pump(const Duration(milliseconds: 600));
    });

    testWidgets('Tautan sesi menutup halaman lalu memanggil onLihatSesi', (tester) async {
      var lihat = false;
      await tester.pumpWidget(bungkusPemicu(onBuka: (_, __) {}, onLihatSesi: () => lihat = true));
      await bukaHalaman(tester);
      await tester.tap(find.text('Lihat sesi kasir yang aktif'));
      await tester.pumpAndSettle();
      expect(find.byType(BukaKasirScreen), findsNothing);
      expect(lihat, isTrue);
      await tester.pump(const Duration(milliseconds: 600));
    });
  });
}
