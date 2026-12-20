// Tes v0.60.0 (laporan klien pilot 20 Des 2026 di grup
// CUST APK KASIR): "di bagian jadikan varian sub tambah
// bahan per varian itu tdk bisa ter input.. klo sdh di
// input tdk ter save". Klien pertama kali membuat varian
// (26 menu belum ada yang bervarian), jadi jalur yang
// diuji: menu tanpa varian -> Jadikan Varian -> editor
// varian -> Tambah Bahan resep -> simpan varian -> simpan
// menu -> bahan per varian harus ada + masuk JSON menu.
import 'dart:io';

import 'package:avoera_pos/data.dart';
import 'package:avoera_pos/ikon.dart';
import 'package:avoera_pos/screens/kelola_menu_screen.dart';
import 'package:avoera_pos/theme.dart';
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

  Ingredient bahan(String id, String nama, String unit) =>
      Ingredient(id: id, name: nama, stock: 1000, unit: unit, minStock: 0, maxStock: 5000, costPerUnit: 50);

  final semuaBahan = [
    bahan('alpukat', 'Alpukat', 'gram'),
    bahan('gula', 'Gula', 'gram'),
    bahan('susu', 'Susu', 'ml'),
  ];

  MenuItem menuPolos() => MenuItem(
        id: 'jus',
        name: 'Jus Alpukat',
        category: 'Minuman',
        price: 15000,
        color: Colors.green,
        icon: Ikon.coffee,
      );

  Future<void> pompa(WidgetTester tester, [int ms = 400]) async {
    await tester.pump(Duration(milliseconds: ms));
    await tester.pump(Duration(milliseconds: ms));
  }

  Future<void> ketukTeks(WidgetTester tester, String teks) async {
    final f = find.text(teks);
    expect(f, findsWidgets, reason: 'teks "$teks" harus tampil');
    await tester.ensureVisible(f.last);
    await pompa(tester, 250);
    await tester.tap(f.last);
    await pompa(tester);
  }

  Future<void> bukaEditorMenu(WidgetTester tester, MenuItem menu, {ValueChanged<MenuItem>? onChanged}) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: Scaffold(
        body: Builder(
          builder: (ctx) => Center(
            child: ElevatedButton(
              onPressed: () => showMenuEditor(
                ctx,
                initial: menu,
                onAdd: (_) {},
                onChanged: onChanged ?? (_) {},
                onDelete: (_) {},
                ingredients: semuaBahan,
                allMenus: [menu],
                kategoriList: const ['Minuman'],
              ),
              child: const Text('Pemicu'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('Pemicu'));
    await pompa(tester, 500);
    expect(find.text('Ubah Menu'), findsOneWidget);
  }

  /// Di editor varian: Tambah Bahan -> pilih [namaBahan] ->
  /// isi takaran [qty] -> Pakai.
  Future<void> tambahBahanVarian(WidgetTester tester, String namaBahan, String qty) async {
    await ketukTeks(tester, 'Tambah Bahan');
    expect(find.text('Pilih Bahan'), findsOneWidget, reason: 'dialog Pilih Bahan harus muncul');
    await tester.tap(find.text(namaBahan).last);
    await pompa(tester);
    // Dialog takaran.
    final kolom = find.byType(TextField).last;
    await tester.enterText(kolom, qty);
    await pompa(tester, 200);
    await tester.tap(find.text('Pakai'));
    await pompa(tester);
  }

  testWidgets('Jadikan Varian -> tambah bahan per varian -> simpan -> bahan tersimpan + masuk JSON', (tester) async {
    final menu = menuPolos();
    var berubah = 0;
    await bukaEditorMenu(tester, menu, onChanged: (_) => berubah++);

    await ketukTeks(tester, 'Jadikan Varian');
    expect(find.text('Ubah Varian'), findsOneWidget, reason: 'editor varian pertama harus langsung terbuka');

    await tambahBahanVarian(tester, 'Alpukat', '100');
    expect(find.text('Alpukat'), findsWidgets, reason: 'baris bahan Alpukat harus tampil di editor varian sesudah diinput');

    await ketukTeks(tester, 'Simpan Perubahan'); // simpan varian
    expect(find.text('Ubah Menu'), findsOneWidget, reason: 'kembali ke editor menu');

    await ketukTeks(tester, 'Simpan Perubahan'); // simpan menu
    await pompa(tester, 600);

    expect(berubah, 1, reason: 'onChanged terpanggil sekali');
    expect(menu.varian.length, 1);
    expect(menu.varian.single.nama, 'Sedang');
    expect(menu.varian.single.resep.length, 1, reason: 'resep varian harus berisi bahan yang diinput');
    expect(menu.varian.single.resep.single.ingredientId, 'alpukat');
    expect(menu.varian.single.resep.single.qty, 100);

    final j = menu.toJson();
    final varianJson = (j['varian'] as List).single as Map<String, dynamic>;
    final resepJson = varianJson['resep'] as List;
    expect(resepJson.length, 1, reason: 'JSON menu (yang tersinkron) memuat resep varian');
    expect((resepJson.single as Map)['ingredientId'], 'alpukat');
  });

  // Skenario perangkat asli: editor dibuka, sinkron berkala
  // (45 detik) mendarat selagi editor terbuka dan MENGGANTI
  // daftar menu shell dengan objek segar dari gabungan
  // server. Editor masih memegang objek lama. Simpan harus
  // tetap mendarat di daftar yang hidup — bukan mengubah
  // objek yatim lalu hilang diam-diam.
  testWidgets('sinkron mengganti objek menu selagi editor terbuka -> simpan varian tetap tersimpan di daftar hidup', (tester) async {
    final menu = menuPolos();
    final daftarHidup = <MenuItem>[menu];
    // Yang "tersimpan lokal" shell = isi daftar hidup saat
    // onChanged dipanggil (persis LocalStore.saveMenus).
    List<Map<String, dynamic>> tersimpan = [];
    await bukaEditorMenu(tester, menu, onChanged: (hasil) {
      // Persis shell sesudah perbaikan: hasil edit diganti
      // ke daftar hidup berdasarkan id, baru disimpan.
      final i = daftarHidup.indexWhere((m) => m.id == hasil.id);
      if (i >= 0) {
        daftarHidup[i] = hasil;
      } else {
        daftarHidup.add(hasil);
      }
      tersimpan = [for (final m in daftarHidup) m.toJson()];
    });

    await ketukTeks(tester, 'Jadikan Varian');
    await tambahBahanVarian(tester, 'Alpukat', '100');

    // Sinkron mendarat: daftar hidup diganti objek segar
    // salinan server (belum ada varian).
    daftarHidup[0] = MenuItem.fromJson(menuPolos().toJson());

    await ketukTeks(tester, 'Simpan Perubahan'); // simpan varian
    await ketukTeks(tester, 'Simpan Perubahan'); // simpan menu
    await pompa(tester, 600);

    expect(tersimpan.length, 1);
    final varianJson = tersimpan.single['varian'] as List;
    expect(varianJson.length, 1, reason: 'varian yang baru dibuat harus ikut tersimpan walau sinkron mengganti objek menu');
    final resepJson = (varianJson.single as Map)['resep'] as List;
    expect(resepJson.length, 1, reason: 'bahan per varian harus ikut tersimpan');
    expect((resepJson.single as Map)['ingredientId'], 'alpukat');
    expect((resepJson.single as Map)['qty'], 100);
  });

  testWidgets('varian kedua resep beda + ubah takaran + hapus bahan + buka lagi editor', (tester) async {
    final menu = menuPolos();
    await bukaEditorMenu(tester, menu);

    // Varian pertama lewat Jadikan Varian + bahan.
    await ketukTeks(tester, 'Jadikan Varian');
    await tambahBahanVarian(tester, 'Alpukat', '100');
    await ketukTeks(tester, 'Simpan Perubahan');

    // Varian kedua.
    await ketukTeks(tester, 'Tambah Varian');
    expect(find.text('Tambah Varian'), findsWidgets);
    // Kolom editor varian = 6 kolom terakhir (lembar menu di
    // bawahnya juga punya kolom): nama, harga, ojol,
    // kemasan DI, kemasan TA, waste.
    final jumlahKolom = find.byType(TextField).evaluate().length;
    await tester.enterText(find.byType(TextField).at(jumlahKolom - 6), 'Besar');
    await pompa(tester, 200);
    await tester.enterText(find.byType(TextField).at(jumlahKolom - 5), '25000');
    await pompa(tester, 200);
    await tambahBahanVarian(tester, 'Alpukat', '200');
    await tambahBahanVarian(tester, 'Susu', '50');
    await ketukTeks(tester, 'Simpan Varian');

    // Ubah varian pertama: takaran Alpukat 100 -> 120,
    // tambah Gula lalu hapus lagi.
    await tester.drag(find.byType(SingleChildScrollView).last, const Offset(0, -350));
    await pompa(tester, 300);
    await tester.tap(find.byTooltip('Ubah varian').first);
    await pompa(tester);
    expect(find.text('Ubah Varian'), findsOneWidget);
    await tester.ensureVisible(find.text('100 gram'));
    await pompa(tester, 250);
    await tester.tap(find.text('100 gram'));
    await pompa(tester);
    await tester.enterText(find.byType(TextField).last, '120');
    await pompa(tester, 200);
    await tester.tap(find.text('Pakai'));
    await pompa(tester);
    await tambahBahanVarian(tester, 'Gula', '10');
    expect(find.text('Gula'), findsWidgets);
    await tester.ensureVisible(find.byTooltip('Hapus dari resep').last);
    await pompa(tester, 250);
    await tester.tap(find.byTooltip('Hapus dari resep').last);
    await pompa(tester);
    await ketukTeks(tester, 'Simpan Perubahan'); // simpan varian
    await ketukTeks(tester, 'Simpan Perubahan'); // simpan menu
    await pompa(tester, 600);

    expect(menu.varian.length, 2);
    final sedang = menu.varian.firstWhere((v) => v.nama == 'Sedang');
    final besar = menu.varian.firstWhere((v) => v.nama == 'Besar');
    expect(sedang.resep.length, 1, reason: 'Gula yang dihapus tidak ikut tersimpan');
    expect(sedang.resep.single.qty, 120, reason: 'takaran hasil ubah tersimpan');
    expect(besar.harga, 25000);
    expect(besar.resep.length, 2);
    expect(besar.resep.firstWhere((r) => r.ingredientId == 'alpukat').qty, 200);
    expect(besar.resep.firstWhere((r) => r.ingredientId == 'susu').qty, 50);

    // Buka lagi editor: bahan per varian tampil.
    await tester.tap(find.text('Pemicu'));
    await pompa(tester, 500);
    await tester.drag(find.byType(SingleChildScrollView).last, const Offset(0, -350));
    await pompa(tester, 300);
    await tester.tap(find.byTooltip('Ubah varian').last);
    await pompa(tester);
    expect(find.text('Ubah Varian'), findsOneWidget);
    await tester.ensureVisible(find.text('200 gram'));
    await pompa(tester, 250);
    expect(find.text('200 gram'), findsOneWidget);
    expect(find.text('50 ml'), findsOneWidget);
  });

  testWidgets('editor varian kotor ditutup X -> peringatan buang perubahan, bahan tidak hilang diam-diam', (tester) async {
    final menu = menuPolos();
    await bukaEditorMenu(tester, menu);
    await ketukTeks(tester, 'Jadikan Varian');
    await tambahBahanVarian(tester, 'Alpukat', '100');

    // Ketuk X editor varian (ikon tutup pertama yang tampil
    // di lembar teratas).
    await tester.tap(find.byTooltip('Tutup').last);
    await pompa(tester);
    // Peringatan buang perubahan harus muncul; batalkan.
    expect(find.text('Perubahan belum disimpan'), findsOneWidget, reason: 'menutup editor varian kotor wajib memperingatkan');
    await tester.tap(find.text('Tetap Mengisi'));
    await pompa(tester);
    expect(find.text('Ubah Varian'), findsOneWidget, reason: 'batal buang = tetap di editor varian');
    expect(find.text('Alpukat'), findsWidgets, reason: 'bahan yang diinput masih ada');
  });

  test('menu lama tanpa varian tetap terbaca', () {
    final j = menuPolos().toJson()..remove('varian');
    final balik = MenuItem.fromJson(j);
    expect(balik.varian, isEmpty);
    expect(balik.name, 'Jus Alpukat');
  });
}
