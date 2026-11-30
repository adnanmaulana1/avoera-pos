// Tes v0.28.0 (diminta Adnan: unduh pembaruan harus
// paralel, memakai notifikasi, dan berjalan di latar
// belakang): format angka unduhan, peta status dari sisi
// Android, dialog jalur native (kanal metode + peristiwa
// dimock: mulai terpanggil, progres tampil, selesai →
// pemasang dipanggil), dan cadangan jalur lama bila kanal
// native tidak tersedia.
import 'dart:io';

import 'package:avoera_pos/theme.dart';
import 'package:avoera_pos/update.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('format unduhan: ukuran, kecepatan, sisa waktu', () {
    expect(formatUkuran(-1), '…');
    expect(formatUkuran(512), '512 B');
    expect(formatUkuran(1500), '2 KB');
    expect(formatUkuran(24736293), '24,7 MB');
    expect(formatKecepatan(1500000), '1,5 MB/dtk');
    expect(formatSisaWaktu(45), '±45 dtk');
    expect(formatSisaWaktu(61), '±2 mnt');
  });

  test('StatusUnduh.dariPeta membaca peta sisi Android', () {
    final s = StatusUnduh.dariPeta({'fase': 'mengunduh', 'diterima': 50, 'total': 200, 'kecepatan': 10, 'kode': 71, 'path': null, 'pesan': null});
    expect(s.fase, 'mengunduh');
    expect(s.persen, 0.25);
    expect(s.kode, 71);
    final kosong = StatusUnduh.dariPeta({});
    expect(kosong.fase, 'menganggur');
    expect(kosong.persen, isNull);
  });

  group('DialogUnduhUpdate jalur native', () {
    const kanalMetode = MethodChannel('avoera/update');
    const kanalPeristiwa = EventChannel('avoera/update-events');
    final info = InfoUpdate(kode: 71, nama: '0.28.0', urlApk: 'https://contoh.invalid/avoera.apk');

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(kanalMetode, null);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockStreamHandler(kanalPeristiwa, null);
    });

    // pumpAndSettle tidak bisa dipakai selama dialog
    // menampilkan LinearProgressIndicator tak tentu
    // (animasi tanpa akhir) — pompa bingkai secukupnya.
    Future<void> pompa(WidgetTester tester, [int kali = 8]) async {
      for (var i = 0; i < kali; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
    }

    testWidgets('mulai terpanggil, progres tampil, selesai memasang', (tester) async {
      MethodCall? panggilanMulai;
      EventChannelMockStreamHandler? penangan;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(kanalMetode, (call) async {
        if (call.method == 'status') {
          return {'fase': 'menganggur', 'diterima': 0, 'total': -1, 'kecepatan': 0, 'kode': -1, 'path': null, 'pesan': null};
        }
        if (call.method == 'mulai') {
          panggilanMulai = call;
          return true;
        }
        return null;
      });
      penangan = EventChannelMockStreamHandler();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockStreamHandler(kanalPeristiwa, penangan);

      File? dipasang;
      await tester.pumpWidget(MaterialApp(
        theme: buildTheme(),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => Center(
              child: ElevatedButton(
                onPressed: () => showDialog<void>(
                  context: ctx,
                  builder: (_) => DialogUnduhUpdate(
                    info: info,
                    pasangFn: (f) async {
                      dipasang = f;
                      return 'dibuka';
                    },
                  ),
                ),
                child: const Text('Buka'),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('Buka'));
      await pompa(tester);
      expect(panggilanMulai?.method, 'mulai');
      expect((panggilanMulai!.arguments as Map)['kode'], 71);
      // Dialog mode native: boleh ditutup, ada Batalkan.
      expect(find.text('Batalkan'), findsOneWidget);
      expect(find.text('Tutup'), findsOneWidget);

      final sink = penangan!.sink;
      expect(sink, isNotNull);
      sink!.success({'fase': 'mengunduh', 'diterima': 12368365, 'total': 24736293, 'kecepatan': 1500000, 'kode': 71, 'path': null, 'pesan': null});
      await pompa(tester);
      expect(find.textContaining('Mengunduh… 50%'), findsOneWidget);
      expect(find.textContaining('12,4 MB dari 24,7 MB'), findsOneWidget);

      sink.success({'fase': 'selesai', 'diterima': 24736293, 'total': 24736293, 'kecepatan': 0, 'kode': 71, 'path': '/tmp/avoera-71.apk', 'pesan': null});
      await pompa(tester);
      expect(dipasang?.path, '/tmp/avoera-71.apk');
      expect(find.byType(DialogUnduhUpdate), findsNothing);
    });

    testWidgets('kanal native tidak ada: jatuh ke jalur lama, gagal dengan pesan lama', (tester) async {
      // Tanpa mock kanal sama sekali: panggilan native
      // tidak pernah dijawab → batas waktu status (3 dtk)
      // + mulai (5 dtk) dalam waktu palsu → dialog jatuh ke
      // unduhApk Dart. HTTP dipalsukan di level HttpOverrides
      // (jawaban 400 serba-Future.value) karena HttpClient
      // tiruan bawaan flutter_test tidak selesai di dalam
      // dialog berzona async palsu.
      HttpOverrides.global = _HttpPalsu();
      addTearDown(() => HttpOverrides.global = null);
      await tester.pumpWidget(MaterialApp(
        theme: buildTheme(),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => Center(
              child: ElevatedButton(
                onPressed: () => showDialog<void>(context: ctx, builder: (_) => DialogUnduhUpdate(info: info, pasangFn: (f) async => 'dibuka')),
                child: const Text('Buka'),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('Buka'));
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(find.textContaining('Unduhan gagal. Periksa koneksi internet'), findsOneWidget);
      expect(find.text('Batalkan'), findsNothing);
    });
  });
}

/// HttpClient palsu serba Future.value: semua permintaan
/// dijawab 400 (unduhApk membacanya sebagai gagal).
class _HttpPalsu extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _KlienPalsu();
}

class _KlienPalsu extends Fake implements HttpClient {
  @override
  Future<HttpClientRequest> getUrl(Uri url) async => _PermintaanPalsu();

  @override
  void close({bool force = false}) {}
}

class _PermintaanPalsu extends Fake implements HttpClientRequest {
  @override
  Future<HttpClientResponse> close() async => _ResponsPalsu();
}

class _ResponsPalsu extends Fake implements HttpClientResponse {
  @override
  int get statusCode => 400;

  @override
  int get contentLength => -1;
}

/// Penangan aliran mock untuk EventChannel: menangkap
/// EventSink supaya tes bisa mengirim peristiwa status
/// unduhan seperti sisi Android asli.
class EventChannelMockStreamHandler extends MockStreamHandler {
  MockStreamHandlerEventSink? sink;

  @override
  void onListen(Object? arguments, MockStreamHandlerEventSink events) {
    sink = events;
  }

  @override
  void onCancel(Object? arguments) {
    sink = null;
  }
}
