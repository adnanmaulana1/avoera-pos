import 'data.dart';

/// Desain struk thermal + printer pilihannya (v0.15.0,
/// permintaan Adnan 2026-11-17: tombol struk dengan pratinjau,
/// desain struk yang bisa diatur, dan cetak ke printer
/// thermal Bluetooth). Tersimpan LOKAL di perangkat.
class DesainStruk {
  DesainStruk({
    this.tampilAlamat = true,
    this.tampilTelepon = true,
    this.tampilTamu = true,
    this.teksHeader = '',
    this.teksFooter = 'Terima kasih sudah berkunjung!',
    this.teksTambahan = '',
    this.lebarKertas = 58,
    this.namaPrinter = '',
    this.idPrinter = '',
  });

  bool tampilAlamat;
  bool tampilTelepon;

  /// Baris jumlah tamu tampil di struk (bila transaksi
  /// mencatatnya).
  bool tampilTamu;

  /// Teks bebas di bawah nama usaha (slogan dsb.).
  String teksHeader;

  /// Teks penutup struk.
  String teksFooter;

  /// Teks tambahan paling bawah (WiFi, Instagram, dsb.).
  String teksTambahan;

  /// Lebar kertas printer: 58 atau 80 (mm).
  int lebarKertas;

  /// Printer thermal terpilih (kosong = belum diatur).
  String namaPrinter;
  String idPrinter;

  bool get printerSiap => idPrinter.isNotEmpty;

  /// Jumlah karakter per baris untuk lebar kertas ini
  /// (huruf standar ESC/POS: 58mm ≈ 32, 80mm ≈ 48).
  int get lebarKarakter => lebarKertas >= 80 ? 48 : 32;

  DesainStruk salin() => DesainStruk(
        tampilAlamat: tampilAlamat,
        tampilTelepon: tampilTelepon,
        tampilTamu: tampilTamu,
        teksHeader: teksHeader,
        teksFooter: teksFooter,
        teksTambahan: teksTambahan,
        lebarKertas: lebarKertas,
        namaPrinter: namaPrinter,
        idPrinter: idPrinter,
      );

  Map<String, dynamic> toJson() => {
        'tampilAlamat': tampilAlamat,
        'tampilTelepon': tampilTelepon,
        'tampilTamu': tampilTamu,
        'teksHeader': teksHeader,
        'teksFooter': teksFooter,
        'teksTambahan': teksTambahan,
        'lebarKertas': lebarKertas,
        'namaPrinter': namaPrinter,
        'idPrinter': idPrinter,
      };

  factory DesainStruk.fromJson(Map<String, dynamic> j) => DesainStruk(
        tampilAlamat: j['tampilAlamat'] as bool? ?? true,
        tampilTelepon: j['tampilTelepon'] as bool? ?? true,
        tampilTamu: j['tampilTamu'] as bool? ?? true,
        teksHeader: j['teksHeader'] as String? ?? '',
        teksFooter: j['teksFooter'] as String? ?? 'Terima kasih sudah berkunjung!',
        teksTambahan: j['teksTambahan'] as String? ?? '',
        lebarKertas: (j['lebarKertas'] as num?)?.toInt() ?? 58,
        namaPrinter: j['namaPrinter'] as String? ?? '',
        idPrinter: j['idPrinter'] as String? ?? '',
      );
}

/// Satu baris struk terstruktur — satu-satunya sumber isi
/// struk; pratinjau layar, teks bagikan, dan perintah ESC/POS
/// printer semuanya dirender dari daftar ini supaya tidak
/// pernah berbeda isi.
class BarisStruk {
  const BarisStruk.teks(this.teks, {this.rata = RataStruk.kiri, this.tebal = false, this.besar = false})
      : kiri = null,
        kanan = null;

  const BarisStruk.pasangan(this.kiri, this.kanan, {this.tebal = false, this.besar = false})
      : teks = null,
        rata = RataStruk.kiri;

  const BarisStruk.pemisah()
      : teks = null,
        kiri = null,
        kanan = null,
        rata = RataStruk.kiri,
        tebal = false,
        besar = false;

  final String? teks;
  final String? kiri;
  final String? kanan;
  final RataStruk rata;
  final bool tebal;
  final bool besar;

  bool get isPemisah => teks == null && kiri == null;
  bool get isPasangan => kiri != null;
}

enum RataStruk { kiri, tengah }

String _dua(int n) => n.toString().padLeft(2, '0');

/// Susun isi struk satu transaksi menurut desain. [namaUsaha]
/// dsb. dari Profil Usaha tersimpan.
List<BarisStruk> susunStruk({
  required TxRecord tx,
  required DesainStruk desain,
  required String namaUsaha,
  required String alamat,
  required String telepon,
  required String branchName,
}) {
  final b = <BarisStruk>[];
  // Nama usaha huruf BIASA tebal (v0.39.0, kata Adnan
  // "rapikan tampilannya"): huruf besar membuatnya patah
  // dua baris dan struk kelihatan tidak beraturan; huruf
  // biasa muat sebaris dan jauh lebih rapi. TOTAL tetap
  // besar — angka yang memang harus menonjol.
  b.add(BarisStruk.teks(namaUsaha.isEmpty ? 'AVOREA POS' : namaUsaha, rata: RataStruk.tengah, tebal: true));
  if (desain.teksHeader.isNotEmpty) b.add(BarisStruk.teks(desain.teksHeader, rata: RataStruk.tengah));
  if (desain.tampilAlamat && alamat.isNotEmpty) b.add(BarisStruk.teks(alamat, rata: RataStruk.tengah));
  if (desain.tampilTelepon && telepon.isNotEmpty) b.add(BarisStruk.teks('Telp $telepon', rata: RataStruk.tengah));
  b.add(const BarisStruk.pemisah());
  b.add(BarisStruk.pasangan(tx.id, '${_dua(tx.at.day)}/${_dua(tx.at.month)}/${tx.at.year} ${_dua(tx.at.hour)}:${_dua(tx.at.minute)}'));
  if (branchName.isNotEmpty) b.add(BarisStruk.pasangan('Cabang', branchName));
  b.add(BarisStruk.pasangan('Metode', tx.method));
  // Rincian campuran (Multi, v0.35.0): tiap bagian tercetak
  // di bawah baris Metode.
  for (final bagian in tx.bagianBayar) {
    if (bagian.jumlah > 0) b.add(BarisStruk.pasangan('  ${bagian.metode}', rupiah(bagian.jumlah)));
  }
  // Jenis pesanan di struk (v0.37.0, permintaan klien:
  // gampang dicek saat pesanan selesai dibuat).
  if (tx.jenis.isNotEmpty) b.add(BarisStruk.pasangan('Jenis', tx.jenis));
  if (tx.namaPelanggan.isNotEmpty) b.add(BarisStruk.pasangan('Atas nama', tx.namaPelanggan));
  if (desain.tampilTamu && tx.tamu > 0) b.add(BarisStruk.pasangan('Jumlah tamu', '${tx.tamu} orang'));
  b.add(const BarisStruk.pemisah());
  if (tx.lines.isNotEmpty) {
    for (final l in tx.lines) {
      b.add(BarisStruk.teks(l.nama, tebal: true));
      if (l.keterangan.isNotEmpty) b.add(BarisStruk.teks('  ${l.keterangan}'));
      final hargaSatuan = l.qty > 0 ? (l.total / l.qty).round() : l.total;
      b.add(BarisStruk.pasangan('  ${l.qty} x ${rupiah(hargaSatuan)}', rupiah(l.total)));
    }
  } else {
    b.add(BarisStruk.pasangan('Jumlah item', '${tx.items} item'));
    b.add(const BarisStruk.teks('(rincian item tidak tercatat)'));
  }
  b.add(const BarisStruk.pemisah());
  b.add(BarisStruk.pasangan('Subtotal', rupiah(tx.subtotal)));
  if (tx.service > 0) b.add(BarisStruk.pasangan('Biaya layanan', rupiah(tx.service)));
  if (tx.tax > 0) b.add(BarisStruk.pasangan('Pajak', rupiah(tx.tax)));
  if (tx.diskon > 0) b.add(BarisStruk.pasangan('Diskon${tx.promoNama.isNotEmpty ? ' (${tx.promoNama})' : ''}', '-${rupiah(tx.diskon)}'));
  b.add(BarisStruk.pasangan('TOTAL', rupiah(tx.total), tebal: true, besar: true));
  b.add(BarisStruk.pasangan('Status', tx.status));
  b.add(const BarisStruk.pemisah());
  if (desain.teksFooter.isNotEmpty) b.add(BarisStruk.teks(desain.teksFooter, rata: RataStruk.tengah));
  if (desain.teksTambahan.isNotEmpty) b.add(BarisStruk.teks(desain.teksTambahan, rata: RataStruk.tengah));
  return b;
}

/// Susun isi LAPORAN TUTUP KASIR satu sesi (v0.44.0) —
/// dicetak dari lembar sukses "Kasir Ditutup". Angka diambil
/// dari [ringkasan] yang sama dengan lembar Tutup Kasir
/// (satu sumber: ringkasSesi di data.dart), rekonsiliasi
/// laci dari kolom tutup [sesi]. Dirender lewat pipa yang
/// sama persis dengan struk transaksi: BarisStruk →
/// strukKeEscPos → PrinterTermal.
List<BarisStruk> susunLaporanTutupKasir({
  required SesiKasir sesi,
  required RingkasanSesi ringkasan,
  required DesainStruk desain,
  required String namaUsaha,
  required String alamat,
  required String telepon,
  required String branchName,
}) {
  String tglJam(DateTime t) => '${_dua(t.day)}/${_dua(t.month)}/${t.year} ${_dua(t.hour)}:${_dua(t.minute)}';
  final b = <BarisStruk>[];
  b.add(BarisStruk.teks(namaUsaha.isEmpty ? 'AVOREA POS' : namaUsaha, rata: RataStruk.tengah, tebal: true));
  if (desain.teksHeader.isNotEmpty) b.add(BarisStruk.teks(desain.teksHeader, rata: RataStruk.tengah));
  if (desain.tampilAlamat && alamat.isNotEmpty) b.add(BarisStruk.teks(alamat, rata: RataStruk.tengah));
  if (desain.tampilTelepon && telepon.isNotEmpty) b.add(BarisStruk.teks('Telp $telepon', rata: RataStruk.tengah));
  b.add(const BarisStruk.pemisah());
  b.add(const BarisStruk.teks('TUTUP KASIR', rata: RataStruk.tengah, tebal: true, besar: true));
  if (branchName.isNotEmpty) b.add(BarisStruk.pasangan('Cabang', branchName));
  b.add(BarisStruk.pasangan('Kasir', sesi.namaKasir.isEmpty ? '-' : sesi.namaKasir));
  b.add(BarisStruk.pasangan('Dibuka', tglJam(sesi.dibukaPada)));
  if (sesi.ditutupPada != null) b.add(BarisStruk.pasangan('Ditutup', tglJam(sesi.ditutupPada!)));
  b.add(const BarisStruk.pemisah());
  b.add(BarisStruk.pasangan('Modal awal', rupiah(sesi.modalAwal)));
  b.add(BarisStruk.pasangan('Penjualan tunai', rupiah(ringkasan.totalTunai)));
  b.add(BarisStruk.pasangan('Penjualan QRIS', rupiah(ringkasan.totalQris)));
  final lainnya = ringkasan.totalPenjualan - ringkasan.totalTunai - ringkasan.totalQris;
  if (lainnya > 0) b.add(BarisStruk.pasangan('Penjualan lainnya', rupiah(lainnya)));
  b.add(BarisStruk.pasangan('TOTAL PENJUALAN', rupiah(ringkasan.totalPenjualan), tebal: true));
  b.add(BarisStruk.pasangan('Transaksi', '${ringkasan.jumlahTransaksi} transaksi'));
  if (ringkasan.totalDiskon > 0) b.add(BarisStruk.pasangan('Diskon diberikan', rupiah(ringkasan.totalDiskon)));
  b.add(const BarisStruk.pemisah());
  final seharusnya = sesi.tunaiSeharusnya(ringkasan);
  final sel = sesi.selisih(ringkasan);
  b.add(BarisStruk.pasangan('Pengeluaran dari laci', rupiah(sesi.pengeluaranLaci ?? 0)));
  b.add(BarisStruk.pasangan('Seharusnya di laci', rupiah(seharusnya)));
  b.add(BarisStruk.pasangan('Hitung fisik', rupiah(sesi.tunaiFisik ?? 0)));
  b.add(BarisStruk.pasangan('Selisih laci', sel == 0 ? 'Pas' : (sel > 0 ? 'Lebih ${rupiah(sel)}' : 'Kurang ${rupiah(-sel)}'), tebal: true));
  // QRIS ikut terkalkulasi (v0.59.0): potongan, bersih
  // masuk rekening, dan total keseluruhan.
  if (ringkasan.totalQris > 0 || (sesi.potonganQris ?? 0) > 0) {
    b.add(const BarisStruk.pemisah());
    b.add(BarisStruk.pasangan('Potongan QRIS', rupiah(sesi.potonganQris ?? 0)));
    b.add(BarisStruk.pasangan('QRIS bersih', rupiah(sesi.qrisBersih(ringkasan))));
    b.add(BarisStruk.pasangan('TOTAL KESELURUHAN', rupiah(sesi.totalKeseluruhan(ringkasan)), tebal: true));
  }
  if (sesi.catatan.isNotEmpty) {
    b.add(const BarisStruk.pemisah());
    b.add(BarisStruk.teks('Catatan: ${sesi.catatan}'));
  }
  b.add(const BarisStruk.pemisah());
  if (desain.teksFooter.isNotEmpty) b.add(BarisStruk.teks(desain.teksFooter, rata: RataStruk.tengah));
  if (desain.teksTambahan.isNotEmpty) b.add(BarisStruk.teks(desain.teksTambahan, rata: RataStruk.tengah));
  return b;
}

/// Bungkus teks ke beberapa baris selebar [lebar] karakter.
List<String> bungkusTeks(String teks, int lebar) {
  final hasil = <String>[];
  for (final kata in teks.split(' ')) {
    if (hasil.isEmpty || (hasil.last.length + 1 + kata.length) > lebar) {
      hasil.add(kata);
    } else {
      hasil[hasil.length - 1] = '${hasil.last} $kata';
    }
  }
  return hasil.isEmpty ? [''] : hasil;
}

String _rataTengah(String teks, int lebar) {
  if (teks.length >= lebar) return teks;
  final kiri = (lebar - teks.length) ~/ 2;
  return '${' ' * kiri}$teks';
}

String _pasanganKeTeks(String kiri, String kanan, int lebar) {
  if (kiri.length + 1 + kanan.length <= lebar) {
    return '$kiri${' ' * (lebar - kiri.length - kanan.length)}$kanan';
  }
  // Tidak muat satu baris: kiri di baris sendiri, kanan di
  // baris berikutnya rata kanan.
  final kananBaris = '${' ' * (lebar - kanan.length)}$kanan';
  return '$kiri\n$kananBaris';
}

/// Satu baris teks hasil susunan struk + penanda gaya
/// asalnya (untuk pratinjau yang setia).
typedef BarisTeksStruk = ({String teks, bool besar, bool tebal});

/// Susun struk menjadi baris-baris teks dengan tata letak
/// yang SAMA PERSIS dengan yang dikirim ke printer
/// (v0.33.0, keluhan klien: pratinjau beda dari hasil
/// cetak). Baris "besar" di printer memakai huruf dobel
/// lebar, jadi lebar efektifnya separuh — bungkus &
/// pasangan dihitung pada lebar itu, bukan lebar penuh.
List<BarisTeksStruk> strukKeBarisTeks(List<BarisStruk> baris, int lebar) {
  final out = <BarisTeksStruk>[];
  for (final b in baris) {
    final lebarEfektif = b.besar ? lebar ~/ 2 : lebar;
    if (b.isPemisah) {
      out.add((teks: '-' * lebar, besar: false, tebal: false));
    } else if (b.isPasangan) {
      for (final potong in _pasanganKeTeks(b.kiri!, b.kanan!, lebarEfektif).split('\n')) {
        out.add((teks: potong, besar: b.besar, tebal: b.tebal));
      }
    } else {
      for (final potong in bungkusTeks(b.teks!, lebarEfektif)) {
        out.add((teks: b.rata == RataStruk.tengah ? _rataTengah(potong, lebarEfektif) : potong, besar: b.besar, tebal: b.tebal));
      }
    }
  }
  return out;
}

/// Render struk sebagai teks polos (untuk dibagikan).
String strukKeTeks(List<BarisStruk> baris, int lebar) => strukKeBarisTeks(baris, lebar).map((b) => b.teks).join('\n');

/// Bersihkan teks untuk printer thermal: printer hanya paham
/// ASCII dasar — aksen & tanda baca khusus diganti padanan
/// terdekatnya supaya tidak tercetak sebagai kotak.
String teksAmanPrinter(String s) => s
    .replaceAll('·', '-')
    .replaceAll('—', '-')
    .replaceAll('–', '-')
    .replaceAll('‘', "'")
    .replaceAll('’', "'")
    .replaceAll('“', '"')
    .replaceAll('”', '"')
    .replaceAll('…', '...')
    .replaceAll('Rp', 'Rp')
    .split('')
    .map((c) => c.codeUnitAt(0) < 128 ? c : '?')
    .join();

/// Render struk sebagai perintah ESC/POS siap kirim ke
/// printer thermal Bluetooth: inisialisasi, per baris dengan
/// rata/tebal/ukuran sesuai susunan, umpan kertas, potong.
List<int> strukKeEscPos(List<BarisStruk> baris, int lebar) {
  final out = <int>[];
  void perintah(List<int> b) => out.addAll(b);
  void tulis(String s) => out.addAll(teksAmanPrinter(s).codeUnits);

  perintah([0x1B, 0x40]); // ESC @ — inisialisasi
  perintah([0x1B, 0x32]); // ESC 2 — jarak baris bawaan (jaga-jaga: sebagian printer murah menyimpan jarak baris rapat dari aplikasi lain)
  perintah([0x1B, 0x74, 0x00]); // code page PC437 (ASCII aman)
  for (final b in baris) {
    if (b.isPemisah) {
      perintah([0x1B, 0x61, 0x00, 0x1B, 0x45, 0x00, 0x1D, 0x21, 0x00]);
      tulis('-' * lebar);
      perintah([0x0A]);
      continue;
    }
    // Rata: 0 kiri, 1 tengah.
    perintah([0x1B, 0x61, b.isPasangan || b.rata == RataStruk.kiri ? 0x00 : 0x01]);
    // Tebal: ESC E 1/0. Ukuran: GS ! — 0x11 = dobel lebar+tinggi.
    perintah([0x1B, 0x45, b.tebal ? 0x01 : 0x00]);
    perintah([0x1D, 0x21, b.besar ? 0x11 : 0x00]);
    final lebarEfektif = b.besar ? lebar ~/ 2 : lebar;
    if (b.isPasangan) {
      tulis(_pasanganKeTeks(teksAmanPrinter(b.kiri!), teksAmanPrinter(b.kanan!), lebarEfektif));
    } else {
      var pertama = true;
      for (final potong in bungkusTeks(teksAmanPrinter(b.teks!), lebarEfektif)) {
        if (!pertama) perintah([0x0A]);
        pertama = false;
        tulis(potong);
      }
    }
    perintah([0x0A]);
  }
  perintah([0x1B, 0x45, 0x00, 0x1D, 0x21, 0x00]);
  perintah([0x0A, 0x0A, 0x0A]);
  perintah([0x1D, 0x56, 0x01]); // GS V 1 — potong sebagian
  return out;
}
