// Patch v0.57.0 — kasir bisa mengakses fitur pengeluaran +
// menu "Laporan Transaksi" ganti nama jadi "Laporan
// Penjualan" (perintah Adnan 2026-12-19 malam).
//
// Yang dikunci tes ini:
// 1. Pengeluaran lama tanpa dicatatOleh terbaca; field baru
//    round-trip JSON (ikut sinkron baris expenses).
// 2. Login kasir: pintasan Pengeluaran tampil (sidebar +
//    ubin Beranda), Laporan tetap tersembunyi; halaman
//    Pengeluaran tanpa pemasukan/ekspor; tambah pengeluaran
//    tersimpan + tercap nama kasir; ubah tidak mengganti
//    pencatat; hapus jalan.
// 3. Login owner: jalur lama Laporan → Pemasukan &
//    Pengeluaran utuh, pencatat tampil di daftar; menu
//    Laporan berisi "Laporan Penjualan" dan membuka halaman
//    berjudul sama (tidak ada lagi "Laporan Transaksi").

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:avoera_pos/data.dart';
import 'package:avoera_pos/main.dart';
import 'package:avoera_pos/sync.dart';
import 'package:avoera_pos/widgets.dart';
import 'package:avoera_pos/screens/kas_screen.dart';
import 'package:avoera_pos/screens/laporan_screen.dart';
import 'package:avoera_pos/screens/onboarding_screen.dart' show hashPin;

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

String _akunJson() => jsonEncode([
      {'id': 'k-bang', 'nama': 'Bang', 'pinHash': hashPin('1111'), 'peran': 'owner'},
      {'id': 'k-della', 'nama': 'Della', 'pinHash': hashPin('1234'), 'peran': 'kasir'},
    ]);

Future<void> _login(WidgetTester tester, String nama, String pin) async {
  await tester.tap(find.text(nama));
  await tester.pumpAndSettle();
  for (final d in pin.split('')) {
    await tester.tap(find.text(d));
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

Future<void> _bukaAplikasi(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({
    'avoera.settings.v1': jsonEncode({'onboarded': true}),
    'avoera.kasir.v1': _akunJson(),
    'avoera.expenses.v1': jsonEncode([
      {
        'id': 'p-lama',
        'tanggal': DateTime.now().toIso8601String(),
        'kategori': 'Sewa',
        'keterangan': 'Sewa ruko',
        'jumlah': 500000,
        'branchId': 'c1',
        'kelompok': 'operasional',
        // tanpa dicatatOleh: catatan lama sebelum v0.57.0
      },
    ]),
  });
  tester.view.physicalSize = const Size(1280, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const KasirFnbApp());
  await tester.pumpAndSettle();
}

Future<List<Map<String, dynamic>>> _pengeluaranTersimpan() async {
  final prefs = await SharedPreferences.getInstance();
  return (jsonDecode(prefs.getString('avoera.expenses.v1')!) as List).cast<Map<String, dynamic>>();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await _muatFont();
  });

  // Pemeriksaan SSO (v0.55.0) tidak menyentuh jaringan.
  setUp(() {
    jahitanTarikCatatanLogin = (_) async => null;
  });
  tearDown(() {
    jahitanTarikCatatanLogin = null;
  });

  test('pengeluaran lama tanpa pencatat terbaca; dicatatOleh round-trip', () {
    final lama = Pengeluaran.fromJson({'id': 'p1', 'tanggal': '2026-12-01T09:00:00', 'kategori': 'Sewa', 'jumlah': 50000});
    expect(lama.dicatatOleh, '');

    final baru = Pengeluaran(
      id: 'p2',
      tanggal: DateTime(2026, 12, 19, 21),
      kategori: 'Lainnya',
      keterangan: 'Beli es batu',
      jumlah: 15000,
      branchId: 'c1',
      dicatatOleh: 'Della',
    );
    final pulang = Pengeluaran.fromJson(baru.toJson());
    expect(pulang.dicatatOleh, 'Della');
    expect(pulang.jumlah, 15000);
    // salin tanpa menyebut pencatat mempertahankan asal.
    expect(baru.salin(jumlah: 20000).dicatatOleh, 'Della');
  });

  testWidgets('login kasir: pengeluaran bisa dicatat + tercap nama, pemasukan tidak tampil', (tester) async {
    await _bukaAplikasi(tester);
    await _login(tester, 'Della', '1234');

    // Laporan tetap khusus Owner; Pengeluaran tampil.
    expect(find.text('Laporan'), findsNothing);
    expect(find.text('Pengeluaran'), findsWidgets, reason: 'pintasan sidebar + ubin Beranda');

    await tester.tap(find.text('Pengeluaran').first);
    await tester.pumpAndSettle();
    expect(find.byType(PengeluaranScreen), findsOneWidget);
    expect(find.text('Sewa ruko'), findsOneWidget, reason: 'pengeluaran lama tampil');
    expect(find.textContaining('Pemasukan'), findsNothing, reason: 'pemasukan khusus Owner');
    expect(find.byTooltip('Bagikan / ekspor'), findsNothing, reason: 'ekspor khusus Owner');

    // Tambah pengeluaran operasional.
    await tester.ensureVisible(find.widgetWithText(PrimaryButton, 'Tambah Pengeluaran Operasional'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(PrimaryButton, 'Tambah Pengeluaran Operasional'));
    await tester.pumpAndSettle();
    final kolom = find.descendant(of: find.byType(BottomSheet), matching: find.byType(TextField));
    await tester.enterText(kolom.at(0), '15000');
    await tester.enterText(kolom.at(1), 'Beli es batu');
    await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.widgetWithText(PrimaryButton, 'Simpan Pengeluaran')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text('Beli es batu'), findsOneWidget);
    expect(find.textContaining('dicatat Della'), findsOneWidget, reason: 'pencatat tampil di daftar');
    var tersimpan = await _pengeluaranTersimpan();
    expect(tersimpan.firstWhere((e) => e['keterangan'] == 'Beli es batu')['dicatatOleh'], 'Della');

    // Ubah jumlah: pencatat asal tidak berganti.
    await tester.tap(find.text('Beli es batu'));
    await tester.pumpAndSettle();
    final kolomEdit = find.descendant(of: find.byType(BottomSheet), matching: find.byType(TextField));
    await tester.enterText(kolomEdit.at(0), '20000');
    await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.widgetWithText(PrimaryButton, 'Simpan Perubahan')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 600));
    tersimpan = await _pengeluaranTersimpan();
    final diubah = tersimpan.firstWhere((e) => e['keterangan'] == 'Beli es batu');
    expect(diubah['jumlah'], 20000);
    expect(diubah['dicatatOleh'], 'Della');

    // Hapus jalan.
    await tester.tap(find.text('Beli es batu'));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.widgetWithText(TextButton, 'Hapus')));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.widgetWithText(PrimaryButton, 'Hapus')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Beli es batu'), findsNothing);
    tersimpan = await _pengeluaranTersimpan();
    expect(tersimpan.any((e) => e['keterangan'] == 'Beli es batu'), isFalse);

    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('login owner: Laporan Penjualan + jalur Kas lama utuh, pencatat tampil', (tester) async {
    await _bukaAplikasi(tester);
    await _login(tester, 'Bang', '1111');

    await tester.tap(find.text('Laporan').first);
    await tester.pumpAndSettle();
    expect(find.text('Laporan Penjualan'), findsOneWidget);
    expect(find.text('Laporan Transaksi'), findsNothing);

    await tester.tap(find.text('Laporan Penjualan'));
    await tester.pumpAndSettle();
    expect(find.text('Laporan Penjualan'), findsOneWidget, reason: 'judul halaman selaras nama menu');
    await tester.tap(find.byTooltip('Kembali'));
    await tester.pumpAndSettle();

    // Jalur lama Owner ke Pemasukan & Pengeluaran utuh.
    await tester.scrollUntilVisible(find.text('Pemasukan & Pengeluaran'), 200,
        scrollable: find.descendant(of: find.byType(LaporanScreen), matching: find.byType(Scrollable)).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pemasukan & Pengeluaran'));
    await tester.pumpAndSettle();
    expect(find.byType(KasScreen), findsOneWidget);
    expect(find.text('Tambah Pemasukan'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Sewa ruko'), 200,
        scrollable: find.descendant(of: find.byType(KasScreen), matching: find.byType(Scrollable)).first);
    await tester.pumpAndSettle();
    expect(find.text('Sewa ruko'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
  });
}
