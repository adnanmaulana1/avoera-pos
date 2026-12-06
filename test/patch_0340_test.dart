// Patch v0.34.0 — metode pembayaran ditambah & gambar QR
// contoh dihapus (kata Adnan 2026-12-06 dari tangkapan layar
// HP-nya): QRIS tetap jadi opsi walau QRIS SoraPay belum
// aktif, tapi tanpa barcode contoh; metode lain (Transfer
// Bank, E-Wallet, Multi, Hutang) diperlakukan sama — cukup
// dipilih, langsung bisa Proses Bayar, tercatat apa adanya.

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:avoera_pos/screens/pembayaran_screen.dart';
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

/// Pegang hasil pop halaman Pembayaran dari luar closure.
class _Pemegang {
  HasilBayar? hasil;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await _muatFont();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<_Pemegang> bukaBayar(WidgetTester tester) async {
    // Layar tinggi supaya seluruh halaman terbangun (ListView
    // malas membangun bagian di luar layar).
    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final pegang = _Pemegang();
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () async {
                pegang.hasil = await Navigator.of(context).push<HasilBayar>(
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
    return pegang;
  }

  testWidgets('lima metode tampil (Hutang dihapus v0.35.0); QRIS tanpa gambar QR contoh', (tester) async {
    await bukaBayar(tester);
    for (final m in ['Tunai', 'QRIS', 'Transfer Bank', 'E-Wallet', 'Multi']) {
      expect(find.text(m), findsOneWidget, reason: 'metode $m harus tampil');
    }
    expect(find.text('Hutang'), findsNothing);
    await tester.tap(find.text('QRIS'));
    await tester.pumpAndSettle();
    expect(find.text('Tampilkan QR ini ke pelanggan'), findsNothing);
    expect(find.textContaining('Kode QR asli'), findsNothing);
    // QRIS langsung bisa diproses tanpa nominal.
    final proses = find.widgetWithText(PrimaryButton, 'Proses Bayar');
    expect(tester.widget<PrimaryButton>(proses).onPressed, isNotNull);
  });

  testWidgets('pilih Transfer Bank → hasil metode tercatat apa adanya', (tester) async {
    final pegang = await bukaBayar(tester);
    await tester.tap(find.text('Transfer Bank'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Proses Bayar'));
    await tester.pumpAndSettle();
    expect(pegang.hasil, isNotNull);
    expect(pegang.hasil!.metode, 'Transfer Bank');
  });
}
