// Tes v0.32.1 — gerbang izin printer (kejadian di HP Adnan
// 2026-12-04: semua izin yang tampil sudah diberikan, tapi
// aplikasi tetap bilang izin Bluetooth belum diberikan).
// Akarnya: izin Lokasi dituntut ikut, padahal di Android 12+
// izin itu tidak bisa diberikan ke aplikasi ini. Keputusan
// murni pesanIzinDari kini hanya menilai dua izin Bluetooth.
import 'package:avoera_pos/printer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:permission_handler/permission_handler.dart';

void main() {
  test('kedua izin Bluetooth diberikan → siap (null), lokasi tidak dinilai', () {
    expect(
      PrinterTermal.pesanIzinDari({
        Permission.bluetoothScan: PermissionStatus.granted,
        Permission.bluetoothConnect: PermissionStatus.granted,
        // Lokasi ditolak pun tidak menghalangi lagi.
        Permission.locationWhenInUse: PermissionStatus.permanentlyDenied,
      }),
      isNull,
    );
  });

  test('izin memindai kurang → pesan menyebutnya', () {
    final pesan = PrinterTermal.pesanIzinDari({
      Permission.bluetoothScan: PermissionStatus.denied,
      Permission.bluetoothConnect: PermissionStatus.granted,
    });
    expect(pesan, contains('memindai Bluetooth'));
    expect(pesan, contains('Perangkat di sekitar'));
  });

  test('izin menyambung kurang → pesan menyebutnya', () {
    final pesan = PrinterTermal.pesanIzinDari({
      Permission.bluetoothScan: PermissionStatus.granted,
      Permission.bluetoothConnect: PermissionStatus.permanentlyDenied,
    });
    expect(pesan, contains('menyambung Bluetooth'));
  });

  test('hasil kosong → dianggap belum diberikan', () {
    expect(PrinterTermal.pesanIzinDari({}), isNotNull);
  });
}
