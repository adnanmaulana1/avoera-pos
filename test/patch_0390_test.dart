// Patch v0.39.0 — struk dirapikan (kata Adnan 2026-12-08
// "rapikan tampilannya sekalian" sesudah melihat pratinjau
// yang namanya patah dua baris): nama usaha tidak lagi
// dicetak huruf besar, jadi muat sebaris; TOTAL tetap besar.

import 'package:flutter_test/flutter_test.dart';

import 'package:avoera_pos/data.dart';
import 'package:avoera_pos/struk.dart';

void main() {
  test('nama usaha tidak besar lagi, TOTAL tetap besar', () {
    final tx = TxRecord(id: 'A-1', at: DateTime(2026, 12, 8, 10, 30), method: 'Tunai', items: 1, total: 69000, jenis: 'Bungkus');
    final baris = susunStruk(tx: tx, desain: DesainStruk(), namaUsaha: 'Avorea Cafe & Resto', alamat: 'Jl. Merdeka No. 10, Polewali Mandar', telepon: '0812-3456-7890', branchName: 'Cabang Utama');
    final nama = baris.firstWhere((b) => (b.teks ?? '').contains('Avorea Cafe'));
    expect(nama.besar, isFalse, reason: 'nama usaha huruf biasa sejak v0.39.0');
    expect(nama.tebal, isTrue);
    final total = baris.firstWhere((b) => b.kiri == 'TOTAL');
    expect(total.besar, isTrue, reason: 'TOTAL tetap besar — angka penekanan');
    // Teks 58mm: nama muat SATU baris penuh.
    final teks = strukKeTeks(baris, 32);
    final barisNama = teks.split('\n').firstWhere((l) => l.contains('Avorea'));
    expect(barisNama, contains('Avorea Cafe & Resto'));
  });
}
