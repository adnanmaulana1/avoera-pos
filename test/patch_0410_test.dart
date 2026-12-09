// Patch v0.41.0 — PERBAIKAN BUG SINKRON (keluhan klien
// 2026-12-09: "edit pengeluaran/pemasukan tidak tersimpan,
// tetap di inputan awal" + "tutup kasir tidak bisa").
//
// Akar: gabungan data ekstra (pengeluaran, pemasukan, sesi,
// dll) selalu SERVER MENANG per id. Menu/transaksi selamat
// karena diunggah dulu sebelum ditarik; data ekstra ditarik
// dulu lalu digabung — jadi EDIT lokal selalu tertimpa
// salinan lama server. Tutup kasir = mengedit sesi (data
// ekstra) → sesinya membuka lagi sesudah sinkron.
//
// Obat: id yang berubah lokal sejak sinkron terakhir
// (dideteksi dari potret hasil sinkron terakhir) menang
// atas server saat gabungan.

import 'package:flutter_test/flutter_test.dart';

import 'package:avoera_pos/data.dart';
import 'package:avoera_pos/sync.dart';

Pengeluaran _peng(String id, int jumlah) => Pengeluaran(id: id, tanggal: DateTime(2026, 12, 1), kategori: 'Sewa', jumlah: jumlah, branchId: 'c1');
Pemasukan _pem(String id, int jumlah) => Pemasukan(id: id, tanggal: DateTime(2026, 12, 1), keterangan: 'Modal', jumlah: jumlah, branchId: 'c1');
SesiKasir _sesi(String id, {bool tutup = false}) => SesiKasir(
      id: id,
      branchId: 'c1',
      dibukaPada: DateTime(2026, 12, 1, 8),
      modalAwal: 200000,
      ditutupPada: tutup ? DateTime(2026, 12, 1, 21) : null,
      tunaiFisik: tutup ? 500000 : null,
    );

void main() {
  test('edit pengeluaran lokal MENANG atas server bila id-nya kotor', () {
    final lokal = DataEkstra(expenses: [_peng('e1', 75000)]);
    final server = DataEkstra(expenses: [_peng('e1', 50000)]);
    final gab = gabungEkstra(
      lokal: lokal,
      server: server,
      dikenal: const {
        'x:expenses': {'e1'}
      },
      strukKotor: false,
      draftKotor: false,
      kotor: const {
        'x:expenses': {'e1'}
      },
    );
    expect(gab.expenses.single.jumlah, 75000, reason: 'edit lokal tidak boleh tertimpa salinan lama server');
  });

  test('id yang TIDAK kotor tetap server menang (edit dari perangkat lain masuk)', () {
    final lokal = DataEkstra(expenses: [_peng('e1', 50000)]);
    final server = DataEkstra(expenses: [_peng('e1', 99000)]);
    final gab = gabungEkstra(lokal: lokal, server: server, dikenal: const {}, strukKotor: false, draftKotor: false);
    expect(gab.expenses.single.jumlah, 99000);
  });

  test('tutup sesi lokal bertahan dari gabungan bila id sesi kotor', () {
    final lokal = DataEkstra(sesi: [_sesi('s1', tutup: true)]);
    final server = DataEkstra(sesi: [_sesi('s1')]);
    final gab = gabungEkstra(
      lokal: lokal,
      server: server,
      dikenal: const {
        'x:sesi': {'s1'}
      },
      strukKotor: false,
      draftKotor: false,
      kotor: const {
        'x:sesi': {'s1'}
      },
    );
    expect(gab.sesi.single.ditutupPada, isNotNull, reason: 'sesi yang ditutup tidak boleh membuka lagi sesudah sinkron');
    expect(gab.sesi.single.tunaiFisik, 500000);
  });

  test('ekstraKotorDariSnapshot: yang berubah & yang baru terdeteksi, yang sama tidak', () {
    final snapshot = DataEkstra(
      expenses: [_peng('e1', 50000), _peng('e2', 10000)],
      pemasukan: [_pem('i1', 20000)],
      sesi: [_sesi('s1')],
    );
    final lokal = DataEkstra(
      expenses: [_peng('e1', 75000), _peng('e2', 10000), _peng('e3', 5000)],
      pemasukan: [_pem('i1', 20000)],
      sesi: [_sesi('s1', tutup: true)],
    );
    final kotor = ekstraKotorDariSnapshot(lokal: lokal, snapshot: snapshot);
    expect(kotor['x:expenses'], {'e1', 'e3'}, reason: 'e1 berubah, e3 baru; e2 sama persis → bersih');
    expect(kotor['x:pemasukan'], isEmpty);
    expect(kotor['x:sesi'], {'s1'}, reason: 'sesi ditutup = berubah');
  });
}
