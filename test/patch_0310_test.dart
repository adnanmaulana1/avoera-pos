// Tes v0.31.0 — wizard gabung usaha (permintaan Adnan
// 2026-11-30): pemasangan baru memuat seluruh cabang dari
// awan, pengguna memilih cabang perangkat ini (atau cabang
// baru), lalu masuk memakai PIN usaha. Hash PIN kini ikut
// sinkron supaya pemeriksaan itu bisa dilakukan.
import 'dart:io';

import 'package:avoera_pos/data.dart';
import 'package:avoera_pos/screens/onboarding_screen.dart';
import 'package:avoera_pos/sync.dart';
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
    final icons = FontLoader('MaterialIcons');
    icons.addFont(Future.value(ByteData.view((await File('$dir/MaterialIcons-Regular.otf').readAsBytes()).buffer)));
    await icons.load();
    final jakarta = FontLoader('Plus Jakarta Sans');
    for (final f in ['PlusJakartaSans-Regular.ttf', 'PlusJakartaSans-Medium.ttf', 'PlusJakartaSans-SemiBold.ttf', 'PlusJakartaSans-Bold.ttf', 'PlusJakartaSans-ExtraBold.ttf']) {
      jakarta.addFont(Future.value(ByteData.view((await File('/home/hatch/workspace/projects/avoera-pos/assets/fonts/$f').readAsBytes()).buffer)));
    }
    await jakarta.load();
    final lucide = FontLoader('Lucide');
    lucide.addFont(Future.value(ByteData.view((await File('/home/hatch/workspace/projects/avoera-pos/assets/fonts/Lucide.ttf').readAsBytes()).buffer)));
    await lucide.load();
  });

  test('intipAwan tanpa kode usaha = null (tanpa jaringan)', () async {
    expect(await intipAwan(AppSettings()), isNull);
    expect(hashPin('1234'), hashPin('1234'));
    expect(hashPin('1234'), isNot(hashPin('1235')));
  });

  testWidgets('gabung: pilih cabang awan + PIN usaha benar → masuk sebagai cabang itu', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    AppSettings? hasil;
    var gerbangDipanggil = false;
    await tester.pumpWidget(MaterialApp(
      home: OnboardingFlow(
        initial: AppSettings(),
        onDone: (s) => hasil = s,
        sebelumSelesai: () async => gerbangDipanggil = true,
        muatInfoAwan: () async => InfoAwan(
          branches: [Branch(id: 'c1', name: 'Cabang Utama'), Branch(id: 'c2', name: 'Cabang Kedua')],
          namaUsaha: 'Avorea Cafe & Resto',
          pinHash: hashPin('1234'),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 800));
    await tester.tap(find.text('Lewati'));
    await tester.pumpAndSettle();
    expect(find.text('Gabung ke Usahamu'), findsOneWidget);
    expect(find.text('Cabang Kedua'), findsOneWidget);
    // PIN usaha sudah ada di awan → tidak ada kolom ulangi.
    expect(find.text('Ulangi PIN'), findsNothing);
    await tester.tap(find.text('Cabang Kedua'));
    await tester.pumpAndSettle();
    // PIN salah ditolak.
    await tester.enterText(find.byType(TextField), '9999');
    await tester.ensureVisible(find.text('Mulai Berjualan'));
    await tester.tap(find.text('Mulai Berjualan'));
    await tester.pumpAndSettle();
    expect(find.textContaining('PIN usaha salah'), findsOneWidget);
    expect(hasil, isNull);
    // PIN benar → gerbang sinkron jalan, masuk sebagai c2.
    await tester.enterText(find.byType(TextField), '1234');
    await tester.tap(find.text('Mulai Berjualan'));
    await tester.pumpAndSettle();
    expect(gerbangDipanggil, isTrue);
    expect(hasil, isNotNull);
    expect(hasil!.onboarded, isTrue);
    expect(hasil!.activeBranchId, 'c2');
    expect(hasil!.branches.map((b) => b.id), ['c1', 'c2']);
    expect(hasil!.pinHash, hashPin('1234'));
  });

  testWidgets('gabung: cabang baru + awan belum punya PIN → PIN dibuat jadi PIN usaha', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    AppSettings? hasil;
    await tester.pumpWidget(MaterialApp(
      home: OnboardingFlow(
        initial: AppSettings(),
        onDone: (s) => hasil = s,
        muatInfoAwan: () async => InfoAwan(
          branches: [Branch(id: 'c1', name: 'Cabang Utama')],
          namaUsaha: 'Avorea Cafe & Resto',
          pinHash: '',
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 800));
    await tester.tap(find.text('Lewati'));
    await tester.pumpAndSettle();
    expect(find.text('Gabung ke Usahamu'), findsOneWidget);
    expect(find.text('Ulangi PIN'), findsOneWidget);
    await tester.tap(find.text('Cabang baru'));
    await tester.pumpAndSettle();
    final kolom = find.byType(TextField);
    await tester.enterText(kolom.at(0), 'Cabang Ketiga');
    await tester.enterText(kolom.at(1), '4321');
    await tester.enterText(kolom.at(2), '4321');
    await tester.ensureVisible(find.text('Mulai Berjualan'));
    await tester.tap(find.text('Mulai Berjualan'));
    await tester.pumpAndSettle();
    expect(hasil, isNotNull);
    expect(hasil!.branches.map((b) => b.name), contains('Cabang Ketiga'));
    expect(hasil!.activeBranch.name, 'Cabang Ketiga');
    expect(hasil!.pinHash, hashPin('4321'));
  });

  testWidgets('awan tak terjangkau → wizard buat seperti biasa', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: OnboardingFlow(
        initial: AppSettings(),
        onDone: (_) {},
        muatInfoAwan: () async => null,
      ),
    ));
    await tester.pump(const Duration(milliseconds: 800));
    await tester.tap(find.text('Lewati'));
    await tester.pumpAndSettle();
    expect(find.text('Atur Cabang Pertama'), findsOneWidget);
    expect(find.text('Gabung ke Usahamu'), findsNothing);
  });
}
