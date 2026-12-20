// Patch v0.46.0 — sesi kasir MENUMPUK (akar "Tutup Kasir
// tidak bisa" yang sebenarnya di perangkat klien).
//
// Bukti dari awan usaha klien (dicek 2026-12-10): ada EMPAT
// sesi tidak pernah tertutup — satu sejak 17 Nov 2026
// 20:19, dua lagi dibuka 8 Des beda 9 detik. Aplikasi cuma
// menampilkan & menutup sesi terbuka PERTAMA, jadi tiap
// Tutup Kasir selesai, sesi berikutnya naik — kelihatan
// seperti tidak bisa ditutup sama sekali. Sesi menggantung
// itu sudah ditutup dari server atas perintah Adnan.
//
// Obat di versi ini:
// 1. _bukaSesi menolak membuat sesi baru bila masih ada
//    sesi terbuka di cabang aktif.
// 2. Sapu sesi ganda di shell: sesudah muat lokal & sesudah
//    terapkan hasil sinkron, satu cabang hanya boleh punya
//    SATU sesi terbuka — yang dibuka paling dulu bertahan,
//    sisanya ditutup otomatis berjendela kosong.
// 3. Halaman Sesi Kasir menampilkan SEMUA sesi terbuka;
//    sesi tambahan punya tombol Tutup Kasir sendiri yang
//    menutup sesi itu (bukan sesi utama).
// 4. Status sesi di Pengaturan menampilkan TANGGAL
//    ('Buka sejak 17 Nov 20:19'), bukan jam saja.

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:avoera_pos/data.dart';
import 'package:avoera_pos/main.dart';
import 'package:avoera_pos/screens/pengaturan_screen.dart';
import 'package:avoera_pos/screens/sesi_kasir_screen.dart';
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

Widget _bungkus(Widget anak) => MaterialApp(home: anak);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await _muatFont();
  });

  testWidgets('SesiKasirScreen: sesi terbuka kedua tampil & bisa ditutup sendiri', (tester) async {
    final utama = SesiKasir(id: 's-utama', branchId: 'utama', dibukaPada: DateTime(2026, 12, 10, 8), modalAwal: 200000, namaKasir: 'Sari');
    final ganda = SesiKasir(id: 's-ganda', branchId: 'utama', dibukaPada: DateTime(2026, 12, 10, 9, 30), modalAwal: 20000, namaKasir: 'Cano');
    SesiKasir? tertutup;
    await tester.pumpWidget(_bungkus(SesiKasirScreen(
      sesi: [ganda, utama],
      transactions: const [],
      expenses: const [],
      branchId: 'utama',
      branchName: 'Cabang Utama',
      onBuka: (_, __) {},
      onTutup: (s, f, l, p, c) { tertutup = s; return true; },
    )));
    await tester.pumpAndSettle();

    expect(find.text('Kasir Sedang Buka'), findsOneWidget);
    expect(find.text('Sesi lain yang masih terbuka'), findsOneWidget);
    // Tombol tutup: satu tombol utama + satu di baris sesi ganda.
    expect(find.text('Tutup Kasir'), findsNWidgets(2));

    // Ketuk Tutup Kasir di baris sesi ganda → lembar untuk
    // sesi ITU yang terbuka. Seksinya di bawah lipatan —
    // gulir dulu sampai tombolnya kelihatan.
    await tester.ensureVisible(find.widgetWithText(TextButton, 'Tutup Kasir'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Tutup Kasir'));
    await tester.pumpAndSettle();
    final kolomFisik = find.descendant(of: find.byType(BottomSheet), matching: find.byType(TextField)).first;
    await tester.enterText(kolomFisik, '150000');
    await tester.pump();
    await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.widgetWithText(PrimaryButton, 'Tutup Kasir')));
    await tester.pumpAndSettle();

    expect(tertutup?.id, 's-ganda', reason: 'yang tertutup harus sesi ganda, bukan sesi utama');
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('aplikasi penuh: sesi ganda warisan disapu saat muat, status Pengaturan bertanggal', (tester) async {
    SharedPreferences.setMockInitialValues({
      'avoera.settings.v1': '{"onboarded":true}',
      'avoera.sesi.v1': '['
          '{"id":"s-ganda","branchId":"c1","dibukaPada":"2026-12-08T11:34:57.000","modalAwal":200000,"namaKasir":"cano","ditutupPada":null,"tunaiFisik":null,"pengeluaranLaci":null,"catatan":""},'
          '{"id":"s-lama","branchId":"c1","dibukaPada":"2026-11-17T20:19:50.000","modalAwal":200000,"namaKasir":"Cano","ditutupPada":null,"tunaiFisik":null,"pengeluaranLaci":null,"catatan":""}'
          ']',
    });
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const KasirFnbApp());
    await tester.pumpAndSettle();

    // Pengingat tutup kasir (v0.50.0): sesi yang bertahan
    // dibuka 17 Nov (hari sebelumnya) → pengingat muncul;
    // tunda dengan "Nanti".
    if (find.text('Kasir Belum Ditutup').evaluate().isNotEmpty) {
      await tester.tap(find.text('Nanti'));
      await tester.pumpAndSettle();
    }

    // Ke Pengaturan lewat sidebar: status sesi menampilkan
    // TANGGAL sesi yang bertahan (17 Nov), bukan jam saja.
    // Baris Sesi Kasir ada di tengah halaman — gulir dulu.
    await tester.tap(find.widgetWithText(ListTile, 'Pengaturan'));
    await tester.pumpAndSettle();
    final daftar = find.descendant(of: find.byType(PengaturanScreen), matching: find.byType(ListView));
    for (var i = 0; i < 8 && find.text('Buka sejak 17 Nov 20:19').evaluate().isEmpty; i++) {
      await tester.drag(daftar, const Offset(0, -300));
      await tester.pumpAndSettle();
    }
    expect(find.text('Buka sejak 17 Nov 20:19'), findsOneWidget);

    // Buka halaman Sesi Kasir: sesi 17 Nov jadi sesi utama,
    // sesi ganda 8 Des sudah tertutup otomatis & masuk
    // riwayat — tidak ada lagi seksi sesi tambahan.
    await tester.tap(find.text('Sesi Kasir').first);
    await tester.pumpAndSettle();
    expect(find.text('Kasir Sedang Buka'), findsOneWidget);
    expect(find.textContaining('17 November 2026'), findsWidgets);
    expect(find.text('Sesi lain yang masih terbuka'), findsNothing);
    expect(find.textContaining('8 Desember 2026'), findsOneWidget, reason: 'sesi ganda harus tampil di riwayat sebagai sesi tertutup');
  });
}
