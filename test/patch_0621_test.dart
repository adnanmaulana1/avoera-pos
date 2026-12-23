// Tes v0.62.1 (insiden sinkron perangkat basi 22–23 Des +
// permintaan klien 23 Des 13:24): menu/pengaturan anti-timpa,
// rincian peristiwa Arus Stok, harga kloter + rata-rata
// tertimbang terhubung ke HPP/Persediaan/Pembelian.
import 'dart:io';

import 'package:avoera_pos/data.dart';
import 'package:avoera_pos/ikon.dart';
import 'package:avoera_pos/screens/arus_stok_screen.dart';
import 'package:avoera_pos/sync.dart';
import 'package:avoera_pos/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

MenuItem _menuBagus({DateTime? cap}) => MenuItem(
      id: 'alpukat-original',
      name: 'Alpukat Original',
      category: 'Alpukat Series',
      price: 0,
      color: const Color(0xFF7CB342),
      icon: Ikon.local_drink,
      fotoUrl: 'https://contoh.supabase.co/storage/v1/object/public/avoera-foto/avorea-2026/alpukat-original.jpg?v=1',
      varian: [
        VarianMenu(id: 'v-small', nama: 'Small', harga: 12000, resep: [RecipeLine(ingredientId: 'alpukat', qty: 60)]),
        VarianMenu(id: 'v-medium', nama: 'Medium', harga: 18000),
        VarianMenu(id: 'v-large', nama: 'Large', harga: 23000),
      ],
      diubahPada: cap,
    );

MenuItem _menuBasi({DateTime? cap}) => MenuItem(
      id: 'alpukat-original',
      name: 'Alpukat Original',
      category: 'Alpukat Series',
      price: 12000,
      color: const Color(0xFF7CB342),
      icon: Ikon.local_drink,
      diubahPada: cap,
    );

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

  group('A. Menu anti-timpa perangkat basi (insiden 22–23 Des)', () {
    test('perangkat basi sinkron belakangan: varian/resep/fotoUrl awan utuh, basi menarik yang bagus', () {
      // Awan = salinan bagus tablet kafe (data lama, belum
      // punya cap). Lokal = perangkat basi/contoh (juga tanpa
      // cap) yang sinkron belakangan — persis insiden.
      final hasil = gabungMenu(lokal: [_menuBasi()], server: [_menuBagus()]);
      expect(hasil, hasLength(1));
      expect(hasil.single.varian, hasLength(3));
      expect(hasil.single.varian.first.resep, hasLength(1));
      expect(hasil.single.fotoUrl, isNotNull);
    });

    test('cap lebih baru menang per menu; menu lain tidak ikut hilang', () {
      final lama = DateTime(2026, 12, 20, 10);
      final baru = DateTime(2026, 12, 23, 9);
      final editLokal = _menuBagus(cap: baru)..name = 'Alpukat Original Baru';
      final lainServer = MenuItem(id: 'kopi', name: 'Kopi', category: 'Kopi', price: 15000, color: const Color(0xFF4E342E), icon: Ikon.coffee, diubahPada: lama);
      final hasil = gabungMenu(lokal: [editLokal], server: [_menuBagus(cap: lama), lainServer]);
      expect(hasil.map((m) => m.id), containsAll(['alpukat-original', 'kopi']));
      expect(hasil.firstWhere((m) => m.id == 'alpukat-original').name, 'Alpukat Original Baru');
    });

    test('edit eksplisit lebih baru boleh mengosongkan varian (bukan basi)', () {
      final lama = DateTime(2026, 12, 20, 10);
      final baru = DateTime(2026, 12, 23, 9);
      final hasil = gabungMenu(lokal: [_menuBasi(cap: baru)], server: [_menuBagus(cap: lama)]);
      expect(hasil.single.varian, isEmpty);
    });

    test('hapus menu menyebar dan tidak bangkit dari salinan basi', () {
      final hasil = gabungMenu(
        lokal: [_menuBasi()],
        server: [_menuBagus()],
        terhapus: {'alpukat-original'},
        waktuHapus: {'alpukat-original': DateTime(2026, 12, 23, 8)},
      );
      expect(hasil, isEmpty);
    });

    test('menu ditambah lagi sesudah dihapus hidup lagi bila cap lebih baru dari penanda', () {
      final hasil = gabungMenu(
        lokal: [_menuBagus(cap: DateTime(2026, 12, 23, 10))],
        server: const [],
        terhapus: {'alpukat-original'},
        waktuHapus: {'alpukat-original': DateTime(2026, 12, 23, 8)},
      );
      expect(hasil, hasLength(1));
      expect(hasil.single.varian, hasLength(3));
    });

    test('round-trip cap menu + penanda menuTerhapus di pengaturan', () {
      final m = MenuItem.fromJson(_menuBagus(cap: DateTime.utc(2026, 12, 23, 9)).toJson());
      expect(m.diubahPada, DateTime.utc(2026, 12, 23, 9));
      final s = AppSettings.fromJson(AppSettings(menuTerhapus: ['x1']).toJson());
      expect(s.menuTerhapus, ['x1']);
    });
  });

  group('A. Pengaturan anti-timpa', () {
    Map<String, dynamic> profilAsli() => {
          'businessName': 'Avorea Maestro Alpukat Kocok',
          'businessAddress': 'Kuliner Waduk Borong Raya, Makassar',
          'businessPhone': '082197197707',
          'businessPhotoUrl': 'https://contoh/logo.jpg?v=1',
          'menuCategories': ['Alpukat Series', 'Avorea Drink', 'Kopi'],
          'servicePercent': 0,
          'taxPercent': 0,
        };

    test('profil contoh perangkat basi tidak menimpa profil asli awan', () {
      final lokalContoh = AppSettings().toJson(); // bawaan contoh persis
      final hasil = gabungPengaturan(lokal: lokalContoh, server: profilAsli());
      expect(hasil['businessName'], 'Avorea Maestro Alpukat Kocok');
      expect(hasil['businessAddress'], 'Kuliner Waduk Borong Raya, Makassar');
      expect(hasil['businessPhone'], '082197197707');
      expect(hasil['businessPhotoUrl'], 'https://contoh/logo.jpg?v=1');
      expect(hasil['menuCategories'], ['Alpukat Series', 'Avorea Drink', 'Kopi']);
    });

    test('edit profil eksplisit lebih baru menang; bagian lain tetap dari awan', () {
      final lokal = profilAsli()
        ..['businessPhone'] = '081111111111'
        ..['diubahPadaBagian'] = {'profil': '2026-12-23T09:00:00.000Z'};
      final server = profilAsli()
        ..['servicePercent'] = 5
        ..['diubahPadaBagian'] = {'profil': '2026-12-20T09:00:00.000Z', 'persen': '2026-12-22T09:00:00.000Z'};
      final hasil = gabungPengaturan(lokal: lokal, server: server);
      expect(hasil['businessPhone'], '081111111111');
      expect(hasil['servicePercent'], 5);
    });

    test('tanpa cap dua-duanya: awan menang (perangkat lama tidak menimpa)', () {
      final lokal = profilAsli()..['businessPhone'] = '089999999999';
      final hasil = gabungPengaturan(lokal: lokal, server: profilAsli());
      expect(hasil['businessPhone'], '082197197707');
    });

    test('logo kosong tidak mengosongkan logo awan', () {
      final lokal = profilAsli()..['businessPhotoUrl'] = null;
      final hasil = gabungPengaturan(lokal: lokal, server: profilAsli());
      expect(hasil['businessPhotoUrl'], 'https://contoh/logo.jpg?v=1');
    });
  });

  group('B. Harga kloter + rata-rata tertimbang', () {
    final kloter = [
      MutasiStok(id: 'k1', ingredientId: 'alpukat', namaBahan: 'Alpukat', jenis: 'masuk', jumlah: 9, stokSesudah: 9, satuan: 'kg', catatan: 'Kloter 1', waktu: DateTime(2026, 12, 20, 9), hargaTotal: 220000, hargaSatuan: 24444),
      MutasiStok(id: 'k2', ingredientId: 'alpukat', namaBahan: 'Alpukat', jenis: 'masuk', jumlah: 10, stokSesudah: 19, satuan: 'kg', catatan: 'Kloter 2', waktu: DateTime(2026, 12, 22, 9), hargaTotal: 300000, hargaSatuan: 30000),
    ];

    test('contoh klien: 9kg Rp220.000 + 10kg Rp300.000 → total Rp520.000, rata-rata Rp27.368/kg', () {
      final r = ringkasArusStok(kloter, dari: DateTime(2026, 12, 1), sampai: DateTime(2026, 12, 31)).single;
      expect(r.totalRupiahMasuk, 520000);
      expect(r.rataRataHarga, 27368);
      expect(r.kloterBerharga, 2);
      expect(r.kloterTotal, 2);
    });

    test('kloter lama tanpa harga tidak ikut rata-rata dan disebut', () {
      final semua = [
        ...kloter,
        MutasiStok(id: 'k0', ingredientId: 'alpukat', namaBahan: 'Alpukat', jenis: 'masuk', jumlah: 7, stokSesudah: 26, satuan: 'kg', catatan: 'Barang masuk', waktu: DateTime(2026, 12, 21, 9)),
      ];
      final r = ringkasArusStok(semua, dari: DateTime(2026, 12, 1), sampai: DateTime(2026, 12, 31)).single;
      expect(r.totalRupiahMasuk, 520000);
      expect(r.rataRataHarga, 27368);
      expect(r.kloterBerharga, 2);
      expect(r.kloterTotal, 3);
    });

    test('rincian peristiwa per bahan: urut terbaru, isi + harga kloter benar', () {
      final semua = [
        ...kloter,
        MutasiStok(id: 'j1', ingredientId: 'alpukat', namaBahan: 'Alpukat', jenis: 'jual', jumlah: -1.38, stokSesudah: 17.62, satuan: 'kg', catatan: 'Terpotong penjualan', waktu: DateTime(2026, 12, 23, 8)),
        MutasiStok(id: 'x1', ingredientId: 'gula', namaBahan: 'Gula', jenis: 'masuk', jumlah: 5, stokSesudah: 5, satuan: 'kg', waktu: DateTime(2026, 12, 23, 9), hargaTotal: 100000, hargaSatuan: 20000),
      ];
      final rincian = rincianPeristiwaBahan(semua, 'alpukat', dari: DateTime(2026, 12, 1), sampai: DateTime(2026, 12, 31));
      expect(rincian.map((m) => m.id), ['j1', 'k2', 'k1']);
      expect(rincian[1].hargaTotal, 300000);
      expect(rincian[2].hargaSatuan, 24444);
    });

    test('round-trip harga kloter di JSON mutasi; mutasi lama tanpa harga terbaca null', () {
      final m = MutasiStok.fromJson(kloter.first.toJson());
      expect(m.hargaTotal, 220000);
      expect(m.hargaSatuan, 24444);
      final lama = MutasiStok.fromJson({'id': 'm', 'ingredientId': 'a', 'namaBahan': 'A', 'jenis': 'masuk', 'jumlah': 1, 'stokSesudah': 1, 'satuan': 'kg', 'waktu': '2026-12-01T09:00:00.000'});
      expect(lama.hargaTotal, isNull);
    });

    test('satu sumber harga: HPP, Persediaan, Pembelian memakai rata-rata kloter yang sama', () {
      final bahan = Ingredient(id: 'alpukat', name: 'Alpukat', stock: 19, unit: 'kg', minStock: 0, maxStock: 50, costPerUnit: 99999, satuanResep: 'gram');
      // Harga efektif = rata-rata kloter, bukan costPerUnit lama.
      expect(hargaBahanEfektif(bahan, kloter), 27368);
      // Tanpa kloter berharga → jatuh ke costPerUnit.
      expect(hargaBahanEfektif(bahan, const []), 99999);

      final menu = MenuItem(
        id: 'm1', name: 'Alpukat Original', category: 'Alpukat Series', price: 12000,
        color: const Color(0xFF7CB342), icon: Ikon.local_drink,
        recipe: [RecipeLine(ingredientId: 'alpukat', qty: 60)],
      );
      // HPP: 60 gram = 0,06 kg × Rp27.368 = Rp1.642.
      expect(hppBahanMenu(menu, [menu], [bahan], mutasi: kloter), 1642);

      final (totalPersediaan, rincian) = nilaiPersediaan([bahan], mutasi: kloter);
      expect(rincian.single.hargaPokok, 27368);
      expect(totalPersediaan, (19 * 27368).round());

      final pembelian = ringkasPembelian(kloter, [bahan], dari: DateTime(2026, 12, 1), sampai: DateTime(2026, 12, 31));
      expect(pembelian.totalNilai, 520000);
      expect(pembelian.entri.map((e) => e.$2), containsAll([220000, 300000]));
    });

    test('HPP Laba Rugi memakai harga rata-rata kloter yang sama dengan Arus Stok', () {
      final bahan = Ingredient(id: 'alpukat', name: 'Alpukat', stock: 19, unit: 'kg', minStock: 0, maxStock: 50, costPerUnit: 99999, satuanResep: 'gram');
      final menu = MenuItem(
        id: 'm1', name: 'Alpukat Original', category: 'Alpukat Series', price: 12000,
        color: const Color(0xFF7CB342), icon: Ikon.local_drink,
        recipe: [RecipeLine(ingredientId: 'alpukat', qty: 60)],
      );
      final tx = TxRecord(
        id: 'A-1', at: DateTime(2026, 12, 23, 10), branchId: 'c1', total: 12000, items: 1,
        method: 'Tunai', status: 'Lunas',
        lines: [TxLine(nama: 'Alpukat Original', qty: 1, total: 12000)],
      );
      final hasil = hitungLabaRugi(
        transactions: [tx], menus: [menu], ingredients: [bahan], expenses: const [],
        branchId: 'c1', dari: DateTime(2026, 12, 1), sampai: DateTime(2026, 12, 31), mutasi: kloter,
      );
      expect(hasil.hpp, 1642);
    });
  });

  group('B. Layar Arus Stok', () {
    testWidgets('total rupiah + rata-rata di samping Bersih; ketuk bahan membuka rincian peristiwa', (tester) async {
      tester.view.physicalSize = const Size(900, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final sekarang = DateTime.now();
      final mutasi = [
        MutasiStok(id: 'k1', ingredientId: 'alpukat', namaBahan: 'Alpukat', jenis: 'masuk', jumlah: 9, stokSesudah: 9, satuan: 'kg', catatan: 'Kloter 1', waktu: DateTime(sekarang.year, sekarang.month, 2, 9), hargaTotal: 220000, hargaSatuan: 24444),
        MutasiStok(id: 'k2', ingredientId: 'alpukat', namaBahan: 'Alpukat', jenis: 'masuk', jumlah: 10, stokSesudah: 19, satuan: 'kg', catatan: 'Kloter 2', waktu: DateTime(sekarang.year, sekarang.month, 3, 9), hargaTotal: 300000, hargaSatuan: 30000),
        MutasiStok(id: 'k0', ingredientId: 'alpukat', namaBahan: 'Alpukat', jenis: 'masuk', jumlah: 7, stokSesudah: 26, satuan: 'kg', catatan: 'Barang masuk', waktu: DateTime(sekarang.year, sekarang.month, 4, 9)),
      ];
      await tester.pumpWidget(MaterialApp(theme: buildTheme(), home: ArusStokScreen(mutasi: mutasi)));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Bersih'), findsOneWidget);
      expect(find.textContaining('Rp520.000'), findsWidgets);
      expect(find.textContaining('Rp27.368'), findsWidgets);
      expect(find.textContaining('2 dari 3 kloter'), findsWidgets);

      await tester.tap(find.text('Alpukat'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.textContaining('Kloter 2'), findsWidgets);
      expect(find.textContaining('harga tidak tercatat'), findsWidgets);
      expect(find.textContaining('Rp300.000'), findsWidgets);
    });
  });
}
