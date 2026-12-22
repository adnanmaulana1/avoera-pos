// Tes v0.62.0 (enam laporan klien pilot pagi 22 Des 2026):
// format rupiah laporan, nilai pembelian, pengeluaran tidak
// bisa terhapus, HPP laba rugi varian, barang masuk hilang
// antar perangkat, angka stok rapi, laporan per kategori +
// per faktur.
import 'dart:io';

import 'package:avoera_pos/data.dart';
import 'package:avoera_pos/ikon.dart';
import 'package:avoera_pos/screens/gudang_screen.dart';
import 'package:avoera_pos/screens/laporan_penjualan_detail_screen.dart';
import 'package:avoera_pos/screens/pembelian_screen.dart';
import 'package:avoera_pos/sync.dart';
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

  group('Reproduksi angka bukti awan', () {
    test('Nilai pembelian Cup: 500×750.000 dan 300×650.000, tanpa faktor 10', () {
      final bahan = [
        Ingredient(id: 'cup22', name: 'Cup 22 Oz', stock: 500, unit: 'pcs', minStock: 0, maxStock: 1000, costPerUnit: 750000),
        Ingredient(id: 'cup16', name: 'Cup 16 Oz', stock: 300, unit: 'pcs', minStock: 0, maxStock: 1000, costPerUnit: 650000),
      ];
      final mutasi = [
        MutasiStok(id: 'm1', ingredientId: 'cup22', namaBahan: 'Cup 22 Oz', jenis: 'masuk', jumlah: 500, stokSesudah: 500, satuan: 'pcs', waktu: DateTime(2026, 12, 8, 10)),
        MutasiStok(id: 'm2', ingredientId: 'cup16', namaBahan: 'Cup 16 Oz', jenis: 'masuk', jumlah: 300, stokSesudah: 300, satuan: 'pcs', waktu: DateTime(2026, 12, 8, 10)),
      ];
      final hasil = ringkasPembelian(mutasi, bahan, dari: DateTime(2026, 12, 1), sampai: DateTime(2026, 12, 31));
      expect(hasil.entri.map((e) => e.$2), containsAll([375000000, 195000000]));
      expect(hasil.totalNilai, 570000000);
    });

    test('HPP laba rugi: transaksi varian Small beresep terhitung, bukan Rp0', () {
      final bahan = [
        Ingredient(id: 'gelas', name: 'Gelas Cup 12oz', stock: 100, unit: 'pcs', minStock: 0, maxStock: 500, costPerUnit: 0),
        Ingredient(id: 'alpukat', name: 'Alpukat', stock: 10, unit: 'kg', minStock: 0, maxStock: 50, costPerUnit: 0, satuanResep: 'gram'),
        Ingredient(id: 'gula', name: 'Gula', stock: 10, unit: 'kg', minStock: 0, maxStock: 50, costPerUnit: 20000, satuanResep: 'gram'),
        Ingredient(id: 'creamer', name: 'Creamer', stock: 10, unit: 'kg', minStock: 0, maxStock: 50, costPerUnit: 70000, satuanResep: 'gram'),
        Ingredient(id: 'tutup', name: 'Tutup Cup', stock: 100, unit: 'pcs', minStock: 0, maxStock: 500, costPerUnit: 250),
        Ingredient(id: 'sedotan', name: 'Sedotan', stock: 100, unit: 'pcs', minStock: 0, maxStock: 500, costPerUnit: 30),
        Ingredient(id: 'kantong', name: 'Kantong', stock: 100, unit: 'pcs', minStock: 0, maxStock: 500, costPerUnit: 120),
      ];
      final menu = MenuItem(
        id: 'alpukat-original',
        name: 'Alpukat Original',
        category: 'Alpukat Series',
        price: 0,
        color: Colors.green,
        icon: Ikon.coffee,
        varian: [
          VarianMenu(id: 'small', nama: 'Small', harga: 12000, resep: [
            RecipeLine(ingredientId: 'gelas', qty: 1),
            RecipeLine(ingredientId: 'alpukat', qty: 100),
            RecipeLine(ingredientId: 'gula', qty: 2),
            RecipeLine(ingredientId: 'creamer', qty: 5),
            RecipeLine(ingredientId: 'tutup', qty: 1),
            RecipeLine(ingredientId: 'sedotan', qty: 1),
            RecipeLine(ingredientId: 'kantong', qty: 1),
          ]),
          VarianMenu(id: 'medium', nama: 'Medium', harga: 15000),
          VarianMenu(id: 'large', nama: 'Large', harga: 18000),
        ],
      );
      TxRecord tx(String uuid, int qty, int total, DateTime at) => TxRecord(
            id: 'A-$uuid',
            uuid: uuid,
            total: total,
            method: 'Tunai',
            at: at,
            items: qty,
            lines: [TxLine(nama: 'Alpukat Original', keterangan: 'Small', qty: qty, total: total)],
          );
      final hasil = hitungLabaRugi(
        transactions: [tx('u1', 2, 24000, DateTime(2026, 12, 22, 6, 23)), tx('u2', 23, 276000, DateTime(2026, 12, 22, 6, 26))],
        menus: [menu],
        ingredients: bahan,
        expenses: [Pengeluaran(id: 'grab', tanggal: DateTime(2026, 12, 4), kategori: 'Lainnya', keterangan: 'Grab Barang', jumlah: 100000)],
        branchId: '',
        dari: DateTime(2026, 12, 1),
        sampai: DateTime(2026, 12, 31),
      );
      // Per porsi: gula 2 gram×Rp20.000/kg=40, creamer 5
      // gram×Rp70.000/kg=350, tutup 250 + sedotan 30 +
      // kantong 120 = 790. 25 porsi = 19.750.
      expect(hasil.pendapatan, 300000);
      expect(hasil.hpp, 19750);
      expect(hasil.barisTakDikenal, 0);
    });

    test('Angka stok rapi: tanpa ekor float, maks 3 desimal', () {
      expect(stockText(5.279999999999999), '5,28');
      expect(stockText(2.956), '2,956');
      expect(stockText(10), '10');
      expect(stockText(0.0004), '0');
    });

    test('Hapus pengeluaran dikenal tapi tanpa potret tidak bangkit', () {
      final grab = Pengeluaran(id: 'grab', tanggal: DateTime(2026, 12, 4), kategori: 'Lainnya', keterangan: 'Grab Barang', jumlah: 100000);
      final hasil = gabungBarisEkstra(
        lokal: DataEkstra(),
        snapshot: DataEkstra(),
        dikenal: {'x:expenses': {'grab'}},
        kotor: const {},
        barisServer: [
          {'jenis': 'expenses', 'id': 'grab', 'data': grab.toJson()},
        ],
        blobServer: null,
        strukKotor: false,
        draftKotor: false,
        sekarang: DateTime(2026, 12, 22, 9, 12),
      );
      expect(hasil.gabungan.expenses, isEmpty);
      expect(hasil.hapusBaris, contains((jenis: 'expenses', id: 'grab')));
      expect(hasil.upsert.any((u) => u['jenis'] == jenisPenandaHapus && u['id'] == 'expenses:grab'), isTrue);
    });
  });

  group('Gabungan stok delta antar perangkat', () {
    Ingredient alpukat(double stok, {List<String> diterapkan = const [], int harga = 0, DateTime? diubah}) => Ingredient(
          id: 'alpukat',
          name: 'Alpukat',
          stock: stok,
          unit: 'kg',
          minStock: 3,
          maxStock: 50,
          costPerUnit: harga,
          satuanResep: 'gram',
          mutasiDiterapkan: [...diterapkan],
          diubahPada: diubah,
        );
    MutasiStok masuk(String id, double jumlah, double sesudah, DateTime waktu, {String catatan = 'Barang masuk'}) => MutasiStok(
          id: id,
          ingredientId: 'alpukat',
          namaBahan: 'Alpukat',
          jenis: 'masuk',
          jumlah: jumlah,
          stokSesudah: sesudah,
          satuan: 'kg',
          catatan: catatan,
          waktu: waktu,
        );

    test('Skenario bukti awan: +9 lalu +1 dari stok basi hasil 15,28 bukan 6,28', () {
      final m9 = masuk('m9', 9, 14.28, DateTime(2026, 12, 22, 10, 37));
      final m1 = masuk('m1', 1, 6.28, DateTime(2026, 12, 22, 10, 38));
      // A: stok 14,28 sudah mencerminkan +9. B: stok basi
      // 5,28 +1 = 6,28 hanya mencerminkan +1.
      final hasil = gabungBahan(
        lokal: [alpukat(6.28, diterapkan: ['m1'])],
        server: [alpukat(14.28, diterapkan: ['m9'])],
        mutasi: [m1, m9],
      );
      expect(hasil.single.stock, closeTo(15.28, 0.000001));
      expect(hasil.single.mutasiDiterapkan, containsAll(['m9', 'm1']));

      // Arah sebaliknya simetris.
      final balik = gabungBahan(
        lokal: [alpukat(14.28, diterapkan: ['m9'])],
        server: [alpukat(6.28, diterapkan: ['m1'])],
        mutasi: [m9, m1],
      );
      expect(balik.single.stock, closeTo(15.28, 0.000001));

      // Sinkron ulang tidak menerapkan delta dua kali.
      final ulang = gabungBahan(lokal: hasil, server: hasil, mutasi: [m9, m1]);
      expect(ulang.single.stock, closeTo(15.28, 0.000001));
    });

    test('Dua-duanya data lama rantai patah: stok dibangun ulang, +9 pulih', () {
      final m9 = masuk('m9', 9, 14.28, DateTime(2026, 12, 22, 10, 37));
      final m1 = masuk('m1', 1, 6.28, DateTime(2026, 12, 22, 10, 38));
      final hasil = gabungBahan(
        lokal: [alpukat(6.28)],
        server: [alpukat(6.28)],
        mutasi: [m9, m1],
      );
      expect(hasil.single.stock, closeTo(15.28, 0.000001));
      expect(hasil.single.mutasiDiterapkan, containsAll(['m9', 'm1']));
    });

    test('Barang masuk dobel persis +7 dua kali tidak menggandakan stok', () {
      final a = masuk('m7a', 7, 13, DateTime(2026, 12, 20, 17, 20, 0));
      final b = masuk('m7b', 7, 13, DateTime(2026, 12, 20, 17, 20, 30));
      final hasil = gabungBahan(
        lokal: [alpukat(13, diterapkan: ['m7a'])],
        server: [alpukat(13, diterapkan: ['m7b'])],
        mutasi: [a, b],
      );
      expect(hasil.single.stock, closeTo(13, 0.000001));
    });

    test('Jual + opname bersamaan dua perangkat dua-duanya nempel; kolom cap terbaru menang', () {
      final jual = MutasiStok(
        id: 'jual1',
        ingredientId: 'alpukat',
        namaBahan: 'Alpukat',
        jenis: 'jual',
        jumlah: -2,
        stokSesudah: 8,
        satuan: 'kg',
        catatan: 'Terpotong penjualan',
        waktu: DateTime(2026, 12, 22, 11),
      );
      final opname = MutasiStok(
        id: 'op1',
        ingredientId: 'alpukat',
        namaBahan: 'Alpukat',
        jenis: 'opname',
        jumlah: 3,
        stokSesudah: 13,
        satuan: 'kg',
        catatan: 'Opname stok',
        waktu: DateTime(2026, 12, 22, 11, 1),
      );
      final hasil = gabungBahan(
        lokal: [alpukat(8, diterapkan: ['jual1'], harga: 10000, diubah: DateTime(2026, 12, 22, 10))],
        server: [alpukat(13, diterapkan: ['op1'], harga: 12000, diubah: DateTime(2026, 12, 22, 12))],
        mutasi: [jual, opname],
      );
      expect(hasil.single.stock, closeTo(11, 0.000001));
      expect(hasil.single.costPerUnit, 12000);
    });

    test('Bahan berpenanda hapus dibuang dari dua sumber; bahan baru satu sisi utuh', () {
      final hasil = gabungBahan(
        lokal: [alpukat(5)],
        server: [alpukat(9), Ingredient(id: 'gula', name: 'Gula', stock: 2, unit: 'kg', minStock: 0, maxStock: 10)],
        mutasi: const [],
        terhapus: {'alpukat'},
      );
      expect(hasil.map((i) => i.id), ['gula']);
    });

    test('Bahan ditambah lagi sesudah dihapus hidup lagi; salinan basi tetap dibuang', () {
      final waktuHapus = {'alpukat': DateTime(2026, 12, 22, 10)};
      final hidup = gabungBahan(
        lokal: [alpukat(2, diterapkan: const [], diubah: DateTime(2026, 12, 22, 11))],
        server: const [],
        mutasi: const [],
        terhapus: {'alpukat'},
        waktuHapus: waktuHapus,
      );
      expect(hidup.map((i) => i.id), ['alpukat']);
      final basi = gabungBahan(
        lokal: [alpukat(2)],
        server: const [],
        mutasi: const [],
        terhapus: {'alpukat'},
        waktuHapus: waktuHapus,
      );
      expect(basi, isEmpty);
    });

    test('JSON bahan lama tanpa field baru terbaca; round-trip field baru', () {
      final lama = Ingredient.fromJson({'id': 'x', 'name': 'X', 'stock': 1, 'unit': 'kg', 'minStock': 0, 'maxStock': 5});
      expect(lama.mutasiDiterapkan, isEmpty);
      expect(lama.diubahPada, isNull);
      final baru = alpukat(3, diterapkan: ['m1'], diubah: DateTime.utc(2026, 12, 22, 10));
      final baca = Ingredient.fromJson(baru.toJson());
      expect(baca.mutasiDiterapkan, ['m1']);
      expect(baca.diubahPada, DateTime.utc(2026, 12, 22, 10));
    });
  });

  group('Harga beli total + peringatan janggal', () {
    test('Total pak dibagi jumlah; lonjakan terdeteksi', () {
      expect(hargaPerSatuanDariTotal(750000, 500), 1500);
      expect(hargaPerSatuanDariTotal(750000, 0), 0);
      expect(hargaSatuanJanggal(baru: 750000, lama: 1500, unit: 'pcs'), isTrue);
      expect(hargaSatuanJanggal(baru: 750000, lama: 0, unit: 'pcs'), isTrue);
      expect(hargaSatuanJanggal(baru: 1600, lama: 1500, unit: 'pcs'), isFalse);
      expect(hargaSatuanJanggal(baru: 70000, lama: 0, unit: 'kg'), isFalse);
    });
  });

  group('Laporan per kategori + per faktur', () {
    MenuItem menu(String id, String nama, String kategori, {List<VarianMenu> varian = const [], int harga = 10000}) => MenuItem(
          id: id,
          name: nama,
          category: kategori,
          price: harga,
          color: Colors.green,
          icon: Ikon.coffee,
          varian: varian,
        );
    TxRecord tx(String uuid, DateTime at, int total, List<TxLine> lines, {String status = 'Lunas', String kasir = 'cano'}) => TxRecord(
          id: 'A-$uuid',
          uuid: uuid,
          total: total,
          method: 'Tunai',
          at: at,
          items: lines.fold(0, (a, l) => a + l.qty),
          status: status,
          lines: lines,
          namaKasir: kasir,
        );

    test('Subtotal kategori + total benar, varian terpisah, Batal tidak ikut', () {
      final menus = [
        menu('alp', 'Alpukat Original', 'Alpukat Series', varian: [
          VarianMenu(id: 's', nama: 'Small', harga: 12000),
          VarianMenu(id: 'm', nama: 'Medium', harga: 18000),
        ]),
        menu('milo', 'Milo Drink', 'Avorea Drink', varian: [VarianMenu(id: 'mm', nama: 'Medium', harga: 14000)]),
      ];
      final hasil = ringkasPenjualanPerKategori(
        transactions: [
          tx('u1', DateTime(2026, 12, 21, 10), 48000, [TxLine(nama: 'Alpukat Original', keterangan: 'Small', qty: 4, total: 48000)]),
          tx('u2', DateTime(2026, 12, 21, 11), 36000, [TxLine(nama: 'Alpukat Original', keterangan: 'Medium', qty: 2, total: 36000)]),
          tx('u3', DateTime(2026, 12, 21, 12), 14000, [TxLine(nama: 'Milo Drink', keterangan: 'Medium', qty: 1, total: 14000)]),
          tx('u4', DateTime(2026, 12, 21, 13), 12000, [TxLine(nama: 'Alpukat Original', keterangan: 'Small', qty: 1, total: 12000)], status: 'Batal'),
          tx('u5', DateTime(2026, 11, 21, 13), 99000, [TxLine(nama: 'Milo Drink', keterangan: 'Medium', qty: 9, total: 99000)]),
        ],
        menus: menus,
        branchId: '',
        dari: DateTime(2026, 12, 21),
        sampai: DateTime(2026, 12, 21),
      );
      expect(hasil.kelompok.map((k) => k.kategori), ['Alpukat Series', 'Avorea Drink']);
      expect(hasil.kelompok.first.baris.map((b) => (b.label, b.terjual, b.total)), [
        ('Alpukat Original Small', 4, 48000),
        ('Alpukat Original Medium', 2, 36000),
      ]);
      expect(hasil.kelompok.first.subtotal, 84000);
      expect(hasil.kelompok.last.subtotal, 14000);
      expect(hasil.totalPenjualan, 98000);
      expect(hasil.totalTerjual, 7);
    });

    test('Per faktur urut waktu, total lunas benar', () {
      final hasil = daftarFakturPenjualan(
        transactions: [
          tx('u2', DateTime(2026, 12, 22, 6, 26), 276000, [TxLine(nama: 'Alpukat Original', keterangan: 'Small', qty: 23, total: 276000)]),
          tx('u1', DateTime(2026, 12, 22, 6, 23), 24000, [TxLine(nama: 'Alpukat Original', keterangan: 'Small', qty: 2, total: 24000)]),
          tx('u3', DateTime(2026, 12, 22, 7), 12000, [TxLine(nama: 'Alpukat Original', keterangan: 'Small', qty: 1, total: 12000)], status: 'Batal'),
        ],
        branchId: '',
        dari: DateTime(2026, 12, 22),
        sampai: DateTime(2026, 12, 22),
      );
      expect(hasil.daftar.map((t) => t.uuid), ['u1', 'u2', 'u3']);
      expect(hasil.totalLunas, 300000);
      expect(hasil.jumlahLunas, 2);
    });
  });

  group('Layar v0.62.0', () {
    Future<void> pompa(WidgetTester tester, [int ms = 400]) async {
      await tester.pump(Duration(milliseconds: ms));
      await tester.pump(Duration(milliseconds: ms));
    }

    testWidgets('Ekspor Pembelian: nilai format rupiah, bukan angka mentah', (tester) async {
      tester.view.physicalSize = const Size(900, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final now = DateTime.now();
      await tester.pumpWidget(MaterialApp(
        theme: buildTheme(),
        home: PembelianScreen(
          ingredients: [
            Ingredient(id: 'cup22', name: 'Cup 22 Oz', stock: 500, unit: 'pcs', minStock: 0, maxStock: 1000, costPerUnit: 750000),
          ],
          mutasi: [
            MutasiStok(id: 'm1', ingredientId: 'cup22', namaBahan: 'Cup 22 Oz', jenis: 'masuk', jumlah: 500, stokSesudah: 500, satuan: 'pcs', waktu: DateTime(now.year, now.month, 8, 10)),
          ],
        ),
      ));
      await pompa(tester);
      await tester.tap(find.byIcon(Ikon.share_outlined));
      await pompa(tester);
      expect(find.text('Rp375.000.000'), findsWidgets);
      expect(find.text('375000000'), findsNothing);
    });

    testWidgets('Laporan per kategori: kepala usaha + subtotal + total rupiah', (tester) async {
      tester.view.physicalSize = const Size(900, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final now = DateTime.now();
      await tester.pumpWidget(MaterialApp(
        theme: buildTheme(),
        home: LaporanPerKategoriScreen(
          transactions: [
            TxRecord(
              id: 'A-1',
              uuid: 'u1',
              total: 48000,
              method: 'Tunai',
              at: DateTime(now.year, now.month, 10, 10),
              items: 4,
              lines: [TxLine(nama: 'Alpukat Original', keterangan: 'Small', qty: 4, total: 48000)],
            ),
          ],
          menus: [
            MenuItem(
              id: 'alp',
              name: 'Alpukat Original',
              category: 'Alpukat Series',
              price: 0,
              color: Colors.green,
              icon: Ikon.coffee,
              varian: [VarianMenu(id: 's', nama: 'Small', harga: 12000)],
            ),
          ],
          branchId: '',
          namaUsaha: 'Avorea Maestro Alpukat Kocok',
          alamatUsaha: 'Kuliner Waduk Borong Raya, Makassar',
          teleponUsaha: '082197197707',
        ),
      ));
      await pompa(tester);
      expect(find.text('Avorea Maestro Alpukat Kocok'), findsOneWidget);
      expect(find.text('Alpukat Original Small'), findsOneWidget);
      expect(find.text('Subtotal Alpukat Series'), findsOneWidget);
      expect(find.text('Rp48.000'), findsWidgets);
    });

    testWidgets('Barang Masuk total harga beli: 750.000 untuk 500 cup jadi Rp1.500/pcs', (tester) async {
      tester.view.physicalSize = const Size(900, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final cup = Ingredient(id: 'cup', name: 'Cup 22 Oz', stock: 0, unit: 'pcs', minStock: 0, maxStock: 1000);
      int? hargaTersimpan;
      double? qtyTersimpan;
      await tester.pumpWidget(MaterialApp(
        theme: buildTheme(),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => Center(
              child: ElevatedButton(
                onPressed: () => showBarangMasukSheet(
                  ctx,
                  ingredients: [cup],
                  onSimpan: (bahan, jumlah, hargaBeli, catatan) {
                    qtyTersimpan = jumlah;
                    hargaTersimpan = hargaBeli;
                  },
                ),
                child: const Text('Buka'),
              ),
            ),
          ),
        ),
      ));
      await pompa(tester);
      await tester.tap(find.text('Buka'));
      await pompa(tester);
      await tester.tap(find.text('Pilih bahan…'));
      await pompa(tester);
      await tester.tap(find.text('Cup 22 Oz').last);
      await pompa(tester);
      await tester.tap(find.text('Total Harga Beli'));
      await pompa(tester, 200);
      final kolom = find.byType(TextField);
      await tester.enterText(kolom.at(0), '500');
      await pompa(tester, 200);
      await tester.enterText(kolom.at(1), '750000');
      await pompa(tester, 200);
      expect(find.textContaining('Terhitung Rp1.500 per pcs'), findsOneWidget);
      await tester.tap(find.text('Simpan Barang Masuk'));
      await pompa(tester);
      expect(qtyTersimpan, 500);
      expect(hargaTersimpan, 1500);
      await tester.pump(const Duration(milliseconds: 700));
    });
  });

}
