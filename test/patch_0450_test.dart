// Patch v0.45.0 — Tutup Kasir MASIH dilaporkan gagal
// (2026-12-10, sesudah v0.41.0-v0.44.0) dan tombolnya tidak
// berubah.
//
// Akar yang tersisa: sinkron berkala jalan tiap 45 detik.
// Bila sesi ditutup SELAGI satu sinkron sedang terbang,
// hasil gabungan sinkron itu dihitung dari potret sebelum
// penutupan — shell menerapkannya begitu selesai dan sesi
// jadi TERBUKA lagi. Sinkron pengganti dari penutupan
// gugur karena _syncNow menolak berjalan saat sinkron lain
// ditandai berjalan.
//
// Obat: penanda generasi data di shell. Hasil sinkron yang
// kembali sesudah data berubah di tengah TIDAK diterapkan;
// sinkron ulang dijadwalkan dengan data segar.
//
// Tes di sini memerankan balapan itu persis memakai
// jahitanSinkron: sinkron #2 dibiarkan terbang, kasir
// ditutup di tengahnya, lalu sinkron #2 "pulang" membawa
// potret lama (sesi masih terbuka). Sesudah itu tombol di
// kepala Kasir HARUS sudah berubah jadi "Buka Kasir".
//
// Sekalian: tombol kepala Kasir kini berubah mengikuti
// keadaan sesi (permintaan Adnan: "button-nya harusnya
// berubah") — terbuka: Tutup Kasir; tertutup: Buka Kasir.

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:avoera_pos/data.dart';
import 'package:avoera_pos/main.dart';
import 'package:avoera_pos/sync.dart';
import 'package:avoera_pos/widgets.dart';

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

SesiKasir _sesiUji({required bool terbuka}) => SesiKasir(
      id: 's-uji-1',
      branchId: 'c1',
      dibukaPada: DateTime(2026, 12, 10, 8),
      modalAwal: 200000,
      namaKasir: 'Uji',
      ditutupPada: terbuka ? null : DateTime(2026, 12, 10, 12),
      tunaiFisik: terbuka ? null : 300000,
      pengeluaranLaci: terbuka ? null : 0,
    );

HasilSinkron _hasil({required bool sesiTerbuka}) => HasilSinkron(
      menus: const [],
      ingredients: const [],
      branches: [Branch(id: 'c1', name: 'Cabang Utama')],
      transactions: const [],
      pengaturanServer: null,
      ringkasan: 'Sinkron uji',
      rincian: [StatusTabel(kunci: 'extras', label: 'Data Lainnya', berhasil: true, jumlah: 1)],
      dikenalBaru: const {},
      extras: DataEkstra(sesi: [_sesiUji(terbuka: sesiTerbuka)]),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await _muatFont();
  });

  tearDown(() {
    jahitanSinkron = null;
  });

  testWidgets('balapan sinkron: tutup kasir di tengah sinkron terbang TIDAK dibatalkan hasil basi', (tester) async {
    final panggilan = <Completer<HasilSinkron>>[];
    jahitanSinkron = () {
      final c = Completer<HasilSinkron>();
      panggilan.add(c);
      return c.future;
    };
    SharedPreferences.setMockInitialValues({
      'avoera.settings.v1': '{"onboarded":true,"supabaseUrl":"https://uji.supabase.co","supabaseAnonKey":"anon-uji","businessKey":"uji-2026","cloudSyncEnabled":true}',
      'avoera.sesi.v1': '[{"id":"s-uji-1","branchId":"c1","dibukaPada":"2026-12-10T08:00:00.000","modalAwal":200000,"namaKasir":"Uji","ditutupPada":null,"tunaiFisik":null,"pengeluaranLaci":null,"catatan":""}]',
    });
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const KasirFnbApp());
    await tester.pumpAndSettle();
    // Pengingat tutup kasir (v0.50.0): sesi uji dibuka
    // 10 Des (hari sebelumnya) → pengingat muncul menonjol;
    // tunda dengan "Nanti" supaya alur balapan sinkron ini
    // berjalan seperti semula.
    if (find.text('Kasir Belum Ditutup').evaluate().isNotEmpty) {
      await tester.tap(find.text('Nanti'));
      await tester.pumpAndSettle();
    }
    // Sinkron awal aplikasi memanggil jahitan — selesaikan
    // dengan keadaan awal (sesi terbuka).
    expect(panggilan, isNotEmpty, reason: 'sinkron awal harus memanggil jahitan');
    panggilan[0].complete(_hasil(sesiTerbuka: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Ke halaman Kasir lewat sidebar (tampilan lebar).
    await tester.tap(find.widgetWithText(ListTile, 'Kasir'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(OutlinedButton, 'Tutup Kasir'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Buka Kasir'), findsNothing);

    // Sinkron berkala (45 detik) mulai terbang — JANGAN
    // diselesaikan dulu; inilah sinkron yang akan "pulang
    // membawa potret lama".
    final jumlahSebelum = panggilan.length;
    await tester.pump(const Duration(seconds: 46));
    expect(panggilan.length, jumlahSebelum + 1, reason: 'sinkron berkala harus mulai terbang');
    final terbang = panggilan.last;

    // Di tengah sinkron terbang: kasir menutup sesi.
    await tester.tap(find.widgetWithText(OutlinedButton, 'Tutup Kasir'));
    await tester.pumpAndSettle();
    final kolomFisik = find.descendant(of: find.byType(BottomSheet), matching: find.byType(TextField)).first;
    await tester.enterText(kolomFisik, '300000');
    await tester.pump();
    await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.widgetWithText(PrimaryButton, 'Tutup Kasir')));
    await tester.pumpAndSettle();
    // Lembar sukses muncul — lewati.
    expect(find.text('Kasir Ditutup'), findsOneWidget);
    await tester.tap(find.text('Lewati'));
    await tester.pumpAndSettle();

    // Sinkron terbang pulang membawa potret LAMA (sesi
    // masih terbuka). Hasil basi ini tidak boleh menimpa
    // penutupan yang baru saja terjadi.
    terbang.complete(_hasil(sesiTerbuka: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.widgetWithText(OutlinedButton, 'Buka Kasir'), findsOneWidget, reason: 'sesudah ditutup, tombol kepala Kasir harus berubah jadi Buka Kasir — hasil sinkron basi tidak boleh membuka sesi lagi');
    expect(find.widgetWithText(OutlinedButton, 'Tutup Kasir'), findsNothing);

    // Sinkron ulang yang dijadwalkan obat harus benar-benar
    // datang dan menerapkan keadaan tertutup dengan bersih.
    final jumlahSebelum2 = panggilan.length;
    await tester.pump(const Duration(seconds: 3));
    expect(panggilan.length, jumlahSebelum2 + 1, reason: 'sinkron ulang harus dijadwalkan sesudah hasil basi dibuang');
    panggilan.last.complete(_hasil(sesiTerbuka: false));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.widgetWithText(OutlinedButton, 'Buka Kasir'), findsOneWidget);
  });
}
