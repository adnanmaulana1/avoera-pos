import 'dart:math' as math;

/// Logika Kode Usaha untuk layar masuk install pertama
/// (v0.54.0): payload QR, parse hasil pindai, normalisasi
/// isian manual, dan pembuatan kode usaha baru. Fungsi
/// murni — bisa dites tanpa jaringan/kamera.

/// Awalan payload QR Kode Usaha. Penanda ini yang membuat
/// pemindai bisa menolak QR asing (QR pembayaran, tautan,
/// dll.) alih-alih memperlakukannya sebagai kode usaha.
const awalanQrKodeUsaha = 'avoera:';

/// Payload QR yang ditampilkan perangkat Owner untuk
/// dipindai perangkat baru.
String payloadQrKodeUsaha(String kode) => '$awalanQrKodeUsaha${kode.trim().toLowerCase()}';

final _polaKodeUsaha = RegExp(r'^[a-z0-9][a-z0-9-]{2,63}$');

/// Kode usaha sah bentuknya? Huruf kecil, angka, dan tanda
/// hubung; diawali huruf/angka; 3–64 karakter.
bool kodeUsahaSah(String kode) => _polaKodeUsaha.hasMatch(kode);

/// Parse hasil pindai QR menjadi Kode Usaha. Null = bukan
/// QR Avorea (asing / rusak) dan harus ditolak pemindai.
String? parseQrKodeUsaha(String? mentah) {
  if (mentah == null) return null;
  final teks = mentah.trim();
  if (!teks.toLowerCase().startsWith(awalanQrKodeUsaha)) return null;
  final kode = teks.substring(awalanQrKodeUsaha.length).trim().toLowerCase();
  return kodeUsahaSah(kode) ? kode : null;
}

/// Normalisasi isian manual Kode Usaha: menerima kode
/// mentah maupun payload QR yang ditempel utuh. Null =
/// bentuknya tidak sah.
String? normalisasiKodeUsaha(String mentah) {
  final teks = mentah.trim();
  if (teks.toLowerCase().startsWith(awalanQrKodeUsaha)) {
    return parseQrKodeUsaha(teks);
  }
  final kode = teks.toLowerCase().replaceAll(RegExp(r'\s+'), '-');
  return kodeUsahaSah(kode) ? kode : null;
}

/// Buat Kode Usaha baru dari nama usaha: slug ramah dibaca
/// + akhiran acak 4 karakter (mis. `kopi-senja-x7k2`).
/// Keunikan di awan diperiksa pemanggil; bila tabrakan,
/// panggil lagi untuk akhiran lain.
String buatKodeUsaha(String namaUsaha, {math.Random? acak}) {
  final r = acak ?? math.Random.secure();
  var slug = namaUsaha
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'-+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  if (slug.isEmpty) slug = 'usaha';
  if (slug.length > 24) {
    slug = slug.substring(0, 24).replaceAll(RegExp(r'-+$'), '');
  }
  // Huruf/angka yang tidak membingungkan saat dibaca keras
  // atau diketik ulang (tanpa 0/o, 1/l/i).
  const abjad = 'abcdefghjkmnpqrstuvwxyz23456789';
  final akhiran = String.fromCharCodes([
    for (var i = 0; i < 4; i++) abjad.codeUnitAt(r.nextInt(abjad.length)),
  ]);
  return '$slug-$akhiran';
}
