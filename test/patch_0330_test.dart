// Tes v0.33.0 — jawaban atas 6 keluhan klien (diteruskan
// Adnan 2026-12-05): cetak struk dari kasir, kirim printer
// diperlambat, pratinjau = layout printer, lembar Tutup
// Kasir transparan, Bebaskan Meja, catatan Sesi vs Beranda.
import 'dart:io';

import 'package:avoera_pos/data.dart';
import 'package:avoera_pos/ikon.dart';
import 'package:avoera_pos/main.dart';
import 'package:avoera_pos/screens/meja_screen.dart';
import 'package:avoera_pos/screens/sesi_kasir_screen.dart';
import 'package:avoera_pos/store.dart';
import 'package:avoera_pos/struk.dart';
import 'package:avoera_pos/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Font asli wajib dimuat: font bawaan tes terlalu lebar dan
  // memicu overflow palsu di kartu meja & dialog.
  setUpAll(() async {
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
  });

  group('struk: baris teks meniru layout printer', () {
    final tx = TxRecord(
      id: 'A-0123',
      at: DateTime(2026, 12, 4, 23, 25),
      method: 'Tunai',
      items: 1,
      subtotal: 5800,
      total: 5800,
      tamu: 2,
      lines: [TxLine(nama: 'Alpukat Kocok Original', qty: 1, total: 5800)],
    );
    final baris = susunStruk(tx: tx, desain: DesainStruk(), namaUsaha: 'Avorea', alamat: '', telepon: '0812-3456', branchName: '');

    test('nama besar dibungkus pada separuh lebar (huruf dobel lebar)', () {
      final teks = strukKeBarisTeks(baris, 32);
      // Semua baris muat dalam lebar efektifnya: baris besar
      // maksimal 16 kolom teks (16 × 2 = 32 kolom kertas).
      for (final b in teks) {
        if (b.besar) {
          expect(b.teks.length, lessThanOrEqualTo(16), reason: 'baris besar melebihi separuh lebar: "${b.teks}"');
        } else {
          expect(b.teks.length, lessThanOrEqualTo(32), reason: 'baris melebihi lebar kertas: "${b.teks}"');
        }
      }
      expect(teks.first.teks, contains('Avorea'));
    });

    test('pasangan TOTAL besar pindah dua baris bila tidak muat separuh lebar', () {
      final teks = strukKeBarisTeks(baris, 32).map((b) => b.teks).toList();
      // 'TOTAL' + 'Rp5.800' pada lebar 16: 5 + 1 + 7 = 13 ≤ 16
      // → tetap satu baris; tapi pasangan id/tanggal (tidak
      // besar) tetap satu baris pada lebar 32.
      expect(teks.any((t) => t.contains('TOTAL') && t.contains('Rp5.800')), isTrue);
      expect(teks.any((t) => t.contains('A-0123') && t.contains('23:25')), isTrue);
    });

    test('ESC/POS: ESC 2 (jarak baris bawaan) sesudah inisialisasi', () {
      final bytes = strukKeEscPos(baris, 32);
      expect(bytes.sublist(0, 2), [0x1B, 0x40]);
      expect(bytes.sublist(2, 4), [0x1B, 0x32]);
    });
  });

  testWidgets('lembar Tutup Kasir: modal + rumus tampil; kosongkan pengeluaran → peringatan', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final sesi = SesiKasir(branchId: 'c1', dibukaPada: DateTime(2026, 11, 17, 20, 19), modalAwal: 200000, namaKasir: 'Cano');
    const ringkasan = RingkasanSesi(jumlahTransaksi: 5, totalPenjualan: 164300, totalTunai: 164300, totalQris: 0, totalDiskon: 0, totalPengeluaran: 100000);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (ctx) => Center(
            child: TextButton(
              onPressed: () => showTutupKasirSheet(ctx, sesi: sesi, ringkasan: ringkasan, onTutup: (_, _, _) {}),
              child: const Text('Buka Lembar'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('Buka Lembar'));
    await tester.pumpAndSettle();
    expect(find.text('Modal awal'), findsOneWidget);
    expect(find.text('Modal Rp200.000 + tunai Rp164.300 − pengeluaran Rp100.000'), findsOneWidget);
    expect(find.text('Seharusnya di laci: Rp264.300'), findsOneWidget);
    // Isi fisik 165.000 → selisih kurang 99.300 (bukan 199.300).
    await tester.enterText(find.byType(TextField).at(0), '165000');
    await tester.pumpAndSettle();
    expect(find.text('Selisih: Kurang Rp99.300'), findsOneWidget);
    // Kosongkan pengeluaran → peringatan + seharusnya naik.
    await tester.enterText(find.byType(TextField).at(1), '');
    await tester.pumpAndSettle();
    expect(find.textContaining('kolom pengeluaran dikosongkan'), findsOneWidget);
    expect(find.text('Seharusnya di laci: Rp364.300'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 700));
  });

  testWidgets('Meja: Bebaskan Meja tampil untuk meja terisi & memanggil callback', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final meja2 = CafeTable(number: 2, capacity: 4, status: TableStatus.terisi, guestName: 'Pelanggan', openAmount: 36000, since: '19:02');
    CafeTable? dibebaskan;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: MejaScreen(
          tables: [CafeTable(number: 1, capacity: 2, status: TableStatus.kosong), meja2],
          selectedTable: meja2,
          onSelect: (_) {},
          onGoKasir: () {},
          onBebaskan: (t) => dibebaskan = t,
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('Bebaskan Meja supaya Kosong lagi'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Bebaskan Meja 2'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Bebaskan Meja 2'));
    await tester.pumpAndSettle();
    expect(find.text('Bebaskan Meja 2?'), findsOneWidget);
    await tester.tap(find.text('Bebaskan'));
    await tester.pumpAndSettle();
    expect(dibebaskan?.number, 2);
    await tester.pump(const Duration(seconds: 5));
  });

  test('transaksi: nama pelanggan bolak-balik JSON & tampil di struk', () {
    final tx = TxRecord(id: 'A-1', at: DateTime(2026, 12, 5, 8, 0), method: 'Tunai', items: 1, total: 10000, namaPelanggan: 'Budi');
    final lagi = TxRecord.fromJson(tx.toJson());
    expect(lagi.namaPelanggan, 'Budi');
    final teks = strukKeTeks(
      susunStruk(tx: tx, desain: DesainStruk(), namaUsaha: 'Avorea', alamat: '', telepon: '', branchName: ''),
      32,
    );
    expect(teks, contains('Atas nama'));
    expect(teks, contains('Budi'));
    // Transaksi lama tanpa kolom nama → kosong, tanpa baris.
    final lama = TxRecord.fromJson({'id': 'A-0', 'total': 5000, 'at': '2026-01-01T00:00:00.000', 'items': 1});
    expect(lama.namaPelanggan, '');
  });

  testWidgets('kasir: dialog sesudah bayar punya tombol Cetak Struk', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({'avoera.settings.v1': '{"onboarded":true}'});
    await LocalStore.saveMenus([
      MenuItem(id: 'm-uji', name: 'Kopi Uji', category: 'Kopi', price: 10000, color: Colors.brown, icon: Ikon.coffee),
    ]);
    await tester.pumpWidget(const KasirFnbApp());
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(BarNavigasiBawah), matching: find.text('Kasir')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Kopi Uji'), 200, scrollable: find.byType(Scrollable).last);
    await tester.tap(find.text('Kopi Uji'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Tambah ·'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lihat Keranjang'));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.text('Bayar Sekarang')));
    await tester.pumpAndSettle();
    // Isi nama pelanggan "atas nama" (permintaan klien
    // pengganti meja) — kolom nama adalah TextField pertama
    // di halaman Pembayaran.
    expect(find.text('Atas nama'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Budi');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Uang pas'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Uang pas'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Proses Bayar'));
    await tester.pumpAndSettle();
    expect(find.text('Pembayaran Berhasil'), findsOneWidget);
    expect(find.text('Cetak Struk'), findsOneWidget);
    // Ketuk Cetak Struk → jalur cetak terpanggil; printer
    // belum diatur di lingkungan tes → pesan jujurnya tampil.
    await tester.tap(find.text('Cetak Struk'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Printer belum diatur'), findsOneWidget);
    // Nama pelanggan ikut tersimpan di transaksi.
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('avoera.tx.v1'), contains('"namaPelanggan":"Budi"'));
    await tester.pump(const Duration(seconds: 5));
  });
}
