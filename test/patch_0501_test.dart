// Patch v0.50.1 — akar ke-4 "tutup kasir muncul lagi
// sesudah 2 detik" (kejadian nyata 2026-12-17 di HP Adnan:
// kasir rio ditutup, unggahan sampai server tapi isinya
// masih terbuka, lalu tombolnya balik "Tutup Kasir").
//
// Akar: potret pembanding kotor (v0.41.0) menunjuk OBJEK
// YANG SAMA dengan data hidup shell — daftar hidup diisi
// dari hasil gabungan sinkron, potretnya juga hasil
// gabungan itu sendiri. Mutasi lokal sesudahnya (tutup
// kasir mengubah ditutupPada di tempat) ikut mengubah
// potret, jadi ekstraKotorDariSnapshot melihat "tidak ada
// yang berubah", gabungan berikutnya mengambil salinan
// lama server yang masih terbuka, dan penutupan batal
// sendiri tepat di jeda sinkron 2 detik. Potret yang ikut
// berubah juga tersimpan ke syncmeta, jadi mulai ulang
// aplikasi tidak menyembuhkan.
//
// Obat: potretEkstra membuat salinan dalam (lewat JSON)
// yang tidak berbagi objek maupun daftar dengan data
// hidup. Tes di bawah meniru urutan shell persis:
// gabung → terapkan (daftar hidup + potret dari hasil yang
// sama) → mutasi lokal → hitung kotor → gabung melawan
// salinan server lama.

import 'package:flutter_test/flutter_test.dart';

import 'package:avoera_pos/data.dart';
import 'package:avoera_pos/sync.dart';

SesiKasir _rioTerbuka() => SesiKasir(
      id: 's-rio',
      branchId: 'c1',
      dibukaPada: DateTime(2026, 12, 13, 18, 6, 6, 942, 962),
      modalAwal: 200000,
      namaKasir: 'rio',
    );

void main() {
  test('tutup sesi sesudah sinkron diterapkan terdeteksi kotor dan bertahan melawan server terbuka', () {
    // Sinkron pertama: sesi terbuka tiba dari server,
    // digabung, lalu diterapkan shell — daftar hidup diisi
    // dari hasil gabungan, potret dibuat dari hasil yang
    // sama (main.dart ekor penerapan sinkron).
    final hasil = gabungEkstra(
      lokal: DataEkstra(),
      server: DataEkstra(sesi: [_rioTerbuka()]),
      dikenal: const {},
      strukKotor: false,
      draftKotor: false,
    );
    final sesiHidup = hasil.sesi; // shell: _sesi = ex.sesi
    final potret = potretEkstra(hasil); // shell: _ekstraSnapshot
    final dikenal = dikenalEkstra(hasil);

    // Kasir ditutup lokal — mutasi objek yang sama persis
    // seperti _tutupSesi di shell.
    final s = sesiHidup.single;
    s.ditutupPada = DateTime(2026, 12, 17, 14, 49, 10);
    s.tunaiFisik = 350000;
    s.pengeluaranLaci = 0;
    s.catatan = '';

    // Sinkron berikutnya (jeda 2 detik): shell membangun
    // ekstraLokal dari daftar hidup dan menghitung kotor
    // melawan potret.
    final ekstraLokal = DataEkstra(sesi: sesiHidup);
    final kotor = ekstraKotorDariSnapshot(lokal: ekstraLokal, snapshot: potret);
    expect(kotor['x:sesi'], contains('s-rio'), reason: 'penutupan lokal harus terdeteksi kotor');

    // Server masih punya salinan terbuka; gabungan harus
    // mempertahankan penutupan lokal.
    final gabung = gabungEkstra(
      lokal: ekstraLokal,
      server: DataEkstra(sesi: [_rioTerbuka()]),
      dikenal: dikenal,
      strukKotor: false,
      draftKotor: false,
      kotor: kotor,
    );
    expect(gabung.sesi.single.terbuka, isFalse, reason: 'sesi yang sudah ditutup tidak boleh membuka lagi sesudah sinkron');
    expect(gabung.sesi.single.tunaiFisik, 350000);
  });

  test('penutupan otomatis sesi ganda (sapu v0.46.0) sesudah terapkan terdeteksi kotor', () {
    // Dua sesi terbuka satu cabang hasil gabungan; sapu
    // shell menutup yang ganda dengan mutasi di tempat
    // SESUDAH potret terpasang — komentar sapu mengasumsikan
    // penutupan itu "beda dari potret", asumsi yang hanya
    // benar bila potret salinan dalam.
    final hasil = gabungEkstra(
      lokal: DataEkstra(),
      server: DataEkstra(sesi: [
        SesiKasir(id: 's-awal', branchId: 'c1', dibukaPada: DateTime(2026, 12, 8, 11, 34, 48), modalAwal: 20000, namaKasir: 'cano'),
        SesiKasir(id: 's-ganda', branchId: 'c1', dibukaPada: DateTime(2026, 12, 8, 11, 34, 57), modalAwal: 200000, namaKasir: 'cano'),
      ]),
      dikenal: const {},
      strukKotor: false,
      draftKotor: false,
    );
    final sesiHidup = hasil.sesi;
    final potret = potretEkstra(hasil);

    final ganda = sesiHidup.firstWhere((s) => s.id == 's-ganda');
    ganda.ditutupPada = ganda.dibukaPada;
    ganda.catatan = 'Ditutup otomatis — sesi ganda';

    final kotor = ekstraKotorDariSnapshot(lokal: DataEkstra(sesi: sesiHidup), snapshot: potret);
    expect(kotor['x:sesi'], contains('s-ganda'), reason: 'penutupan sapu harus kotor supaya terkirim dan menang gabungan');
    expect(kotor['x:sesi'], isNot(contains('s-awal')), reason: 'sesi yang bertahan tidak berubah, tidak boleh kotor');
  });

  test('edit pengeluaran sesudah sinkron diterapkan terdeteksi kotor (daftar tidak berbagi)', () {
    final hasil = gabungEkstra(
      lokal: DataEkstra(),
      server: DataEkstra(expenses: [
        Pengeluaran(id: 'e1', tanggal: DateTime(2026, 12, 1), kategori: 'Sewa', jumlah: 50000, branchId: 'c1'),
      ]),
      dikenal: const {},
      strukKotor: false,
      draftKotor: false,
    );
    final pengeluaranHidup = hasil.expenses; // shell: _expenses = ex.expenses
    final potret = potretEkstra(hasil);

    // Edit lokal mengganti isi daftar hidup.
    pengeluaranHidup[0] = Pengeluaran(id: 'e1', tanggal: DateTime(2026, 12, 1), kategori: 'Sewa', jumlah: 75000, branchId: 'c1');

    final kotor = ekstraKotorDariSnapshot(lokal: DataEkstra(expenses: pengeluaranHidup), snapshot: potret);
    expect(kotor['x:expenses'], contains('e1'), reason: 'edit lokal sesudah terapkan harus terdeteksi kotor');
  });

  test('tanpa perubahan lokal tidak ada yang kotor (salinan potret setia)', () {
    final hasil = gabungEkstra(
      lokal: DataEkstra(),
      server: DataEkstra(
        sesi: [_rioTerbuka()],
        expenses: [Pengeluaran(id: 'e1', tanggal: DateTime(2026, 12, 1, 9, 30, 15, 123, 456), kategori: 'Sewa', jumlah: 50000, branchId: 'c1')],
      ),
      dikenal: const {},
      strukKotor: false,
      draftKotor: false,
    );
    final potret = potretEkstra(hasil);

    final kotor = ekstraKotorDariSnapshot(
      lokal: DataEkstra(sesi: hasil.sesi, expenses: hasil.expenses),
      snapshot: potret,
    );
    for (final e in kotor.entries) {
      expect(e.value, isEmpty, reason: '${e.key} tidak berubah, tidak boleh kotor palsu');
    }
  });
}
