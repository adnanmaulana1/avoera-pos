// Patch v0.58.0 — foto produk + logo usaha ikut sinkron
// antar perangkat lewat Supabase Storage (keluhan Adnan
// 2026-12-20: foto yang diunggah dari device lain tidak
// sinkron — yang tersinkron cuma alamat berkas lokalnya).
//
// Yang dikunci tes ini:
// 1. Menu lama tanpa fotoUrl terbaca; field baru round-trip.
// 2. Antrean unggah: foto baru terunggah ke path
//    <kode>/<menuId>.jpg, fotoUrl tercap versi ?v=, penanda
//    kotor padam. Migrasi foto lama (berkas lokal ada,
//    fotoUrl kosong) ikut naik sekali. Alamat asing tanpa
//    berkas tidak diunggah dan datanya utuh.
// 3. Offline: unggah gagal = penanda tetap menyala, fotoUrl
//    belum terisi; sinkron pulih = terunggah.
// 4. Ganti foto = cap versi berubah. Hapus foto = objek
//    dihapus + field kosong.
// 5. Perangkat lain: menu ber-fotoUrl tanpa berkas lokal
//    mengunduh ke cache lalu tampil; unduh gagal = ikon,
//    tidak crash.
// 6. Logo usaha: ganti = unggah logo.jpg + URL tersinkron
//    (tidak dibuang payload pengaturan); perangkat lain
//    tampil dari unduhan.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:avoera_pos/data.dart';
import 'package:avoera_pos/foto_sinkron.dart';
import 'package:avoera_pos/ikon.dart';
import 'package:avoera_pos/sync.dart';
import 'package:avoera_pos/screens/kelola_menu_screen.dart' show MenuThumb;

Future<void> _muatFont() async {
  const dir = '/home/hatch/tools/flutter/bin/cache/artifacts/material_fonts';
  final roboto = FontLoader('Roboto');
  for (final f in ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf', 'Roboto-Black.ttf']) {
    final bytes = await File('$dir/$f').readAsBytes();
    roboto.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await roboto.load();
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

/// JPEG 1x1 sah supaya Image.file tidak error decode.
final _jpegKecil = base64Decode(
  '/9j/4AAQSkZJRgABAQEAYABgAAD/2wBDAAgGBgcGBQgHBwcJCQgKDBQNDAsLDBkSEw8UHRofHh0aHBwcJC4nICIsIxwcKDcpLDAxNDQ0Hyc5PTgyPC4zNDL/2wBDAQkJCQwLDBgNDRgyIRwhMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjL/wAARCAAQABADAREAAhEBAxEB/8QAFAABAAAAAAAAAAAAAAAAAAAACf/EABQQAQAAAAAAAAAAAAAAAAAAAAD/xAAUAQEAAAAAAAAAAAAAAAAAAAAA/8QAFBEBAAAAAAAAAAAAAAAAAAAAAP/aAAwDAQACEQMRAD8AvwH/2Q==',
);

AppSettings _pengaturan() => AppSettings(
      supabaseUrl: 'https://contoh.supabase.co',
      supabaseAnonKey: 'kunci-anon',
      businessKey: 'usaha-tes',
      onboarded: true,
    );

MenuItem _menu(String id, {String? imagePath, String? fotoUrl, bool fotoKotor = false}) => MenuItem(
      id: id,
      name: 'Menu $id',
      category: 'Kopi',
      price: 10000,
      color: const Color(0xFF8D6E63),
      icon: menuIconChoices.first,
      imagePath: imagePath,
      fotoUrl: fotoUrl,
      fotoKotor: fotoKotor,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmp;
  final unggahan = <(String, int)>[]; // (path, jumlah byte)
  final hapusan = <String>[];
  var unggahBerhasil = true;

  setUpAll(() async {
    await _muatFont();
    tmp = await Directory.systemTemp.createTemp('avoera0580');
    folderCacheFotoUntukTes('${tmp.path}/foto_cache');
    await Directory('${tmp.path}/foto_cache').create(recursive: true);
  });

  setUp(() {
    unggahan.clear();
    hapusan.clear();
    unggahBerhasil = true;
    jahitanUnggahFoto = (settings, path, bytes) async {
      if (!unggahBerhasil) return false;
      unggahan.add((path, bytes.length));
      return true;
    };
    jahitanHapusFoto = (settings, path) async {
      hapusan.add(path);
      return true;
    };
    jahitanUnduhFoto = (url) async => _jpegKecil;
  });

  tearDown(() {
    jahitanUnggahFoto = null;
    jahitanHapusFoto = null;
    jahitanUnduhFoto = null;
  });

  test('menu lama tanpa fotoUrl terbaca; field baru round-trip', () {
    final lama = MenuItem.fromJson({
      'id': 'm1',
      'name': 'Kopi',
      'category': 'Kopi',
      'price': 10000,
      'color': 0xFF8D6E63,
      'iconIndex': 0,
      'imagePath': '/data/lama/menu_foto/m1.jpg',
    });
    expect(lama.fotoUrl, isNull);
    expect(lama.fotoKotor, isFalse);
    final baru = _menu('m2', imagePath: '/x/m2.jpg', fotoUrl: 'https://c/storage/v1/object/public/avoera-foto/usaha-tes/m2.jpg?v=7', fotoKotor: true);
    final pulih = MenuItem.fromJson(baru.toJson());
    expect(pulih.fotoUrl, baru.fotoUrl);
    expect(pulih.fotoKotor, isTrue);
    expect(versiDariUrlFoto(pulih.fotoUrl), 7);
  });

  test('unggah foto baru + migrasi foto lama; alamat asing dibiarkan', () async {
    final berkasBaru = File('${tmp.path}/baru.jpg')..writeAsBytesSync(_jpegKecil);
    final berkasLama = File('${tmp.path}/lama.jpg')..writeAsBytesSync(_jpegKecil);
    final menus = [
      _menu('baru', imagePath: berkasBaru.path, fotoKotor: true),
      // Migrasi: foto sebelum v0.58.0, belum ada fotoUrl.
      _menu('lama', imagePath: berkasLama.path),
      // Alamat perangkat lain: berkas tidak ada di sini.
      _menu('asing', imagePath: '/data/perangkat-lain/menu_foto/asing.jpg'),
      // Sudah di awan dan tidak berubah: tidak diunggah ulang.
      _menu('aman', imagePath: berkasLama.path, fotoUrl: 'https://contoh.supabase.co/storage/v1/object/public/avoera-foto/usaha-tes/aman.jpg?v=3'),
    ];
    final hasil = await prosesAntreanFoto(settings: _pengaturan(), menus: menus, capVersi: () => 12345);
    expect(hasil.terunggah, 2);
    expect(hasil.berubah, isTrue);
    expect(unggahan.map((u) => u.$1), containsAll(['usaha-tes/baru.jpg', 'usaha-tes/lama.jpg']));
    expect(menus[0].fotoUrl, 'https://contoh.supabase.co/storage/v1/object/public/avoera-foto/usaha-tes/baru.jpg?v=12345');
    expect(menus[0].fotoKotor, isFalse);
    expect(menus[1].fotoUrl, contains('usaha-tes/lama.jpg?v=12345'));
    // Asing: tidak diunggah, data utuh.
    expect(menus[2].fotoUrl, isNull);
    expect(menus[2].imagePath, '/data/perangkat-lain/menu_foto/asing.jpg');
    // Aman: tidak disentuh.
    expect(menus[3].fotoUrl, contains('?v=3'));
  });

  test('offline: penanda tetap menyala, pulih lalu terunggah', () async {
    final berkas = File('${tmp.path}/offline.jpg')..writeAsBytesSync(_jpegKecil);
    final menus = [_menu('off', imagePath: berkas.path, fotoKotor: true)];
    unggahBerhasil = false;
    var hasil = await prosesAntreanFoto(settings: _pengaturan(), menus: menus);
    expect(hasil.terunggah, 0);
    expect(menus.single.fotoKotor, isTrue);
    expect(menus.single.fotoUrl, isNull);
    unggahBerhasil = true;
    hasil = await prosesAntreanFoto(settings: _pengaturan(), menus: menus);
    expect(hasil.terunggah, 1);
    expect(menus.single.fotoKotor, isFalse);
    expect(menus.single.fotoUrl, isNotNull);
  });

  test('ganti foto cap versi berubah; hapus foto objek dihapus', () async {
    final berkas = File('${tmp.path}/ganti.jpg')..writeAsBytesSync(_jpegKecil);
    final m = _menu('ganti',
        imagePath: berkas.path,
        fotoUrl: 'https://contoh.supabase.co/storage/v1/object/public/avoera-foto/usaha-tes/ganti.jpg?v=100',
        fotoKotor: true);
    await prosesAntreanFoto(settings: _pengaturan(), menus: [m], capVersi: () => 200);
    expect(m.fotoUrl, contains('?v=200'));
    expect(unggahan.single.$1, 'usaha-tes/ganti.jpg');
    // Hapus foto di editor: imagePath + fotoUrl kosong,
    // penanda kotor menyala.
    m.imagePath = null;
    m.fotoUrl = null;
    m.fotoKotor = true;
    final hasil = await prosesAntreanFoto(settings: _pengaturan(), menus: [m]);
    expect(hapusan, ['usaha-tes/ganti.jpg']);
    expect(m.fotoKotor, isFalse);
    expect(m.fotoUrl, isNull);
    expect(hasil.berubah, isTrue);
  });

  test('logo usaha: unggah + URL ikut payload sinkron, penanda kotor tidak', () async {
    final berkas = File('${tmp.path}/logo.jpg')..writeAsBytesSync(_jpegKecil);
    final s = _pengaturan()
      ..businessPhotoPath = berkas.path
      ..businessPhotoKotor = true;
    final hasil = await prosesAntreanFoto(settings: s, menus: const [], capVersi: () => 999);
    expect(hasil.terunggah, 1);
    expect(unggahan.single.$1, 'usaha-tes/logo.jpg');
    expect(s.businessPhotoUrl, 'https://contoh.supabase.co/storage/v1/object/public/avoera-foto/usaha-tes/logo.jpg?v=999');
    expect(s.businessPhotoKotor, isFalse);
    final payload = pengaturanAmanUntukTes(s);
    expect(payload['businessPhotoUrl'], s.businessPhotoUrl);
    expect(payload.containsKey('businessPhotoPath'), isFalse);
    expect(payload.containsKey('businessPhotoKotor'), isFalse);
    // Hapus logo: objek dihapus, URL kosong.
    s.businessPhotoPath = null;
    s.businessPhotoUrl = null;
    s.businessPhotoKotor = true;
    await prosesAntreanFoto(settings: s, menus: const []);
    expect(hapusan, ['usaha-tes/logo.jpg']);
    expect(s.businessPhotoKotor, isFalse);
  });

  testWidgets('perangkat lain: fotoUrl tanpa berkas lokal mengunduh ke cache lalu tampil', (tester) async {
    final m = _menu('jauh',
        imagePath: '/data/perangkat-lain/menu_foto/jauh.jpg',
        fotoUrl: 'https://contoh.supabase.co/storage/v1/object/public/avoera-foto/usaha-tes/jauh.jpg?v=55');
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: MenuThumb(menu: m, size: 64))));
    // Unduh + tulis cache adalah IO asli: beri waktu nyata.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump();
    expect(find.byType(Image), findsOneWidget);
    expect(cacheFotoAda(kunciCacheFotoMenu(m)), isNotNull);
  });

  testWidgets('unduh gagal: ikon tampil, tidak crash', (tester) async {
    jahitanUnduhFoto = (url) async => null;
    final m = _menu('gagal',
        fotoUrl: 'https://contoh.supabase.co/storage/v1/object/public/avoera-foto/usaha-tes/gagal.jpg?v=56');
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: MenuThumb(menu: m, size: 64))));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(Image), findsNothing);
    expect(find.byIcon(m.icon), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('logo dari unduhan tampil di perangkat lain', (tester) async {
    const url = 'https://contoh.supabase.co/storage/v1/object/public/avoera-foto/usaha-tes/logo.jpg?v=77';
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: FotoAwanTampil(
          kunciCache: kunciCacheLogo(url),
          pathLokal: null,
          url: url,
          fallback: const Icon(Ikon.storefront),
          width: 52,
          height: 52,
        ),
      ),
    ));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump();
    expect(find.byType(Image), findsOneWidget);
  });
}
