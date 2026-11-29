// Tes v0.27.0 (diminta Adnan 2026-11-30: fitur pemasukan
// & pengeluaran dengan pengeluaran terbagi bahan baku
// (HPP) vs operasional): kelompok pengeluaran + terkaan
// data lama, model Pemasukan, hitungan laba rugi terbagi,
// blob sinkron membawa pemasukan, halaman Kas menampilkan
// angka contoh hitungan tangan, tambah pemasukan dari
// lembar, dan aplikasi penuh membuka halaman dari Laporan.
import 'dart:io';

import 'package:avoera_pos/data.dart';
import 'package:avoera_pos/main.dart';
import 'package:avoera_pos/screens/kas_screen.dart';
import 'package:avoera_pos/store.dart';
import 'package:avoera_pos/sync.dart';
import 'package:avoera_pos/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  final kini = DateTime.now();
  Ingredient bahan() => Ingredient(id: 'b1', name: 'Bubuk Kopi', stock: 100, unit: 'gram', minStock: 1, maxStock: 1000, costPerUnit: 100);
  TxRecord txJual() => TxRecord(id: 'A-1', total: 100000, method: 'Tunai', at: kini, items: 1, branchId: 'c1', status: 'Lunas');
  Pengeluaran keluarBahan() => Pengeluaran(id: 'pb1', tanggal: kini, kategori: 'Bahan Baku', keterangan: 'Beli susu di pasar', jumlah: 20000, branchId: 'c1', kelompok: 'bahan');
  Pengeluaran keluarOps() => Pengeluaran(id: 'po1', tanggal: kini, kategori: 'Sewa', keterangan: 'Sewa ruko', jumlah: 30000, branchId: 'c1', kelompok: 'operasional');
  Pemasukan masukLain() => Pemasukan(id: 'i1', tanggal: kini, keterangan: 'Modal awal', jumlah: 500000, branchId: 'c1');
  MutasiStok mutasiMasuk() => MutasiStok(ingredientId: 'b1', namaBahan: 'Bubuk Kopi', jenis: 'masuk', jumlah: 50, stokSesudah: 150, satuan: 'gram', waktu: kini);

  test('pengeluaran: kelompok pulang-pergi JSON + data lama diterka dari kategori', () {
    final b = Pengeluaran.fromJson(keluarBahan().toJson());
    expect(b.kelompok, 'bahan');
    final lamaBahan = Pengeluaran.fromJson({'id': 'x', 'tanggal': kini.toIso8601String(), 'kategori': 'Bahan Tambahan', 'jumlah': 1000});
    expect(lamaBahan.kelompok, 'bahan');
    final lamaOps = Pengeluaran.fromJson({'id': 'y', 'tanggal': kini.toIso8601String(), 'kategori': 'Sewa', 'jumlah': 1000});
    expect(lamaOps.kelompok, 'operasional');
    final p = Pemasukan.fromJson(masukLain().toJson());
    expect(p.jumlah, 500000);
    expect(p.keterangan, 'Modal awal');
  });

  test('hitungLabaRugi: biaya terbagi bahan vs operasional + pendapatan lain masuk laba', () {
    final h = hitungLabaRugi(
      transactions: [txJual()],
      menus: const [],
      ingredients: [bahan()],
      expenses: [keluarBahan(), keluarOps()],
      branchId: 'c1',
      dari: DateTime(kini.year, kini.month, 1),
      sampai: kini,
      pemasukan: [masukLain()],
    );
    expect(h.pendapatan, 100000);
    expect(h.biayaBahan, 20000);
    expect(h.biayaOperasional, 30000);
    expect(h.totalBiaya, 50000);
    expect(h.pendapatanLain, 500000);
    expect(h.labaBersih, 100000 + 500000 - 50000);
  });

  test('blob ekstra: pemasukan ikut pulang-pergi, gabungan, dan daftar dikenal', () {
    final awal = DataEkstra(pemasukan: [masukLain()]);
    final balik = DataEkstra.fromJson(awal.toJson());
    expect(balik.pemasukan.single.keterangan, 'Modal awal');
    final gab = gabungEkstra(lokal: awal, server: DataEkstra(), dikenal: const {}, strukKotor: false, draftKotor: false);
    expect(gab.pemasukan.length, 1);
    expect(dikenalEkstra(gab)['x:pemasukan'], {'i1'});
  });

  KasScreen layarKas({void Function(Pemasukan)? onTambah}) => KasScreen(
        transactions: [txJual()],
        expenses: [keluarBahan(), keluarOps()],
        pemasukan: [masukLain()],
        mutasi: [mutasiMasuk()],
        ingredients: [bahan()],
        branchId: 'c1',
        branchName: 'Cabang Uji',
        onAddExpense: (_) {},
        onEditExpense: (_) {},
        onDeleteExpense: (_) {},
        onAddPemasukan: onTambah ?? (_) {},
        onEditPemasukan: (_) {},
        onDeletePemasukan: (_) {},
      );

  Widget bungkus(Widget anak) => MaterialApp(theme: buildTheme(), home: anak);

  testWidgets('halaman kas: angka contoh tampil terbagi bahan vs operasional', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(bungkus(layarKas()));
    await tester.pumpAndSettle();
    // Masuk 100rb + 500rb = 600rb; keluar 5rb (barang masuk) + 20rb + 30rb = 55rb; selisih 545rb.
    expect(find.text('Rp545.000'), findsOneWidget);
    expect(find.text('Penjualan dari kasir'), findsOneWidget);
    expect(find.text('Modal awal'), findsOneWidget);
    expect(find.text('Pembelian bahan (Barang Masuk)'), findsOneWidget);
    expect(find.text('Pengeluaran Bahan Baku (HPP)'), findsOneWidget);
    expect(find.text('Pengeluaran Operasional'), findsOneWidget);
    expect(find.text('Beli susu di pasar'), findsOneWidget);
  });

  testWidgets('tambah pemasukan dari lembar tersimpan lewat callback', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    Pemasukan? tersimpan;
    await tester.pumpWidget(bungkus(layarKas(onTambah: (p) => tersimpan = p)));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Tambah Pemasukan'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Tambah Pemasukan'));
    await tester.pumpAndSettle();
    final kolom = find.descendant(of: find.byType(BottomSheet), matching: find.byType(TextField));
    await tester.enterText(kolom.first, '75000');
    await tester.pumpAndSettle();
    await tester.enterText(kolom.last, 'Jual kardus bekas');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan Pemasukan'));
    await tester.pumpAndSettle();
    expect(tersimpan?.jumlah, 75000);
    expect(tersimpan?.keterangan, 'Jual kardus bekas');
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('aplikasi penuh: halaman kas terbuka dari Laporan', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final s = AppSettings();
    s.onboarded = true;
    await LocalStore.saveSettings(s);
    await tester.pumpWidget(const KasirFnbApp());
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Laporan').last);
    await tester.pumpAndSettle();
    for (var i = 0; i < 12 && find.text('Pemasukan & Pengeluaran').evaluate().isEmpty; i++) {
      await tester.drag(find.byType(ListView).first, const Offset(0, -400));
      await tester.pump();
    }
    await tester.tap(find.text('Pemasukan & Pengeluaran'));
    await tester.pumpAndSettle();
    expect(find.byType(KasScreen), findsOneWidget);
    await tester.pump(const Duration(seconds: 30));
  });
}
