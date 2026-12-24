// Tes v0.62.2 (permintaan + laporan klien 23 Des):
// A. Reset Stok (stok nol, nama bahan tetap),
// B. hapus pengeluaran nempel + bisa dari Laba Rugi,
// C. HPP Laba Rugi meledak Rp8.797.675 (takaran Creamer
//    qty 5 satuanResep kg × Rp70.000 = Rp350.000/porsi).
import 'dart:io';

import 'package:avoera_pos/data.dart';
import 'package:avoera_pos/ikon.dart';
import 'package:avoera_pos/screens/laba_rugi_screen.dart';
import 'package:avoera_pos/screens/pengaturan_screen.dart' show PengaturanKasirScreen;
import 'package:avoera_pos/screens/reset_stok_screen.dart';
import 'package:avoera_pos/sync.dart';
import 'package:avoera_pos/theme.dart';
import 'package:avoera_pos/widgets.dart' show PrimaryButton;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Ingredient _bahan(String id, String nama, double stok, String unit, int harga, {String? satuanResep, double min = 1}) => Ingredient(
      id: id,
      name: nama,
      stock: stok,
      unit: unit,
      minStock: min,
      maxStock: 100,
      costPerUnit: harga,
      satuanResep: satuanResep,
    );

/// Bentuk data awan klien 22–23 Des: varian Small resep
/// 7 bahan, Creamer qty 5 satuanResep kg (maksudnya gram).
({MenuItem menu, List<Ingredient> bahan}) _dataKlien({bool creamerAda = true}) {
  final bahan = [
    _bahan('b463802041', 'Gelas Cup 12oz', 46, 'pcs', 0),
    _bahan('b972346715', 'Alpukat', 5.28, 'kg', 0, satuanResep: 'gram'),
    _bahan('b859674766', 'Gula', 2.956, 'kg', 20000, satuanResep: 'gram'),
    if (creamerAda) _bahan('b534507870', 'Creamer', 0, 'kg', 70000, satuanResep: 'kg'),
    _bahan('b902294597', 'Tutup Cup', 978, 'pcs', 250),
    _bahan('b827898879', 'Sedotan', 978, 'pcs', 30),
    _bahan('b330456291', 'Kantong Plastik', 328, 'pcs', 120),
  ];
  final menu = MenuItem(
    id: 'alpukat-original',
    name: 'Alpukat Original',
    category: 'Alpukat Series',
    price: 0,
    color: const Color(0xFF7CB342),
    icon: Ikon.local_drink,
    varian: [
      VarianMenu(id: 'v-small', nama: 'Small', harga: 12000, resep: [
        RecipeLine(ingredientId: 'b463802041', qty: 1),
        RecipeLine(ingredientId: 'b972346715', qty: 60),
        RecipeLine(ingredientId: 'b859674766', qty: 2),
        RecipeLine(ingredientId: 'b534507870', qty: 5),
        RecipeLine(ingredientId: 'b902294597', qty: 1),
        RecipeLine(ingredientId: 'b827898879', qty: 1),
        RecipeLine(ingredientId: 'b330456291', qty: 1),
      ]),
    ],
  );
  return (menu: menu, bahan: bahan);
}

List<TxRecord> _txKlien() => [
      TxRecord(
        id: 'A-1057',
        total: 24000,
        method: 'Tunai',
        at: DateTime(2026, 12, 22, 6, 23),
        items: 2,
        branchId: 'c1',
        lines: [TxLine(nama: 'Alpukat Original', keterangan: 'Small', qty: 2, total: 24000)],
      ),
      TxRecord(
        id: 'A-1058',
        total: 276000,
        method: 'Tunai',
        at: DateTime(2026, 12, 22, 6, 26),
        items: 23,
        branchId: 'c1',
        lines: [TxLine(nama: 'Alpukat Original', keterangan: 'Small', qty: 23, total: 276000)],
      ),
    ];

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

  group('C. HPP meledak (reproduksi angka klien)', () {
    test('25 porsi Small: HPP wajar, takaran janggal tidak ikut dihitung + disebut', () {
      final d = _dataKlien();
      final hasil = hitungLabaRugi(
        transactions: _txKlien(),
        menus: [d.menu],
        ingredients: d.bahan,
        expenses: const [],
        branchId: 'c1',
        dari: DateTime(2026, 12, 1),
        sampai: DateTime(2026, 12, 31),
      );
      expect(hasil.pendapatan, 300000);
      // Sebelum perbaikan: Rp8.797.675 (Creamer 5 kg/porsi).
      // Sesudah: gula 2g×20 + tutup 250 + sedotan 30 +
      // kantong 120 = Rp440/porsi × 25 = Rp11.000.
      expect(hasil.hpp, 11000);
      expect(hasil.barisTakaranJanggal, 2);
      expect(hasil.barisBahanHilang, 0);
    });

    test('bahan resep terhapus: disebut belum terhitung, bukan harga karangan', () {
      final d = _dataKlien(creamerAda: false);
      final hasil = hitungLabaRugi(
        transactions: _txKlien(),
        menus: [d.menu],
        ingredients: d.bahan,
        expenses: const [],
        branchId: 'c1',
        dari: DateTime(2026, 12, 1),
        sampai: DateTime(2026, 12, 31),
      );
      expect(hasil.hpp, 11000);
      expect(hasil.barisBahanHilang, 2);
      expect(hasil.barisTakaranJanggal, 0);
    });

    test('takaranResepJanggal: 5 kg/liter janggal, 60 gram dan 1 pcs tidak', () {
      expect(takaranResepJanggal(_bahan('x', 'Creamer', 0, 'kg', 70000, satuanResep: 'kg'), 5), isTrue);
      expect(takaranResepJanggal(_bahan('x', 'Alpukat', 0, 'kg', 0, satuanResep: 'gram'), 60), isFalse);
      expect(takaranResepJanggal(_bahan('x', 'Alpukat', 0, 'kg', 0, satuanResep: 'gram'), 1500), isTrue);
      expect(takaranResepJanggal(_bahan('x', 'Cup', 0, 'pcs', 750000), 1), isFalse);
      expect(takaranResepJanggal(_bahan('x', 'Susu', 0, 'liter', 20000, satuanResep: 'ml'), 200), isFalse);
    });
  });

  group('B. Hapus pengeluaran nempel', () {
    final grab = Pengeluaran(
      id: 'p1796381690724595',
      tanggal: DateTime(2026, 12, 4, 18, 54),
      kategori: 'Lainnya',
      keterangan: 'Grab Barang',
      jumlah: 100000,
      branchId: 'c1',
    );

    test('perangkat lama mengunggah ulang baris Grab Barang: penanda tetap menang', () {
      // A sudah menghapus: penanda expenses:<id> ada di
      // server, barisnya sudah dihapus. Perangkat lama B
      // sinkron belakangan dan mengunggah ulang barisnya
      // (cap lama/kosong) — sebelum perbaikan pengeluaran
      // bangkit lagi karena penanda hanya menang bila
      // baris server kosong.
      final hasil = gabungBarisEkstra(
        lokal: DataEkstra(),
        snapshot: DataEkstra(),
        dikenal: const {},
        kotor: const {},
        barisServer: [
          {'jenis': 'expenses', 'id': grab.id, 'data': grab.toJson()},
          {
            'jenis': jenisPenandaHapus,
            'id': 'expenses:${grab.id}',
            'data': {'diubahPada': DateTime.utc(2026, 12, 23, 9).toIso8601String()},
          },
        ],
        blobServer: {
          'expenses': [grab.toJson()],
        },
        strukKotor: false,
        draftKotor: false,
        sekarang: DateTime(2026, 12, 24, 9),
      );
      expect(hasil.gabungan.expenses, isEmpty);
      expect(hasil.hapusBaris, contains((jenis: 'expenses', id: grab.id)));
    });

    test('blob lama (tabel baris tak terjangkau): penanda pengaturan menyaring pengeluaran', () {
      final hasil = gabungEkstra(
        lokal: DataEkstra(),
        server: DataEkstra(expenses: [grab]),
        dikenal: const {},
        strukKotor: false,
        draftKotor: false,
        pengeluaranTerhapus: {grab.id},
      );
      expect(hasil.expenses, isEmpty);
    });

    test('round-trip penanda pengeluaranTerhapus di pengaturan', () {
      final s = AppSettings.fromJson(AppSettings(pengeluaranTerhapus: [grab.id]).toJson());
      expect(s.pengeluaranTerhapus, [grab.id]);
    });
  });

  group('A. Reset Stok', () {
    test('pratinjau: jumlah bahan, bahan berstok, total nilai', () {
      final bahan = [
        _bahan('a', 'Alpukat', 10, 'kg', 25000, satuanResep: 'gram'),
        _bahan('b', 'Gula', 2, 'kg', 20000, satuanResep: 'gram'),
        _bahan('c', 'Sedotan', 0, 'pcs', 30),
      ];
      final r = ringkasResetStok(bahan, const []);
      expect(r.jumlahBahan, 3);
      expect(r.bahanBerstok, 2);
      expect(r.totalNilai, 10 * 25000 + 2 * 20000);
      expect(r.daftar.map((i) => i.id), ['a', 'b']);
    });

    test('mutasi reset: stok nol, nama/satuan/harga/batas utuh, riwayat tercatat', () {
      final bahan = [
        _bahan('a', 'Alpukat', 10, 'kg', 25000, satuanResep: 'gram', min: 3),
        _bahan('b', 'Creamer', -7, 'kg', 70000, satuanResep: 'gram'),
        _bahan('c', 'Sedotan', 0, 'pcs', 30),
      ];
      final mutasi = mutasiResetStok(bahan, waktu: DateTime(2026, 12, 24, 10));
      expect(mutasi, hasLength(2)); // yang stoknya sudah 0 tidak dicatat
      expect(mutasi.first.jenis, 'reset-stok');
      expect(mutasi.first.jumlah, -10);
      expect(mutasi.first.stokSesudah, 0);
      expect(mutasi.first.catatan, contains('Reset stok'));
      expect(mutasi.last.jumlah, 7); // stok minus dinolkan ke atas
      // Bahan itu sendiri tidak diubah fungsi murni ini;
      // shell yang menolkan — nama/harga/batas tidak disentuh.
      expect(bahan.first.name, 'Alpukat');
      expect(bahan.first.costPerUnit, 25000);
      expect(bahan.first.minStock, 3);
    });

    test('dua perangkat: reset di A, B basi sinkron — stok tetap nol, tidak bangkit', () {
      final mutasiReset = MutasiStok(
        id: 'm-reset-1',
        ingredientId: 'a',
        namaBahan: 'Alpukat',
        jenis: 'reset-stok',
        jumlah: -10,
        stokSesudah: 0,
        satuan: 'kg',
        catatan: 'Reset stok — mulai dari awal',
        waktu: DateTime(2026, 12, 24, 10),
      );
      final masukLama = MutasiStok(
        id: 'm-masuk-1',
        ingredientId: 'a',
        namaBahan: 'Alpukat',
        jenis: 'masuk',
        jumlah: 10,
        stokSesudah: 10,
        satuan: 'kg',
        catatan: 'Barang masuk',
        waktu: DateTime(2026, 12, 20, 10),
      );
      // A sesudah reset: stok 0, kedua mutasi tercermin.
      final a = _bahan('a', 'Alpukat', 0, 'kg', 25000, satuanResep: 'gram')
        ..mutasiDiterapkan.addAll(['m-masuk-1', 'm-reset-1']);
      // B basi: stok masih 10, baru mutasi masuk tercermin.
      final b = _bahan('a', 'Alpukat', 10, 'kg', 25000, satuanResep: 'gram')..mutasiDiterapkan.add('m-masuk-1');
      final hasilB = gabungBahan(lokal: [b], server: [a], mutasi: [masukLama, mutasiReset]);
      expect(hasilB.single.stock, 0);
      final hasilA = gabungBahan(lokal: [a], server: [b], mutasi: [masukLama, mutasiReset]);
      expect(hasilA.single.stock, 0);
      expect(hasilA.single.name, 'Alpukat');
      expect(hasilA.single.costPerUnit, 25000);
    });
  });

  group('Layar', () {
    Future<void> pompa(WidgetTester tester, Widget anak) async {
      tester.view.physicalSize = const Size(900, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(theme: buildTheme(), home: anak));
      await tester.pump(const Duration(milliseconds: 400));
    }

    testWidgets('Reset Stok: pratinjau tampil, RESET salah tombol mati, benar jalan', (tester) async {
      var jalan = 0;
      await pompa(
        tester,
        ResetStokScreen(
          ingredients: [
            _bahan('a', 'Alpukat', 10, 'kg', 25000, satuanResep: 'gram'),
            _bahan('c', 'Sedotan', 0, 'pcs', 30),
          ],
          mutasi: const [],
          onReset: () => ++jalan,
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.textContaining('Alpukat'), findsWidgets);
      expect(find.textContaining('Rp250.000'), findsWidgets);
      final tombolReset = find.widgetWithText(PrimaryButton, 'Reset Stok');
      await tester.ensureVisible(tombolReset);
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.tap(tombolReset);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Reset Stok?'), findsOneWidget);
      expect(find.textContaining('Nama bahan'), findsWidgets);
      await tester.enterText(find.byType(TextField), 'RESETX');
      await tester.pump(const Duration(milliseconds: 250));
      final konfirmasiSalah = tester.widget<PrimaryButton>(find.widgetWithText(PrimaryButton, 'Reset Stok').last);
      expect(konfirmasiSalah.onPressed, isNull);
      expect(jalan, 0);
      await tester.enterText(find.byType(TextField), 'RESET');
      await tester.pump(const Duration(milliseconds: 250));
      await tester.tap(find.widgetWithText(PrimaryButton, 'Reset Stok').last);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(jalan, 1);
    });

    testWidgets('Kasir tidak melihat Reset Stok di pengaturannya', (tester) async {
      await pompa(
        tester,
        Scaffold(
          body: PengaturanKasirScreen(
            namaKasir: 'cano',
            namaTemaWarna: 'Bawaan',
            onOpenWarnaTema: () {},
            statusPrinter: 'Belum diatur',
            onOpenPrinter: () {},
            statusSesiKasir: 'Belum dibuka',
            onOpenSesiKasir: () {},
            onOpenCabang: () {},
            onGantiKasir: () {},
          ),
        ),
      );
      expect(find.text('Reset Stok'), findsNothing);
      expect(find.text('Zona Berbahaya'), findsNothing);
    });

    testWidgets('Laba Rugi: baris kategori pengeluaran bisa diketuk ke lembar edit/hapus', (tester) async {
      final grab = Pengeluaran(
        id: 'p1',
        tanggal: DateTime.now(),
        kategori: 'Lainnya',
        keterangan: 'Grab Barang',
        jumlah: 100000,
        branchId: 'c1',
      );
      Pengeluaran? terhapus;
      await pompa(
        tester,
        LabaRugiScreen(
          transactions: const [],
          menus: const [],
          ingredients: const [],
          expenses: [grab],
          branchId: 'c1',
          branchName: 'Cabang Waduk',
          onAddExpense: (_) {},
          onEditExpense: (_) {},
          onDeleteExpense: (e) => terhapus = e,
        ),
      );
      // Baris ringkasan kategori (yang dilingkari klien).
      await tester.tap(find.text('Lainnya').first);
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Edit Pengeluaran'), findsOneWidget);
      expect(find.textContaining('Hapus'), findsWidgets);
      await tester.ensureVisible(find.textContaining('Hapus').last);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.textContaining('Hapus').last);
      await tester.pump(const Duration(milliseconds: 600));
      // Dialog konfirmasi hapus.
      await tester.tap(find.textContaining('Hapus').last);
      await tester.pump(const Duration(milliseconds: 600));
      expect(terhapus?.id, 'p1');
    });
  });
}
