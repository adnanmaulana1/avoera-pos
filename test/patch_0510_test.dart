// Patch v0.51.0 — pengaturan warna tema interaktif, detail
// per komponen (permintaan Adnan 2026-12-18).
//
// Yang dikunci tes ini:
// 1. Tanpa override, SEMUA warna (komponen + turunan) persis
//    hex lama di mode terang dan gelap — kafe tidak melihat
//    perubahan apa pun sesudah update.
// 2. Preset menerapkan pasangan terang+gelap, tersimpan, dan
//    terbaca lagi; edit komponen = 'Kustom'.
// 3. Override per mode terpisah: edit gelap tidak mengubah
//    terang dan sebaliknya.
// 4. Atur ulang kembali persis bawaan.
// 5. Ganti warna langsung hidup di layar asli dalam jalan
//    aplikasi yang sama, tanpa restart.
// 6. Settings lama tanpa field warnaTema terbaca normal;
//    field tema tidak ikut payload sinkron (perangkat-lokal).
// 7. Peringatan kontras muncul bila teks nyaris sewarna latar.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:avoera_pos/data.dart';
import 'package:avoera_pos/main.dart';
import 'package:avoera_pos/sync.dart';
import 'package:avoera_pos/theme.dart';
import 'package:avoera_pos/screens/pengaturan_screen.dart';
import 'package:avoera_pos/screens/warna_tema_screen.dart';

Future<void> _muatFont() async {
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
}

void _resetWarnaStatis() {
  AppColors.gelap = false;
  AppColors.terapkanOverride({'terang': {}, 'gelap': {}});
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_muatFont);
  setUp(_resetWarnaStatis);
  tearDown(_resetWarnaStatis);

  group('bawaan = warna lama persis', () {
    test('mode terang tanpa override', () {
      AppColors.gelap = false;
      expect(AppColors.accent, const Color(0xFF059669));
      expect(AppColors.accentDark, const Color(0xFF047857));
      expect(AppColors.warning, const Color(0xFFD97706));
      expect(AppColors.danger, const Color(0xFFDC2626));
      expect(AppColors.accentSoft, const Color(0xFFECFDF5));
      expect(AppColors.ink, const Color(0xFF111827));
      expect(AppColors.muted, const Color(0xFF6B7280));
      expect(AppColors.bg, const Color(0xFFF7F7F5));
      expect(AppColors.card, Colors.white);
      expect(AppColors.border, const Color(0xFFE5E7EB));
      expect(AppColors.warningSoft, const Color(0xFFFFFBEB));
      expect(AppColors.warningBorder, const Color(0xFFFDE68A));
      expect(AppColors.track, const Color(0xFFF3F4F6));
      expect(AppColors.fieldFill, const Color(0xFFEDF1EE));
      expect(AppColors.chartBar, const Color(0xFFA7F3D0));
      expect(AppColors.chartBarActive, const Color(0xFF059669));
    });

    test('mode gelap tanpa override', () {
      AppColors.gelap = true;
      expect(AppColors.accent, const Color(0xFF059669));
      expect(AppColors.accentDark, const Color(0xFF047857));
      expect(AppColors.warning, const Color(0xFFD97706));
      expect(AppColors.danger, const Color(0xFFDC2626));
      expect(AppColors.accentSoft, const Color(0xFF0C2B21));
      expect(AppColors.ink, const Color(0xFFF3F5F4));
      expect(AppColors.muted, const Color(0xFF9BA6A0));
      expect(AppColors.bg, const Color(0xFF121614));
      expect(AppColors.card, const Color(0xFF1C211E));
      expect(AppColors.border, const Color(0xFF2D3531));
      expect(AppColors.warningSoft, const Color(0xFF2E230B));
      expect(AppColors.warningBorder, const Color(0xFF6B5518));
      expect(AppColors.track, const Color(0xFF242B27));
      expect(AppColors.fieldFill, const Color(0xFF242B27));
      expect(AppColors.chartBar, const Color(0xFF134E3A));
    });
  });

  group('preset & override per mode', () {
    test('nama preset cocok; edit komponen jadi Kustom; peta preset salinan', () {
      expect(namaPresetWarnaTema({'terang': {}, 'gelap': {}}), 'Bawaan');
      final kopi = presetWarnaTema.firstWhere((p) => p.nama == 'Kopi');
      expect(namaPresetWarnaTema(kopi.peta), 'Kopi');
      final edit = kopi.peta;
      edit['terang']!['accent'] = 0xFF000000;
      expect(namaPresetWarnaTema(edit), 'Kustom');
      // Mutasi salinan tidak menyentuh preset const-nya.
      expect(kopi.terang['accent'], 0xFF7C4A2D);
      expect(presetWarnaTema.map((p) => p.nama), ['Bawaan', 'Alpukat', 'Kopi', 'Laut', 'Bara', 'Netral']);
    });

    test('override terang tidak mengubah gelap, turunan mengikuti dasar', () {
      AppColors.terapkanOverride({
        'terang': {'accent': 0xFF1D4ED8},
        'gelap': {},
      });
      AppColors.gelap = false;
      expect(AppColors.accent, const Color(0xFF1D4ED8));
      expect(AppColors.accentDark, isNot(const Color(0xFF047857)));
      expect(AppColors.chartBar, isNot(const Color(0xFFA7F3D0)));
      AppColors.gelap = true;
      expect(AppColors.accent, const Color(0xFF059669));
      expect(AppColors.accentDark, const Color(0xFF047857));
      expect(warnaKomponenTema('accent', gelap: false), const Color(0xFF1D4ED8));
      expect(warnaKomponenTema('accent', gelap: true), const Color(0xFF059669));
    });
  });

  group('penyimpanan settings', () {
    test('preset tersimpan dan terbaca lagi persis', () {
      final laut = presetWarnaTema.firstWhere((p) => p.nama == 'Laut').peta;
      final s = AppSettings(warnaTema: laut);
      final kembali = AppSettings.fromJson(jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>);
      expect(kembali.warnaTema, laut);
      expect(namaPresetWarnaTema(kembali.warnaTema), 'Laut');
    });

    test('settings lama tanpa warnaTema terbaca; sampah diabaikan', () {
      expect(AppSettings.fromJson(const {}).warnaTema, {'terang': <String, int>{}, 'gelap': <String, int>{}});
      final s = AppSettings.fromJson(const {
        'warnaTema': {
          'terang': {'accent': 0xFF112233, 'aneh': 'bukan angka'},
          'gelap': 'bukan peta',
        },
      });
      expect(s.warnaTema['terang'], {'accent': 0xFF112233});
      expect(s.warnaTema['gelap'], isEmpty);
    });

    test('warnaTema tidak ikut payload sinkron', () {
      final s = AppSettings(
        modeTema: 'gelap',
        warnaTema: {
          'terang': {'accent': 0xFF112233},
          'gelap': {},
        },
      );
      final payload = pengaturanAmanUntukTes(s);
      expect(payload.containsKey('warnaTema'), isFalse);
      expect(payload.containsKey('modeTema'), isFalse);
      expect(payload['businessName'], s.businessName);
    });
  });

  // ---------- widget: aplikasi penuh ----------

  Future<void> bukaPengaturan(WidgetTester tester, {String settings = '{"onboarded":true}'}) async {
    SharedPreferences.setMockInitialValues({'avoera.settings.v1': settings});
    tester.view.physicalSize = const Size(780, 1688); // 390x844 @2x
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const KasirFnbApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lainnya'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Pengaturan'));
    await tester.pumpAndSettle();
    expect(find.byType(PengaturanScreen), findsOneWidget);
  }

  Future<void> bukaWarnaTema(WidgetTester tester) async {
    final scroll = find.descendant(
      of: find.byType(PengaturanScreen),
      matching: find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down),
    );
    await tester.scrollUntilVisible(find.text('Warna Tema'), 200, scrollable: scroll);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Warna Tema'));
    await tester.pumpAndSettle();
    expect(find.byType(WarnaTemaScreen), findsOneWidget);
  }

  /// Gulir daftar vertikal halaman Warna Tema sampai [target]
  /// terlihat (scrollable harus eksplisit: halaman shell lain
  /// ikut hidup di IndexedStack).
  Future<void> gulirKe(WidgetTester tester, Finder target, [double delta = 200]) async {
    final scroll = find.descendant(
      of: find.byType(WarnaTemaScreen),
      matching: find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down),
    );
    await tester.scrollUntilVisible(target, delta, scrollable: scroll);
    await tester.pumpAndSettle();
  }

  Color warnaPratinjauTombol(WidgetTester tester) {
    final c = tester.widget<Container>(find.byKey(const Key('pratinjau-tombol')));
    return (c.decoration! as BoxDecoration).color!;
  }

  testWidgets('preset Laut langsung hidup di pratinjau dan layar Pengaturan, tersimpan', (tester) async {
    await bukaPengaturan(tester);
    await bukaWarnaTema(tester);
    expect(warnaPratinjauTombol(tester), const Color(0xFF059669));

    await tester.ensureVisible(find.text('Laut'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Laut'));
    await tester.pumpAndSettle();
    expect(AppColors.accent, const Color(0xFF0369A1));
    await gulirKe(tester, find.byKey(const Key('pratinjau-tombol')), -200);
    expect(warnaPratinjauTombol(tester), const Color(0xFF0369A1));

    // Kembali ke Pengaturan: chip 'Terang' terpilih ikut biru
    // dalam jalan aplikasi yang sama, tanpa restart.
    await tester.pageBack();
    await tester.pumpAndSettle();
    final chip = tester.widget<Ink>(find.ancestor(of: find.text('Terang'), matching: find.byType(Ink)).first);
    expect((chip.decoration! as BoxDecoration).color, const Color(0xFF0369A1));

    // Tersimpan di perangkat.
    final prefs = await SharedPreferences.getInstance();
    final tersimpan = jsonDecode(prefs.getString('avoera.settings.v1')!) as Map<String, dynamic>;
    expect((tersimpan['warnaTema'] as Map)['terang']['accent'], 0xFF0369A1);
  });

  testWidgets('edit komponen lewat hex + slider; edit gelap tidak mengubah terang', (tester) async {
    await bukaPengaturan(tester);
    await bukaWarnaTema(tester);

    // Edit Warna Utama mode terang lewat isian hex.
    await gulirKe(tester, find.text('Warna Utama'));
    await tester.tap(find.text('Warna Utama'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '1D4ED8');
    await tester.pumpAndSettle();
    expect(AppColors.accent, const Color(0xFF1D4ED8));

    // Slider rona menggeser warna lagi.
    await tester.drag(find.byType(Slider).first, const Offset(80, 0));
    await tester.pumpAndSettle();
    expect(AppColors.accent, isNot(const Color(0xFF1D4ED8)));
    await tester.tap(find.text('Selesai'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 600));

    // Pindah edit ke mode gelap: aksen terang tidak berubah,
    // baris Warna Utama gelap masih Bawaan.
    final aksenTerang = AppColors.accent;
    await gulirKe(tester, find.text('Mode Gelap'), -200);
    await tester.tap(find.text('Mode Gelap'));
    await tester.pumpAndSettle();
    expect(AppColors.accent, aksenTerang);
    await gulirKe(tester, find.text('Warna Utama'));
    expect(find.text('Bawaan'), findsWidgets);
  });

  testWidgets('atur ulang kembali persis bawaan', (tester) async {
    final kopi = presetWarnaTema.firstWhere((p) => p.nama == 'Kopi').peta;
    await bukaPengaturan(
      tester,
      settings: jsonEncode({'onboarded': true, 'warnaTema': kopi}),
    );
    await bukaWarnaTema(tester);
    expect(AppColors.accent, const Color(0xFF7C4A2D));

    await gulirKe(tester, find.text('Atur Ulang ke Bawaan'));
    await tester.tap(find.text('Atur Ulang ke Bawaan'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Atur Ulang'));
    await tester.pumpAndSettle();
    expect(AppColors.accent, const Color(0xFF059669));
    expect(AppColors.bg, const Color(0xFFF7F7F5));
    await tester.pump(const Duration(seconds: 5)); // habiskan toast
  });

  testWidgets('peringatan kontras bila teks nyaris sewarna latar', (tester) async {
    await bukaPengaturan(
      tester,
      settings: jsonEncode({
        'onboarded': true,
        'warnaTema': {
          'terang': {'ink': 0xFFF7F7F5},
          'gelap': <String, int>{},
        },
      }),
    );
    await bukaWarnaTema(tester);
    await gulirKe(tester, find.textContaining('sulit dibaca'));
    expect(find.textContaining('sulit dibaca'), findsOneWidget);
  });
}
