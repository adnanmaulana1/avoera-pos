// Patch v0.53.0 — migrasi data berkas gabungan (extras
// blob) ke baris sendiri-sendiri di avoera_items +
// pengaman "ada akun tapi tidak ada Owner".
//
// Yang dikunci tes ini:
// 1. UJI UTAMA dua perangkat: A menutup sesi X sementara
//    B membuka sesi Y, sinkron berselang-seling termasuk
//    urutan yang membunuh blob → keduanya bertahan.
// 2. Migrasi union blob→baris tanpa kehilangan; upsert
//    hanya item kotor; hapus menyebar lewat penanda dan
//    tidak hidup lagi dari blob perangkat lama.
// 3. Perangkat lama dua arah: penutupan lewat blob
//    terimpor; cermin blob tertulis untuk perangkat lama;
//    unggahan basi perangkat lama tidak membuka lagi sesi
//    tertutup; edit akun dari aplikasi lama tidak
//    menurunkan Owner.
// 4. Potret tidak aliasing: mutasi sesudah terapkan
//    terdeteksi kotor (pelajaran v0.50.1).
// 5. Pengaman tanpa Owner di layar login: PIN salah
//    ditolak, PIN benar menaikkan jadi Owner; PIN pemilik
//    lama juga diterima.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:avoera_pos/data.dart';
import 'package:avoera_pos/sync.dart';
import 'package:avoera_pos/screens/login_kasir_screen.dart';
import 'package:avoera_pos/screens/onboarding_screen.dart' show hashPin;

Future<void> _muatFont() async {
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
}

/// Salinan dalam lewat JSON, sekaligus membalik urutan
/// kunci peta — meniru jsonb Postgres yang tidak menjaga
/// urutan kunci.
Object? _balik(Object? x) {
  if (x is Map) return <String, dynamic>{for (final e in x.entries.toList().reversed) e.key as String: _balik(e.value)};
  if (x is List) return [for (final e in x) _balik(e)];
  return x;
}

Map<String, dynamic> _salinPeta(Map<String, dynamic> v) => _balik(jsonDecode(jsonEncode(v))) as Map<String, dynamic>;

List<Map<String, dynamic>> _salinBaris(List<Map<String, dynamic>> v) =>
    [for (final e in jsonDecode(jsonEncode(v)) as List) _balik(e) as Map<String, dynamic>];

/// Server palsu: baris avoera_items + blob extras.
class _Server {
  List<Map<String, dynamic>> baris = [];
  Map<String, dynamic>? blob;

  void terapkan(HasilGabungBaris h) {
    for (final u in h.upsert) {
      baris.removeWhere((r) => r['jenis'] == u['jenis'] && r['id'] == u['id']);
      baris.add({'jenis': u['jenis'], 'id': u['id'], 'data': _salinPeta(u['data'] as Map<String, dynamic>)});
    }
    for (final d in h.hapusBaris) {
      baris.removeWhere((r) => r['jenis'] == d.jenis && r['id'] == d.id);
    }
    blob = _salinPeta(h.cermin);
  }

  /// Sinkron perangkat VERSI LAMA: hanya blob, gabungEkstra.
  DataEkstra sinkronLama(DataEkstra lokal, Map<String, Set<String>> dikenal, Map<String, Set<String>> kotor) {
    final server = blob == null ? DataEkstra() : DataEkstra.fromJson(_salinPeta(blob!));
    final gab = gabungEkstra(lokal: lokal, server: server, dikenal: dikenal, strukKotor: false, draftKotor: false, kotor: kotor);
    blob = _salinPeta(gab.toJson());
    return gab;
  }
}

/// Satu perangkat versi baru, meniru urutan shell persis:
/// hitung kotor vs potret → gabung baris → terapkan
/// (daftar hidup = hasil gabungan, potret = salinan dalam).
class _Perangkat {
  _Perangkat(this.lokal);
  DataEkstra lokal;
  DataEkstra snapshot = DataEkstra();
  Map<String, Set<String>> dikenal = {};

  HasilGabungBaris sinkron(_Server srv, DateTime kini) {
    final h = gabungBarisEkstra(
      lokal: lokal,
      snapshot: snapshot,
      dikenal: dikenal,
      kotor: ekstraKotorDariSnapshot(lokal: lokal, snapshot: snapshot),
      barisServer: _salinBaris(srv.baris),
      blobServer: srv.blob == null ? null : _salinPeta(srv.blob!),
      strukKotor: false,
      draftKotor: false,
      sekarang: kini,
    );
    srv.terapkan(h);
    lokal = h.gabungan;
    snapshot = potretEkstra(h.gabungan);
    dikenal = dikenalEkstra(h.gabungan);
    return h;
  }
}

SesiKasir _sesi(String id, String nama, {DateTime? dibuka}) => SesiKasir(
      id: id,
      branchId: 'c1',
      dibukaPada: dibuka ?? DateTime(2026, 12, 18, 8),
      modalAwal: 200000,
      namaKasir: nama,
    );

Pengeluaran _keluar(String id, int jumlah) => Pengeluaran(
      id: id,
      tanggal: DateTime(2026, 12, 18, 9),
      kategori: 'Operasional',
      keterangan: 'uji',
      jumlah: jumlah,
      branchId: 'c1',
    );

void main() {
  setUpAll(_muatFont);

  test('uji utama dua perangkat: A menutup X, B membuka Y, sinkron berselang-seling — keduanya bertahan', () {
    final srv = _Server();
    // Keadaan awal: sesi X terbuka, sudah tersinkron ke
    // dua perangkat (migrasi pertama menaikkan barisnya).
    final a = _Perangkat(DataEkstra(sesi: [_sesi('s-x', 'Della')]));
    a.sinkron(srv, DateTime(2026, 12, 18, 10));
    final b = _Perangkat(DataEkstra());
    b.sinkron(srv, DateTime(2026, 12, 18, 10, 1));
    expect(b.lokal.sesi.single.id, 's-x');
    expect(b.lokal.sesi.single.terbuka, isTrue);

    // A menutup X; B membuka Y — sebelum keduanya sinkron.
    a.lokal.sesi.single.ditutupPada = DateTime(2026, 12, 18, 21);
    a.lokal.sesi.single.tunaiFisik = 500000;
    b.lokal = DataEkstra(sesi: [...b.lokal.sesi, _sesi('s-y', 'rio', dibuka: DateTime(2026, 12, 18, 21, 5))]);

    // Urutan yang membunuh blob: B sinkron duluan (blob-nya
    // masih memuat X terbuka), baru A, lalu B lagi.
    b.sinkron(srv, DateTime(2026, 12, 18, 21, 6));
    a.sinkron(srv, DateTime(2026, 12, 18, 21, 7));
    b.sinkron(srv, DateTime(2026, 12, 18, 21, 8));
    a.sinkron(srv, DateTime(2026, 12, 18, 21, 9));

    for (final p in [a, b]) {
      final x = p.lokal.sesi.firstWhere((s) => s.id == 's-x');
      final y = p.lokal.sesi.firstWhere((s) => s.id == 's-y');
      expect(x.terbuka, isFalse, reason: 'penutupan X tidak boleh tertimpa');
      expect(x.tunaiFisik, 500000);
      expect(y.terbuka, isTrue, reason: 'sesi Y tidak boleh hilang');
    }
    // Cermin blob untuk perangkat lama juga benar.
    final blobSesi = (srv.blob!['sesi'] as List).cast<Map>();
    expect(blobSesi.firstWhere((s) => s['id'] == 's-x')['ditutupPada'], isNotNull);
    expect(blobSesi.any((s) => s['id'] == 's-y'), isTrue);
  });

  test('migrasi union blob ke baris tanpa kehilangan + upsert hanya item kotor', () {
    final srv = _Server();
    // Blob lama berisi sesi + pengeluaran; baris masih kosong.
    srv.blob = DataEkstra(sesi: [_sesi('s-lama', 'Cano')], expenses: [_keluar('p-lama', 15000)]).toJson();
    final a = _Perangkat(DataEkstra(expenses: [_keluar('p-baru', 20000)]));
    final h = a.sinkron(srv, DateTime(2026, 12, 18, 10));
    expect(a.lokal.sesi.single.id, 's-lama');
    expect(a.lokal.expenses.map((e) => e.id), containsAll(['p-lama', 'p-baru']));
    // Semua item kini punya baris.
    expect(srv.baris.where((r) => r['jenis'] == 'sesi').length, 1);
    expect(srv.baris.where((r) => r['jenis'] == 'expenses').length, 2);

    // Sinkron lagi tanpa perubahan: tidak ada upsert.
    final h2 = a.sinkron(srv, DateTime(2026, 12, 18, 10, 5));
    expect(h2.upsert, isEmpty, reason: 'tanpa perubahan tidak boleh ada unggahan baris');
    expect(h2.hapusBaris, isEmpty);
    expect(h.upsert, isNotEmpty);

    // Ubah satu pengeluaran: hanya baris itu yang naik.
    a.lokal = DataEkstra(
      sesi: a.lokal.sesi,
      expenses: [for (final e in a.lokal.expenses) e.id == 'p-baru' ? e.salin(jumlah: 25000) : e],
    );
    final h3 = a.sinkron(srv, DateTime(2026, 12, 18, 10, 10));
    expect(h3.upsert.length, 1);
    expect(h3.upsert.single['jenis'], 'expenses');
    expect(h3.upsert.single['id'], 'p-baru');
    expect(h3.upsert.single['updated_at'], isNotNull);
  });

  test('hapus menyebar lewat penanda dan tidak hidup lagi dari blob perangkat lama', () {
    final srv = _Server();
    final a = _Perangkat(DataEkstra(expenses: [_keluar('p-1', 10000)]));
    a.sinkron(srv, DateTime(2026, 12, 18, 10));
    final b = _Perangkat(DataEkstra());
    b.sinkron(srv, DateTime(2026, 12, 18, 10, 1));
    expect(b.lokal.expenses.length, 1);

    // A menghapus; sinkron. Baris hilang + penanda terpasang.
    a.lokal = DataEkstra();
    final h = a.sinkron(srv, DateTime(2026, 12, 18, 10, 2));
    expect(h.hapusBaris, contains((jenis: 'expenses', id: 'p-1')));
    expect(srv.baris.any((r) => r['jenis'] == 'hapus' && r['id'] == 'expenses:p-1'), isTrue);

    // B sinkron: item ikut terhapus di B.
    b.sinkron(srv, DateTime(2026, 12, 18, 10, 3));
    expect(b.lokal.expenses, isEmpty);

    // Perangkat lama yang masih punya item itu mengunggah
    // blob berisi itemnya — tidak boleh hidup lagi.
    srv.sinkronLama(DataEkstra(expenses: [_keluar('p-1', 10000)]), const {}, const {});
    a.sinkron(srv, DateTime(2026, 12, 18, 10, 4));
    expect(a.lokal.expenses, isEmpty, reason: 'penanda hapus memblokir kebangkitan dari blob lama');
  });

  test('perangkat lama dua arah: penutupan lewat blob terimpor, cermin terbaca perangkat lama, unggahan basi tidak membuka lagi', () {
    final srv = _Server();
    final a = _Perangkat(DataEkstra(sesi: [_sesi('s-1', 'Della')]));
    a.sinkron(srv, DateTime(2026, 12, 18, 10));

    // Perangkat lama menarik blob (melihat sesi dari cermin),
    // menutupnya, mengunggah blob gaya lama (tanpa cap).
    final lamaTarik = srv.sinkronLama(DataEkstra(), const {}, const {});
    expect(lamaTarik.sesi.single.terbuka, isTrue, reason: 'cermin blob terbaca perangkat lama');
    lamaTarik.sesi.single.ditutupPada = DateTime(2026, 12, 18, 21);
    lamaTarik.sesi.single.tunaiFisik = 300000;
    srv.sinkronLama(
      lamaTarik,
      dikenalEkstra(lamaTarik),
      ekstraKotorDariSnapshot(lokal: lamaTarik, snapshot: DataEkstra(sesi: [_sesi('s-1', 'Della')])),
    );

    // Perangkat baru mengimpor penutupan itu.
    a.sinkron(srv, DateTime(2026, 12, 18, 21, 1));
    expect(a.lokal.sesi.single.terbuka, isFalse);
    expect(a.lokal.sesi.single.tunaiFisik, 300000);

    // Unggahan basi perangkat lama (salinan terbuka lama)
    // tidak membuka lagi sesi yang sudah tertutup.
    srv.blob = DataEkstra(sesi: [_sesi('s-1', 'Della')]).toJson();
    a.sinkron(srv, DateTime(2026, 12, 18, 21, 2));
    expect(a.lokal.sesi.single.terbuka, isFalse, reason: 'blob basi tidak boleh membuka lagi sesi tertutup');
  });

  test('edit akun dari aplikasi lama tidak menurunkan Owner', () {
    final srv = _Server();
    final owner = AkunKasir(id: 'k-cano', nama: 'Cano', pinHash: hashPin('1111'), peran: AkunKasir.peranOwner);
    final a = _Perangkat(DataEkstra(kasir: [owner]));
    a.sinkron(srv, DateTime(2026, 12, 18, 10));

    // Aplikasi lama (sebelum role) mengedit nama akun:
    // blob-nya tidak punya kunci peran sama sekali.
    srv.blob = {
      'kasir': [
        {'id': 'k-cano', 'nama': 'Cano Baru', 'pinHash': hashPin('1111')},
      ],
    };
    a.sinkron(srv, DateTime(2026, 12, 18, 10, 5));
    expect(a.lokal.kasir.single.nama, 'Cano Baru');
    expect(a.lokal.kasir.single.isOwner, isTrue, reason: 'peran Owner dipertahankan dari baris/potret');
  });

  test('potret tidak aliasing: mutasi sesudah terapkan terdeteksi kotor', () {
    final srv = _Server();
    final a = _Perangkat(DataEkstra(sesi: [_sesi('s-1', 'rio')]));
    a.sinkron(srv, DateTime(2026, 12, 18, 10));
    // Mutasi objek hidup yang sama persis seperti _tutupSesi.
    a.lokal.sesi.single.ditutupPada = DateTime(2026, 12, 18, 21);
    final kotor = ekstraKotorDariSnapshot(lokal: a.lokal, snapshot: a.snapshot);
    expect(kotor['x:sesi'], contains('s-1'));
    a.sinkron(srv, DateTime(2026, 12, 18, 21, 1));
    expect(a.lokal.sesi.single.terbuka, isFalse);
    final barisSesi = srv.baris.firstWhere((r) => r['jenis'] == 'sesi');
    expect((barisSesi['data'] as Map)['ditutupPada'], isNotNull);
  });

  testWidgets('pengaman tanpa Owner: PIN salah ditolak, PIN benar menaikkan jadi Owner', (tester) async {
    AkunKasir? dinaikkan;
    final akun = [
      AkunKasir(id: 'k-cano', nama: 'Cano', pinHash: hashPin('1234')),
      AkunKasir(id: 'k-della', nama: 'Della', pinHash: hashPin('5678')),
    ];
    await tester.pumpWidget(MaterialApp(
      home: LoginKasirScreen(
        kasir: akun,
        businessName: 'Avorea Cafe',
        onLogin: (_) {},
        onJadikanOwner: (k) => dinaikkan = k,
      ),
    ));
    await tester.pump();
    expect(find.text('Belum ada akun Owner'), findsOneWidget);
    await tester.tap(find.text('Tetapkan Owner'));
    await tester.pump();
    await tester.tap(find.text('Cano'));
    await tester.pump();
    // PIN salah.
    for (final d in ['9', '9', '9', '9']) {
      await tester.tap(find.text(d));
      await tester.pump();
    }
    expect(find.text('PIN salah — coba lagi.'), findsOneWidget);
    expect(dinaikkan, isNull);
    // PIN benar akun itu.
    for (final d in ['1', '2', '3', '4']) {
      await tester.tap(find.text(d));
      await tester.pump();
    }
    expect(dinaikkan?.id, 'k-cano');
  });

  testWidgets('pengaman tanpa Owner: PIN pemilik lama juga diterima; ada Owner = tidak ada spanduk', (tester) async {
    AkunKasir? dinaikkan;
    await tester.pumpWidget(MaterialApp(
      home: LoginKasirScreen(
        kasir: [AkunKasir(id: 'k-cano', nama: 'Cano', pinHash: hashPin('1234'))],
        businessName: 'Avorea Cafe',
        onLogin: (_) {},
        pinPemilikHash: hashPin('0000'),
        onJadikanOwner: (k) => dinaikkan = k,
      ),
    ));
    await tester.pump();
    await tester.tap(find.text('Tetapkan Owner'));
    await tester.pump();
    await tester.tap(find.text('Cano'));
    await tester.pump();
    for (final d in ['0', '0', '0', '0']) {
      await tester.tap(find.text(d));
      await tester.pump();
    }
    expect(dinaikkan?.id, 'k-cano');

    await tester.pumpWidget(MaterialApp(
      home: LoginKasirScreen(
        key: UniqueKey(),
        kasir: [AkunKasir(id: 'k-cano', nama: 'Cano', pinHash: hashPin('1234'), peran: AkunKasir.peranOwner)],
        businessName: 'Avorea Cafe',
        onLogin: (_) {},
        onJadikanOwner: (_) {},
      ),
    ));
    await tester.pump();
    expect(find.text('Belum ada akun Owner'), findsNothing);
  });
}
