import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:avoera_pos/ikon.dart';

// ---------- Info aplikasi (satu sumber: popup Info Aplikasi, kaki sidebar) ----------
// appVersion WAJIB sama dengan angka di depan '+' pada version di pubspec.yaml.
const appName = 'Avorea POS';
const appVersion = '0.62.2';

/// Nomor build aplikasi — WAJIB sama dengan angka sesudah '+'
/// pada version di pubspec.yaml. Dipakai fitur pembaruan dalam
/// aplikasi (lib/update.dart) untuk membandingkan dengan versi
/// terbaru di server.
const appBuild = 111;

// ---------- Pengaturan (tersimpan permanen) ----------
class AppSettings {
  AppSettings({
    this.businessName = 'Avorea Cafe & Resto',
    this.businessAddress = 'Jl. Merdeka No. 10, Polewali Mandar',
    this.businessPhone = '0812-3456-7890',
    this.servicePercent = 5,
    this.taxPercent = 10,
    this.batasMarginTipis = 50,
    this.batasMarginCukup = 65,
    this.targetMargin = 65,
    this.versiAmbangMargin = 0,
    this.kitchenEnabled = true,
    List<Branch>? branches,
    this.activeBranchId = 'c1',
    this.pinHash = '',
    this.onboarded = false,
    this.supabaseUrl = '',
    this.supabaseAnonKey = '',
    this.businessKey = '',
    this.lastSyncLabel = '',
    this.backendBawaanDitanam = false,
    this.cloudSyncEnabled = true,
    this.businessPhotoPath,
    this.businessPhotoUrl,
    this.businessPhotoKotor = false,
    // Bawaan pemasangan pertama = TERANG (permintaan Adnan
    // 2026-11-14). Pilihan yang sudah tersimpan tidak ditimpa.
    this.modeTema = 'terang',
    Map<String, Map<String, int>>? warnaTema,
    List<String>? menuCategories,
    List<String>? cabangTerhapus,
    List<String>? txTerhapus,
    List<String>? bahanTerhapus,
    List<String>? menuTerhapus,
    List<String>? pengeluaranTerhapus,
    Map<String, String>? diubahPadaBagian,
  })  : branches = branches ?? [Branch(id: 'c1', name: 'Cabang Utama')],
        menuCategories = menuCategories ?? [],
        cabangTerhapus = cabangTerhapus ?? [],
        txTerhapus = txTerhapus ?? [],
        bahanTerhapus = bahanTerhapus ?? [],
        menuTerhapus = menuTerhapus ?? [],
        pengeluaranTerhapus = pengeluaranTerhapus ?? [],
        diubahPadaBagian = diubahPadaBagian ?? {},
        warnaTema = warnaTema ?? {'terang': {}, 'gelap': {}};
  String businessName;
  String businessAddress;
  String businessPhone;
  int servicePercent;

  /// Ambang kelas margin untuk menu HPP & Margin (v0.26.0):
  /// margin di bawah [batasMarginTipis] = Tipis, di bawah
  /// [batasMarginCukup] = Cukup, selebihnya Tebal.
  /// [targetMargin] = target persen untuk saran harga.
  /// Ketiganya bisa diatur pengguna dan ikut sinkron.
  int batasMarginTipis;
  int batasMarginCukup;
  int targetMargin;

  /// Penanda migrasi ambang margin v0.30.0 (bawaan lama
  /// 15/30/40 → standar F&B 50/65/65). 0 = belum dimigrasi.
  int versiAmbangMargin;
  int taxPercent;

  /// Dapur juga fitur opsional (permintaan Adnan 2026-11-14):
  /// kedai yang masakannya tidak lewat layar dapur bisa mematikannya
  /// — menu Dapur hilang & pembayaran tidak membuat tiket dapur.
  bool kitchenEnabled;

  /// Multi-cabang + wizard pertama (2026-11-14): daftar cabang,
  /// cabang yang sedang aktif, hash PIN kasir (bukan PIN mentah),
  /// dan penanda wizard pembuka sudah selesai.
  List<Branch> branches;
  String activeBranchId;
  String pinHash;
  bool onboarded;

  /// Sinkronisasi Supabase (permintaan Adnan 2026-11-14 — backend
  /// gratis): alamat proyek + kunci anon + kode usaha bersama.
  /// Kosong = aplikasi murni lokal seperti sebelumnya.
  String supabaseUrl;
  String supabaseAnonKey;
  String businessKey;
  String lastSyncLabel;

  /// Penanda backend bawaan (lib/backend_bawaan.dart) sudah
  /// ditulis ke pengaturan — migrasi sekali jalan saat aplikasi
  /// pertama kali memakai build yang menanam backend.
  bool backendBawaanDitanam;

  /// Pilihan tema tampilan: 'terang' | 'gelap' | 'sistem'.
  String modeTema;

  /// Warna tema kustom per komponen (v0.51.0): peta mode
  /// ('terang'/'gelap') → kunci komponen → nilai ARGB.
  /// Kosong = warna bawaan. Khusus perangkat ini, sama
  /// seperti modeTema — dibuang dari payload sinkron.
  Map<String, Map<String, int>> warnaTema;

  /// Saklar Cloud Sync (permintaan Adnan 2026-11-15): mati =
  /// aplikasi murni lokal, tidak ada sinkron otomatis maupun
  /// manual. Pilihan khusus perangkat ini (tidak disinkronkan).
  bool cloudSyncEnabled;

  /// Foto/logo usaha (permintaan Adnan 2026-11-15): berkas lokal
  /// di folder dokumen aplikasi — cache perangkat ini. Sejak
  /// v0.58.0 logonya ikut sinkron: berkasnya di Supabase
  /// Storage, alamatnya di [businessPhotoUrl] yang tersinkron.
  String? businessPhotoPath;

  /// Alamat logo usaha di awan (v0.58.0, ikut sinkron):
  /// URL publik bucket avoera-foto + penanda versi ?v= supaya
  /// ganti logo tidak tertahan cache CDN. Null = belum ada
  /// logo di awan (perangkat lama tidak mengenal field ini
  /// dan tidak rusak karenanya).
  String? businessPhotoUrl;

  /// Logo lokal baru/diganti dan belum terunggah (v0.58.0).
  /// Khusus perangkat ini — dibuang dari payload sinkron,
  /// unggahan menyusul saat sinkron berikutnya berhasil.
  bool businessPhotoKotor;

  /// Daftar kategori menu yang dikelola pemilik (CRUD kategori,
  /// permintaan Adnan 2026-11-17). Kosong = belum pernah diatur
  /// → pakai [kategoriBawaan]. Daftar EFEKTIF selalu lewat
  /// [kategoriEfektif] supaya kategori yang dipakai menu lama
  /// tidak pernah hilang dari tampilan. Ikut tersinkron lewat
  /// pengaturan (bukan data khusus perangkat).
  List<String> menuCategories;

  /// Id cabang yang SENGAJA dihapus pengguna (fitur Hapus
  /// Cabang v0.24.0). Penanda ini ikut sinkron lewat baris
  /// pengaturan dan hanya boleh bertambah: cabang berpenanda
  /// disaring keluar dari hasil gabungan awan di semua
  /// perangkat dan tidak dipulihkan oleh pemulih cabang yatim,
  /// walau transaksinya masih ada.
  List<String> cabangTerhapus;

  /// Uuid transaksi yang SENGAJA dihapus lewat Reset
  /// Penjualan (v0.61.0, permintaan klien 21 Des 2026).
  /// Penanda ini ikut sinkron lewat baris pengaturan +
  /// baris penanda di avoera_items dan hanya boleh
  /// bertambah: transaksi berpenanda disaring keluar dari
  /// hasil gabungan di semua perangkat dan baris awannya
  /// dihapus, jadi salinan perangkat lain tidak bisa
  /// menghidupkannya lagi. Pola yang sama dengan
  /// [cabangTerhapus].
  List<String> txTerhapus;

  /// Id bahan yang SENGAJA dihapus (v0.62.0). Penanda ini
  /// ikut sinkron lewat pengaturan + baris penanda
  /// avoera_items dan hanya boleh bertambah: bahan
  /// berpenanda disaring keluar dari gabungan semua
  /// perangkat dan baris awannya dihapus, jadi unggahan
  /// perangkat lama tidak menghidupkannya lagi. Pola yang
  /// sama dengan [txTerhapus].
  List<String> bahanTerhapus;

  /// Id menu yang SENGAJA dihapus (v0.62.1). Pola sama
  /// dengan [bahanTerhapus]: ikut sinkron lewat pengaturan
  /// + baris penanda avoera_items, hanya boleh bertambah,
  /// supaya hapus menu menyebar dan salinan perangkat basi
  /// tidak menghidupkannya lagi. Menu yang ditambah lagi
  /// (cap diubahPada lebih baru dari penanda) hidup lagi.
  List<String> menuTerhapus;

  /// Id pengeluaran yang SENGAJA dihapus (v0.62.2, laporan
  /// klien 23 Des: Grab Barang Rp100.000 "ada terus").
  /// Penanda dua lapis seperti [menuTerhapus]: ikut sinkron
  /// lewat pengaturan + baris penanda avoera_items
  /// (`expenses:<id>`), hanya boleh bertambah, supaya
  /// salinan perangkat lama/basi yang mengunggah ulang
  /// barisnya tidak menghidupkan pengeluaran itu lagi.
  List<String> pengeluaranTerhapus;

  /// Cap terakhir tiap BAGIAN pengaturan diubah (v0.62.1):
  /// 'profil' (nama/alamat/telepon/logo), 'kategori',
  /// 'persen' (service/pajak), 'margin', 'dapur', 'pin'.
  /// Penentu pemenang gabungan pengaturan antar perangkat —
  /// sebelum ini pengaturan diunggah utuh sebelum ditarik,
  /// jadi perangkat basi/contoh menimpa profil usaha asli
  /// di awan (insiden 22–23 Des). Kosong = data lama.
  Map<String, String> diubahPadaBagian;

  Branch get activeBranch => branches.firstWhere((b) => b.id == activeBranchId, orElse: () => branches.first);

  Map<String, dynamic> toJson() => {
        'businessName': businessName,
        'businessAddress': businessAddress,
        'businessPhone': businessPhone,
        'servicePercent': servicePercent,
        'batasMarginTipis': batasMarginTipis,
        'batasMarginCukup': batasMarginCukup,
        'targetMargin': targetMargin,
        'versiAmbangMargin': versiAmbangMargin,
        'taxPercent': taxPercent,
        'kitchenEnabled': kitchenEnabled,
        'branches': branches.map((b) => b.toJson()).toList(),
        'activeBranchId': activeBranchId,
        'pinHash': pinHash,
        'onboarded': onboarded,
        'supabaseUrl': supabaseUrl,
        'supabaseAnonKey': supabaseAnonKey,
        'businessKey': businessKey,
        'lastSyncLabel': lastSyncLabel,
        'backendBawaanDitanam': backendBawaanDitanam,
        'modeTema': modeTema,
        'warnaTema': warnaTema,
        'cloudSyncEnabled': cloudSyncEnabled,
        'businessPhotoPath': businessPhotoPath,
        'businessPhotoUrl': businessPhotoUrl,
        'businessPhotoKotor': businessPhotoKotor,
        'menuCategories': menuCategories,
        'cabangTerhapus': cabangTerhapus,
        'txTerhapus': txTerhapus,
        'bahanTerhapus': bahanTerhapus,
        'menuTerhapus': menuTerhapus,
        'pengeluaranTerhapus': pengeluaranTerhapus,
        'diubahPadaBagian': diubahPadaBagian,
      };

  factory AppSettings.fromJson(Map<String, dynamic> j) {
    final s = AppSettings(
        businessName: j['businessName'] as String? ?? 'Avorea Cafe & Resto',
        businessAddress: j['businessAddress'] as String? ?? '',
        businessPhone: j['businessPhone'] as String? ?? '',
        servicePercent: (j['servicePercent'] as num?)?.toInt() ?? 5,
        batasMarginTipis: (j['batasMarginTipis'] as num?)?.toInt() ?? 50,
        batasMarginCukup: (j['batasMarginCukup'] as num?)?.toInt() ?? 65,
        targetMargin: (j['targetMargin'] as num?)?.toInt() ?? 65,
        taxPercent: (j['taxPercent'] as num?)?.toInt() ?? 10,
        // Data lama belum punya kunci ini → dapur tetap aktif.
        kitchenEnabled: j['kitchenEnabled'] as bool? ?? true,
        branches: (j['branches'] as List?)?.map((e) => Branch.fromJson(e as Map<String, dynamic>)).toList(),
        activeBranchId: j['activeBranchId'] as String? ?? 'c1',
        pinHash: j['pinHash'] as String? ?? '',
        onboarded: j['onboarded'] as bool? ?? false,
        supabaseUrl: j['supabaseUrl'] as String? ?? '',
        supabaseAnonKey: j['supabaseAnonKey'] as String? ?? '',
        businessKey: j['businessKey'] as String? ?? '',
        lastSyncLabel: j['lastSyncLabel'] as String? ?? '',
        backendBawaanDitanam: j['backendBawaanDitanam'] as bool? ?? false,
        // Data lama tanpa kunci ini → terang (bawaan baru);
        // nilai yang tersimpan ('terang'/'gelap'/'sistem') utuh.
        modeTema: j['modeTema'] as String? ?? 'terang',
        // Data lama tanpa kunci ini → kosong (warna bawaan).
        warnaTema: _bacaWarnaTema(j['warnaTema']),
        // Data lama belum punya kunci ini → sinkron awan menyala.
        cloudSyncEnabled: j['cloudSyncEnabled'] as bool? ?? true,
        businessPhotoPath: j['businessPhotoPath'] as String?,
        businessPhotoUrl: j['businessPhotoUrl'] as String?,
        businessPhotoKotor: j['businessPhotoKotor'] as bool? ?? false,
        // Data lama belum punya kunci ini → kosong (bawaan).
        menuCategories: (j['menuCategories'] as List?)?.map((e) => e.toString()).toList(),
        cabangTerhapus: (j['cabangTerhapus'] as List?)?.map((e) => e.toString()).toList(),
        txTerhapus: (j['txTerhapus'] as List?)?.map((e) => e.toString()).toList(),
        bahanTerhapus: (j['bahanTerhapus'] as List?)?.map((e) => e.toString()).toList(),
        menuTerhapus: (j['menuTerhapus'] as List?)?.map((e) => e.toString()).toList(),
        pengeluaranTerhapus: (j['pengeluaranTerhapus'] as List?)?.map((e) => e.toString()).toList(),
        diubahPadaBagian: (j['diubahPadaBagian'] as Map?)?.map((k, v) => MapEntry(k.toString(), v.toString())),
        versiAmbangMargin: (j['versiAmbangMargin'] as num?)?.toInt() ?? 0,
      );
  // Migrasi ambang margin (v0.30.0): data yang belum punya
  // penanda DAN masih memakai bawaan lama persis (15/30,
  // target 40) dinaikkan ke standar F&B (50/65, target 65).
  // Nilai yang pernah diubah pemilik tidak disentuh.
  if (s.versiAmbangMargin < 1) {
    if (s.batasMarginTipis == 15 && s.batasMarginCukup == 30) {
      s.batasMarginTipis = 50;
      s.batasMarginCukup = 65;
    }
    if (s.targetMargin == 40) s.targetMargin = 65;
    s.versiAmbangMargin = 1;
  }
  return s;
  }
}

/// Baca peta warna tema dari JSON secara defensif: bentuk
/// apa pun yang tidak dikenal diabaikan, hasil selalu dua
/// mode dengan nilai ARGB int.
Map<String, Map<String, int>> _bacaWarnaTema(Object? mentah) {
  final hasil = <String, Map<String, int>>{'terang': {}, 'gelap': {}};
  if (mentah is! Map) return hasil;
  for (final mode in const ['terang', 'gelap']) {
    final m = mentah[mode];
    if (m is! Map) continue;
    m.forEach((k, v) {
      if (k is String && v is num) hasil[mode]![k] = v.toInt();
    });
  }
  return hasil;
}

String rupiah(int value) {
  // Negatif (laba rugi bisa minus) ditulis -Rp di depan, bukan
  // Rp- — pola yang sama dengan AnimatedRupiah.
  final neg = value < 0;
  final s = value.abs().toString();
  final buf = StringBuffer(neg ? '-Rp' : 'Rp');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
    buf.write(s[i]);
  }
  return buf.toString();
}

/// Harga per satuan dari TOTAL harga beli (v0.62.0):
/// klien memasukkan harga satu pak (Rp750.000 untuk 500
/// cup) sebagai harga per pcs, nilai pembelian meledak
/// 500×. Jalan total: isi totalnya, aplikasi membagi.
/// 0 bila jumlah/total tidak masuk akal.
int hargaPerSatuanDariTotal(int total, double jumlah) {
  if (total <= 0 || jumlah <= 0) return 0;
  return (total / jumlah).round();
}

/// Harga per satuan kelihatan janggal? (v0.62.0) Lonjakan
/// 5× atau lebih dari harga sebelumnya, atau harga satuan
/// kecil (pcs/butir) yang sangat besar tanpa pembanding —
/// pola harga pak yang dimasukkan sebagai harga per pcs.
/// Ini hanya pemicu peringatan, bukan larangan simpan.
bool hargaSatuanJanggal({required int baru, required int lama, required String unit}) {
  if (baru <= 0) return false;
  if (lama > 0 && (baru >= lama * 5 || baru * 5 <= lama)) return true;
  final u = unit.trim().toLowerCase();
  if (lama <= 0 && (u == 'pcs' || u == 'butir') && baru >= 50000) return true;
  return false;
}

/// Format ringkas untuk sumbu grafik: 1500000 → '1,5 jt',
/// 250000 → '250rb', 0 → '0'. Tanpa spasi sejak 2026-11-15: label di atas batang grafik sempit, spasi membuatnya membungkus & memotong.
String ringkas(int v) {
  if (v >= 1000000) {
    final jt = v / 1000000;
    final t = jt == jt.roundToDouble() ? '${jt.round()}' : jt.toStringAsFixed(1).replaceAll('.', ',');
    return '${t}jt';
  }
  if (v >= 1000) return '${(v / 1000).round()}rb';
  return '$v';
}

// ---------- Menu ----------

/// Daftar ikon menu resmi. MenuItem menyimpan NOMOR URUT di daftar
/// ini — BUKAN IconData rakitan dari codePoint. Alasannya teknis tapi
/// penting: build release Flutter membuang ikon font yang tak dipakai
/// (tree-shake), dan IconData rakitan membuat build release GAGAL
/// total (ketahuan 2026-11-14 saat pertama kali build release lokal).
/// Urutan daftar ini TIDAK BOLEH digeser — nomor urut tersimpan di
/// data pengguna. Boleh menambah di paling belakang.
const menuIconChoices = <IconData>[
  Ikon.local_cafe,
  Ikon.coffee,
  Ikon.coffee_maker,
  Ikon.emoji_food_beverage,
  Ikon.local_drink,
  Ikon.rice_bowl,
  Ikon.dinner_dining,
  Ikon.ramen_dining,
  Ikon.set_meal,
  Ikon.fastfood,
  Ikon.bakery_dining,
  Ikon.breakfast_dining,
  Ikon.tapas,
  Ikon.card_giftcard,
  Ikon.group,
  Ikon.cake,
  Ikon.groups, // dipakai menu paket contoh lama
];

int _iconIndexOf(IconData icon) {
  final i = menuIconChoices.indexWhere((c) => c.codePoint == icon.codePoint);
  return i < 0 ? 0 : i;
}

/// Kode ikon Material LAMA untuk daftar [menuIconChoices], dibekukan
/// apa adanya. Sejak v0.13.0 pilihan ikon memakai huruf Phosphor
/// (kodenya beda total), jadi data sangat lama (≤0.3.2) yang hanya
/// menyimpan codePoint Material dipetakan lewat daftar beku ini —
/// urutannya sama persis dengan [menuIconChoices].
const _kodeIkonMenuLama = <int>[58253, 57720, 57721, 57902, 58257, 58680, 57808, 58630, 58750, 57946, 57545, 57604, 58948, 57662, 58091, 57632, 58094];

int _iconIndexFromCodePoint(int codePoint) {
  final i = _kodeIkonMenuLama.indexOf(codePoint);
  return i < 0 ? 0 : i;
}

/// Satu baris resep: bahan + takaran per SATU porsi menu.
/// Takaran memakai satuan bahan itu sendiri (gram/kg/liter/pcs
/// sesuai satuan yang diisi pemilik di Stok Bahan).
class RecipeLine {
  RecipeLine({required this.ingredientId, required this.qty});
  final String ingredientId;
  double qty;

  Map<String, dynamic> toJson() => {'ingredientId': ingredientId, 'qty': qty};
  factory RecipeLine.fromJson(Map<String, dynamic> j) => RecipeLine(
        ingredientId: j['ingredientId'] as String,
        qty: (j['qty'] as num?)?.toDouble() ?? 0,
      );
}

/// Satu baris isi bundle: menu komponen + jumlahnya.
class BundleLine {
  BundleLine({required this.menuId, required this.qty});
  final String menuId;
  int qty;

  Map<String, dynamic> toJson() => {'menuId': menuId, 'qty': qty};
  factory BundleLine.fromJson(Map<String, dynamic> j) => BundleLine(
        menuId: j['menuId'] as String,
        qty: (j['qty'] as num?)?.toInt() ?? 1,
      );
}

/// Satu varian menu (Model B, v0.40.0 — permintaan klien
/// pilot yang memakai 3 ukuran cup): nama + harga + resep
/// SENDIRI. Menu yang punya varian menjual & menghitung HPP
/// per varian; harga & resep tingkat menu tidak dipakai lagi
/// untuk penjualan/HPP menu itu. Kemasan & waste juga per
/// varian karena cup besar memang beda kemasan dan takarannya.
class VarianMenu {
  VarianMenu({
    required this.id,
    required this.nama,
    required this.harga,
    this.hargaOjol = 0,
    List<RecipeLine>? resep,
    this.biayaKemasanDineIn = 0,
    this.biayaKemasanTakeAway = 0,
    this.persenWaste = 0,
  }) : resep = resep ?? <RecipeLine>[];

  final String id;
  String nama;
  int harga;

  /// Harga khusus ojol varian ini. 0 = sama dengan [harga].
  int hargaOjol;

  /// Resep per porsi varian ini (bahan + takarannya sendiri).
  List<RecipeLine> resep;

  /// Biaya kemasan per porsi varian ini (Rp) — komponen HPP
  /// di luar bahan, sama seperti tingkat menu.
  int biayaKemasanDineIn;
  int biayaKemasanTakeAway;

  /// Penyusutan/waste bahan (%, dari biaya bahan varian ini).
  double persenWaste;

  /// Harga ojol efektif untuk tampilan.
  int get hargaOjolEfektif => hargaOjol > 0 ? hargaOjol : harga;

  Map<String, dynamic> toJson() => {
        'id': id,
        'nama': nama,
        'harga': harga,
        'hargaOjol': hargaOjol,
        'resep': resep.map((r) => r.toJson()).toList(),
        'biayaKemasanDineIn': biayaKemasanDineIn,
        'biayaKemasanTakeAway': biayaKemasanTakeAway,
        'persenWaste': persenWaste,
      };

  factory VarianMenu.fromJson(Map<String, dynamic> j) => VarianMenu(
        id: j['id'] as String? ?? 'v${(j['nama'] as String? ?? '').hashCode.abs()}',
        nama: j['nama'] as String? ?? '',
        harga: (j['harga'] as num?)?.toInt() ?? 0,
        hargaOjol: (j['hargaOjol'] as num?)?.toInt() ?? 0,
        resep: (j['resep'] as List?)?.map((e) => RecipeLine.fromJson(e as Map<String, dynamic>)).toList(),
        biayaKemasanDineIn: (j['biayaKemasanDineIn'] as num?)?.toInt() ?? 0,
        biayaKemasanTakeAway: (j['biayaKemasanTakeAway'] as num?)?.toInt() ?? 0,
        persenWaste: (j['persenWaste'] as num?)?.toDouble() ?? 0,
      );
}

/// Nama varian dari teks varian keranjang/transaksi. Teks
/// varian minuman berbentuk `<nama varian> · <level gula>` —
/// nama variannya adalah bagian SEBELUM ' · ' pertama. Teks
/// kosong / 'Reguler' / nama tak dikenal ditafsirkan pemanggil
/// sebagai resep dasar menu (kompat keranjang & transaksi
/// lama). Satu-satunya penafsir resmi teks varian (v0.40.0).
String namaVarianDariTeks(String teks) {
  final t = teks.trim();
  if (t.isEmpty) return '';
  final i = t.indexOf(' · ');
  return (i < 0 ? t : t.substring(0, i)).trim();
}

class MenuItem {
  MenuItem({
    required this.id,
    required this.name,
    required this.category,
    required this.price,
    required this.color,
    required IconData icon,
    this.isDrink = false,
    this.imagePath,
    this.fotoUrl,
    this.fotoKotor = false,
    this.priceOjol = 0,
    this.biayaKemasanDineIn = 0,
    this.biayaKemasanTakeAway = 0,
    this.persenWaste = 0,
    List<RecipeLine>? recipe,
    List<BundleLine>? bundle,
    List<VarianMenu>? varian,
    this.diubahPada,
  })  : iconIndex = _iconIndexOf(icon),
        recipe = recipe ?? <RecipeLine>[],
        bundle = bundle ?? <BundleLine>[],
        varian = varian ?? <VarianMenu>[];
  final String id;
  String name;
  String category;
  int price;
  Color color;
  int iconIndex;
  bool isDrink;

  /// Harga khusus ojol (permintaan Adnan 2026-11-15, fitur yang
  /// dulu 'Segera'). 0 = belum diatur (tampilan memakai harga
  /// biasa). Hanya untuk ditampilkan/dibandingkan — kasir tetap
  /// memakai harga biasa.
  int priceOjol;

  /// Biaya kemasan per porsi (Rp) — komponen HPP di luar
  /// bahan (v0.30.0): dine-in (makan di tempat) dan take-away
  /// (bungkus: cup, lid, sedotan, plastik). 0 = tidak dihitung.
  /// HPP utama memakai take-away bila diisi, selain itu
  /// dine-in — angka yang lebih aman untuk margin.
  int biayaKemasanDineIn;
  int biayaKemasanTakeAway;

  /// Penyusutan/waste bahan (%, v0.30.0): tumpah, rusak,
  /// takaran berlebih. Dihitung dari biaya bahan dan ikut
  /// menambah HPP per porsi. 0 = tidak dihitung.
  double persenWaste;

  /// Resep per porsi (dulu 'Segera'). Kosong = menu ini tidak
  /// memotong stok bahan saat terjual.
  List<RecipeLine> recipe;

  /// Isi bundle (dulu 'Segera'). Tidak kosong = menu PAKET:
  /// menjualnya memotong stok lewat resep menu komponennya.
  List<BundleLine> bundle;

  /// Varian menu (Model B, v0.40.0): ukuran cup dsb. dengan
  /// harga & resep masing-masing. Kosong = menu biasa —
  /// harga & resep tingkat menu yang berlaku, persis seperti
  /// sebelum fitur ini ada. Tidak kosong = harga & resep
  /// tingkat menu TIDAK dipakai untuk penjualan/HPP.
  List<VarianMenu> varian;

  bool get isBundle => bundle.isNotEmpty;

  /// Menu ini punya varian? (Model B v0.40.0.)
  bool get bervarian => varian.isNotEmpty;

  /// Varian bernama persis [nama], atau null. Nama dari teks
  /// varian keranjang diambil lewat [namaVarianDariTeks].
  VarianMenu? varianDariNama(String nama) {
    for (final v in varian) {
      if (v.nama == nama) return v;
    }
    return null;
  }

  /// Harga yang ditampilkan untuk menu ini: varian termurah
  /// bila bervarian (kartu kasir & daftar produk menambahkan
  /// awalan 'Mulai'), selain itu harga menu.
  int get hargaTampil {
    if (!bervarian) return price;
    var min = varian.first.harga;
    for (final v in varian) {
      if (v.harga < min) min = v.harga;
    }
    return min;
  }

  /// Harga ojol yang ditampilkan: varian termurah (harga
  /// ojol efektifnya) bila bervarian, selain itu harga ojol
  /// efektif menu.
  int get hargaOjolTampil {
    if (!bervarian) return hargaOjolEfektif;
    var min = varian.first.hargaOjolEfektif;
    for (final v in varian) {
      if (v.hargaOjolEfektif < min) min = v.hargaOjolEfektif;
    }
    return min;
  }

  /// Resep efektif untuk satu penjualan bernama varian
  /// [namaVarian]: resep varian itu bila namanya cocok,
  /// selain itu resep tingkat menu (termasuk untuk menu
  /// tanpa varian dan teks lama seperti 'Reguler'/'Besar').
  List<RecipeLine> resepEfektif(String? namaVarian) {
    if (namaVarian != null && namaVarian.isNotEmpty) {
      final v = varianDariNama(namaVarian);
      if (v != null) return v.resep;
    }
    return recipe;
  }

  /// Harga ojol efektif untuk tampilan.
  int get hargaOjolEfektif => priceOjol > 0 ? priceOjol : price;

  /// Foto produk (permintaan Adnan 2026-11-14): berkas lokal di
  /// folder dokumen aplikasi — cache perangkat ini. Null =
  /// tampilkan ikon & warna seperti biasa. Berkas bisa hilang
  /// (mis. data dibersihkan) — semua tampilan gambar WAJIB
  /// punya jalan kembali ke ikon.
  String? imagePath;

  /// Alamat foto produk di awan (v0.58.0, ikut sinkron di JSON
  /// menu): URL publik bucket avoera-foto + penanda versi ?v=
  /// supaya ganti foto tidak tertahan cache CDN. Perangkat
  /// lain mengunduhnya ke cache lokal. Null = foto belum naik
  /// ke awan (menu lama / belum sinkron).
  String? fotoUrl;

  /// Foto lokal baru/diganti dan belum terunggah (v0.58.0):
  /// antre unggah saat sinkron berikutnya. Perangkat lain
  /// mengabaikannya (berkas lokalnya tidak ada di sana).
  bool fotoKotor;

  /// Cap terakhir menu ini diubah (v0.62.1): penentu
  /// pemenang gabungan menu antar perangkat. Sebelumnya
  /// menu diunggah utuh sebelum ditarik, jadi perangkat
  /// basi (varian/resep/foto kosong) menimpa menu bagus di
  /// awan (insiden 22–23 Des). Null = data lama.
  DateTime? diubahPada;

  IconData get icon => menuIconChoices[iconIndex.clamp(0, menuIconChoices.length - 1)];
  set icon(IconData v) => iconIndex = _iconIndexOf(v);

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category,
        'price': price,
        'color': color.toARGB32(),
        'icon': icon.codePoint,
        'iconIndex': iconIndex,
        'isDrink': isDrink,
        'imagePath': imagePath,
        'fotoUrl': fotoUrl,
        'fotoKotor': fotoKotor,
        'priceOjol': priceOjol,
        'biayaKemasanDineIn': biayaKemasanDineIn,
        'biayaKemasanTakeAway': biayaKemasanTakeAway,
        'persenWaste': persenWaste,
        'recipe': recipe.map((r) => r.toJson()).toList(),
        'bundle': bundle.map((b) => b.toJson()).toList(),
        'varian': varian.map((v) => v.toJson()).toList(),
        if (diubahPada != null) 'diubahPada': diubahPada!.toUtc().toIso8601String(),
      };

  factory MenuItem.fromJson(Map<String, dynamic> j) {
    // Data baru menyimpan iconIndex; data lama (≤0.3.2) hanya
    // menyimpan codePoint di 'icon' — petakan tanpa merakit IconData.
    final idx = (j['iconIndex'] as num?)?.toInt() ?? _iconIndexFromCodePoint((j['icon'] as num).toInt());
    return MenuItem(
      id: j['id'] as String,
      name: j['name'] as String,
      category: j['category'] as String,
      price: (j['price'] as num).toInt(),
      color: Color((j['color'] as num).toInt()),
      icon: menuIconChoices[idx.clamp(0, menuIconChoices.length - 1)],
      isDrink: j['isDrink'] as bool? ?? false,
      imagePath: j['imagePath'] as String?,
      fotoUrl: j['fotoUrl'] as String?,
      fotoKotor: j['fotoKotor'] as bool? ?? false,
      priceOjol: (j['priceOjol'] as num?)?.toInt() ?? 0,
      biayaKemasanDineIn: (j['biayaKemasanDineIn'] as num?)?.toInt() ?? 0,
      biayaKemasanTakeAway: (j['biayaKemasanTakeAway'] as num?)?.toInt() ?? 0,
      persenWaste: (j['persenWaste'] as num?)?.toDouble() ?? 0,
      recipe: (j['recipe'] as List?)?.map((e) => RecipeLine.fromJson(e as Map<String, dynamic>)).toList(),
      bundle: (j['bundle'] as List?)?.map((e) => BundleLine.fromJson(e as Map<String, dynamic>)).toList(),
      // Data lama belum punya kunci 'varian' → menu biasa.
      varian: (j['varian'] as List?)?.map((e) => VarianMenu.fromJson(e as Map<String, dynamic>)).toList(),
      diubahPada: DateTime.tryParse(j['diubahPada'] as String? ?? ''),
    );
  }
}

/// Kebutuhan bahan untuk SATU porsi [m]: resepnya sendiri, atau —
/// bila [m] bundle — gabungan resep semua komponennya (dikali
/// jumlah komponen). Bundle di dalam bundle tidak diperluas lagi
/// (satu tingkat) supaya tidak ada lingkaran tak berujung.
/// Keluarga satuan yang bisa saling tukar (v0.29.0): berat
/// (kg/gram) dan isi (liter/ml). Nilai = besar satuan dalam
/// satuan dasar keluarganya (gram / ml).
const _keluargaSatuan = <String, String>{'kg': 'berat', 'gram': 'berat', 'liter': 'isi', 'ml': 'isi'};
const _nilaiDasarSatuan = <String, double>{'kg': 1000, 'gram': 1, 'liter': 1000, 'ml': 1};

/// Pengali dari satuan resep ke satuan stok: takaran 15
/// (gram) pada bahan bersatuan kg menjadi 15 × 0,001 =
/// 0,015 (kg). Satuan sama / keluarga beda / satuan tak
/// dikenal → 1 (tanpa konversi).
double faktorSatuanKeStok(String satuanResep, String unit) {
  if (satuanResep == unit) return 1;
  final keluarga = _keluargaSatuan[unit];
  if (keluarga == null || _keluargaSatuan[satuanResep] != keluarga) return 1;
  return _nilaiDasarSatuan[satuanResep]! / _nilaiDasarSatuan[unit]!;
}

/// Pengali konversi takaran resep bahan ini ke satuan
/// stoknya.
double faktorResepKeStok(Ingredient b) => faktorSatuanKeStok(b.satuanResep, b.unit);

/// Takaran resep satu porsi kelihatan janggal? (v0.62.2,
/// akar HPP Laba Rugi klien meledak Rp8.797.675 untuk
/// 25 porsi): takaran bahan kg/liter yang sesudah
/// konversi mencapai 1 kg/liter atau lebih per porsi —
/// pola klasik satuan resep masih kg padahal maksudnya
/// gram (Creamer qty 5 satuanResep kg = 5 kg per gelas
/// × Rp70.000 = Rp350.000/porsi). Takaran seperti ini
/// TIDAK ikut dihitung HPP dan diperingatkan supaya
/// pemilik membetulkan satuan resepnya sendiri; aplikasi
/// tidak mengubah resep diam-diam.
bool takaranResepJanggal(Ingredient b, double qty) {
  if (qty <= 0) return false;
  final unit = b.unit.trim().toLowerCase();
  if (unit != 'kg' && unit != 'liter') return false;
  return qty * faktorResepKeStok(b) >= 1;
}

/// Masalah resep satu menu untuk catatan laporan
/// (v0.62.2): berapa baris resep yang takarannya janggal
/// ([takaranResepJanggal]) dan berapa yang bahannya sudah
/// terhapus dari daftar bahan. Dua-duanya tidak ikut
/// dihitung HPP — laporan menyebutnya terus terang,
/// bukan mengarang harga. Bundle memeriksa komponennya.
({int janggal, int bahanHilang}) masalahResepMenu(
  MenuItem m,
  List<MenuItem> semuaMenu,
  List<Ingredient> bahan, {
  String? namaVarian,
}) {
  final perId = {for (final b in bahan) b.id: b};
  var janggal = 0;
  var hilang = 0;
  void periksa(List<RecipeLine> resep) {
    for (final r in resep) {
      if (r.qty <= 0) continue;
      final b = perId[r.ingredientId];
      if (b == null) {
        hilang++;
      } else if (takaranResepJanggal(b, r.qty)) {
        janggal++;
      }
    }
  }

  if (m.isBundle) {
    for (final b in m.bundle) {
      final komponen = semuaMenu.where((x) => x.id == b.menuId);
      if (komponen.isEmpty) {
        hilang++;
        continue;
      }
      final k = komponen.first;
      periksa(k.bervarian ? k.varian.first.resep : k.recipe);
    }
  } else {
    periksa(m.resepEfektif(namaVarian));
  }
  return (janggal: janggal, bahanHilang: hilang);
}

/// Pilihan satuan resep yang masuk akal untuk satuan stok
/// ini: kg → [kg, gram], liter → [liter, ml], lainnya
/// kosong (resep ditulis dalam satuan stoknya langsung).
List<String> pilihanSatuanResep(String unit) => switch (unit) {
      'kg' => const ['kg', 'gram'],
      'liter' => const ['liter', 'ml'],
      _ => const <String>[],
    };

/// Kebutuhan bahan satu porsi menu, DALAM SATUAN STOK.
/// Bila [ingredients] diberikan, takaran resep dikonversi
/// dari satuan resep tiap bahan ke satuan stoknya
/// (gram → kg dst.) — pemotong stok & penghitung HPP wajib
/// memberikannya. Tanpa [ingredients], takaran mentah.
///
/// [namaVarian] (v0.40.0): nama varian yang terjual — bila
/// cocok dengan varian menu ini, resep VARIAN itu yang
/// dipakai. Bundle: komponen yang bervarian memakai resep
/// varian PERTAMANYA (bundle tidak memilih varian komponen).
Map<String, double> kebutuhanBahan(MenuItem m, List<MenuItem> semuaMenu, {List<Ingredient>? ingredients, String? namaVarian}) {
  final faktor = <String, double>{};
  if (ingredients != null) {
    for (final b in ingredients) {
      faktor[b.id] = faktorResepKeStok(b);
    }
  }
  final hasil = <String, double>{};
  void tambah(RecipeLine r, double kali) {
    if (r.qty <= 0) return;
    hasil[r.ingredientId] = (hasil[r.ingredientId] ?? 0) + r.qty * kali * (faktor[r.ingredientId] ?? 1);
  }

  if (m.isBundle) {
    for (final b in m.bundle) {
      final komponen = semuaMenu.where((x) => x.id == b.menuId);
      if (komponen.isEmpty) continue;
      final k = komponen.first;
      // Komponen bervarian: resep varian pertama (v0.40.0).
      final resepKomponen = k.bervarian ? k.varian.first.resep : k.recipe;
      for (final r in resepKomponen) {
        tambah(r, b.qty.toDouble());
      }
    }
  } else {
    for (final r in m.resepEfektif(namaVarian)) {
      tambah(r, 1);
    }
  }
  return hasil;
}

/// Harga satu kloter barang masuk (v0.62.1): total rupiah
/// kloter itu, atau null bila harganya tidak tercatat
/// (mutasi lama). Harga per satuan saja (tanpa total)
/// dihitung dari jumlahnya.
int? hargaKloterTotal(MutasiStok m) {
  if (m.jenis != 'masuk' || m.jumlah <= 0) return null;
  if (m.hargaTotal != null && m.hargaTotal! > 0) return m.hargaTotal;
  if (m.hargaSatuan != null && m.hargaSatuan! > 0) return (m.jumlah * m.hargaSatuan!).round();
  return null;
}

/// Ringkasan harga kloter satu bahan (v0.62.1, permintaan
/// klien 23 Des): total rupiah bahan masuk + harga
/// rata-rata TERTIMBANG per satuan dari kloter yang
/// harganya tercatat. Contoh klien: kloter 9 kg
/// Rp220.000 + kloter 10 kg Rp300.000 → total Rp520.000,
/// rata-rata Rp520.000/19 kg ≈ Rp27.368/kg. Kloter tanpa
/// harga tidak ikut rata-rata dan dihitung terpisah
/// supaya tampilan bisa menyebut "dari 2 dari 3 kloter".
({int totalRupiah, double totalQtyBerharga, int rataRata, int kloterBerharga, int kloterTotal}) ringkasHargaKloter(
  List<MutasiStok> mutasi,
  String ingredientId, {
  DateTime? dari,
  DateTime? sampai,
}) {
  final awal = dari == null ? null : DateTime(dari.year, dari.month, dari.day);
  final akhir = sampai == null ? null : DateTime(sampai.year, sampai.month, sampai.day).add(const Duration(days: 1));
  var totalRupiah = 0;
  var totalQty = 0.0;
  var berharga = 0;
  var total = 0;
  for (final m in mutasi) {
    if (m.ingredientId != ingredientId || m.jenis != 'masuk' || m.jumlah <= 0) continue;
    if (awal != null && m.waktu.isBefore(awal)) continue;
    if (akhir != null && !m.waktu.isBefore(akhir)) continue;
    total++;
    final harga = hargaKloterTotal(m);
    if (harga == null) continue;
    berharga++;
    totalRupiah += harga;
    totalQty += m.jumlah;
  }
  return (
    totalRupiah: totalRupiah,
    totalQtyBerharga: totalQty,
    rataRata: totalQty > 0 ? (totalRupiah / totalQty).round() : 0,
    kloterBerharga: berharga,
    kloterTotal: total,
  );
}

/// Harga bahan yang dipakai SEMUA laporan (v0.62.1, satu
/// sumber hitungan — permintaan klien "terhubung ke
/// laporan-laporan lainnya"): rata-rata tertimbang kloter
/// barang masuk yang harganya tercatat (semua waktu yang
/// riwayatnya masih tersimpan), jatuh ke
/// [Ingredient.costPerUnit] bila belum ada kloter
/// berharga. Transaksi lama tidak berubah — ini hanya
/// harga pokok untuk hitungan laporan saat ini.
int hargaBahanEfektif(Ingredient bahan, List<MutasiStok> mutasi) {
  final r = ringkasHargaKloter(mutasi, bahan.id);
  return r.rataRata > 0 ? r.rataRata : bahan.costPerUnit;
}

/// Peta harga efektif per id bahan (lihat
/// [hargaBahanEfektif]) untuk hitungan yang butuh banyak
/// bahan sekaligus.
Map<String, int> petaHargaEfektif(List<Ingredient> ingredients, List<MutasiStok> mutasi) =>
    {for (final i in ingredients) i.id: hargaBahanEfektif(i, mutasi)};

/// HPP (modal bahan) satu porsi [m] dari harga beli bahan.
/// Bundle = jumlah HPP komponen × jumlahnya. Bahan yang harga
/// belinya belum diisi menyumbang 0.
/// HPP dari BAHAN saja (resep × harga beli) — tanpa kemasan
/// & penyusutan. [namaVarian] memilih resep varian (v0.40.0).
int hppBahanMenu(MenuItem m, List<MenuItem> semuaMenu, List<Ingredient> bahan, {String? namaVarian, List<MutasiStok> mutasi = const []}) {
  final kebutuhan = kebutuhanBahan(m, semuaMenu, ingredients: bahan, namaVarian: namaVarian);
  final harga = petaHargaEfektif(bahan, mutasi);
  final perId = {for (final b in bahan) b.id: b};
  // Baris resep bertakaran janggal (v0.62.2) tidak ikut
  // dihitung: 5 kg creamer per gelas membuat HPP meledak
  // jutaan dan laba rugi tidak bisa dipercaya. Baris itu
  // disebut di catatan laporan ([masalahResepMenu])
  // supaya pemilik membetulkan satuan resepnya; bahan
  // yang sudah terhapus juga menyumbang 0 di sini dan
  // disebut belum terhitung, bukan harga karangan.
  final idJanggal = <String>{};
  void tandaiJanggal(List<RecipeLine> resep) {
    for (final r in resep) {
      final b = perId[r.ingredientId];
      if (b != null && takaranResepJanggal(b, r.qty)) idJanggal.add(r.ingredientId);
    }
  }

  if (m.isBundle) {
    for (final b in m.bundle) {
      final komponen = semuaMenu.where((x) => x.id == b.menuId);
      if (komponen.isEmpty) continue;
      final k = komponen.first;
      tandaiJanggal(k.bervarian ? k.varian.first.resep : k.recipe);
    }
  } else {
    tandaiJanggal(m.resepEfektif(namaVarian));
  }
  var total = 0;
  kebutuhan.forEach((idBahan, qty) {
    if (idJanggal.contains(idBahan)) return;
    final h = harga[idBahan];
    if (h != null) total += (qty * h).round();
  });
  return total;
}

/// Rincian HPP per porsi (v0.30.0): bahan + penyusutan
/// (waste, % dari bahan) + kemasan. HPP utama memakai
/// kemasan take-away bila diisi, selain itu dine-in.
class RincianHpp {
  const RincianHpp({required this.bahan, required this.susut, required this.kemasanDineIn, required this.kemasanTakeAway});
  final int bahan;
  final int susut;
  final int kemasanDineIn;
  final int kemasanTakeAway;

  int get hppDineIn => bahan + susut + kemasanDineIn;
  int get hppTakeAway => bahan + susut + kemasanTakeAway;
  int get kemasanUtama => kemasanTakeAway > 0 ? kemasanTakeAway : kemasanDineIn;
  int get hppUtama => bahan + susut + kemasanUtama;
}

/// Rincian HPP satu porsi. Bila [namaVarian] cocok dengan
/// varian menu ini (v0.40.0), resep + kemasan + waste-nya
/// dari VARIAN itu; selain itu dari tingkat menu.
RincianHpp rincianHppMenu(MenuItem m, List<MenuItem> semuaMenu, List<Ingredient> bahan, {String? namaVarian, List<MutasiStok> mutasi = const []}) {
  final b = hppBahanMenu(m, semuaMenu, bahan, namaVarian: namaVarian, mutasi: mutasi);
  final v = namaVarian == null ? null : m.varianDariNama(namaVarian);
  final susut = (b * (v?.persenWaste ?? m.persenWaste) / 100).round();
  return RincianHpp(
    bahan: b,
    susut: susut,
    kemasanDineIn: v?.biayaKemasanDineIn ?? m.biayaKemasanDineIn,
    kemasanTakeAway: v?.biayaKemasanTakeAway ?? m.biayaKemasanTakeAway,
  );
}

/// HPP per porsi PENUH: bahan + penyusutan + kemasan utama.
int hppMenu(MenuItem m, List<MenuItem> semuaMenu, List<Ingredient> bahan, {String? namaVarian, List<MutasiStok> mutasi = const []}) =>
    rincianHppMenu(m, semuaMenu, bahan, namaVarian: namaVarian, mutasi: mutasi).hppUtama;

/// Kode produk tampilan (gaya PRD-001 di referensi Kasaba) — diturunkan
/// dari id menu supaya stabil walau urutan daftar berubah.
String skuOf(MenuItem m) => 'PRD-${(m.id.hashCode.abs() % 900) + 100}';

const categories = ['Semua', 'Kopi', 'Non-Kopi', 'Makanan', 'Camilan', 'Paket'];

/// Kategori bawaan (tanpa 'Semua' — itu penanda filter UI,
/// bukan kategori). Dipakai selama pemilik belum mengatur
/// daftar kategorinya sendiri.
const kategoriBawaan = ['Kopi', 'Non-Kopi', 'Makanan', 'Camilan', 'Paket'];

/// Daftar kategori EFEKTIF untuk ditampilkan & dipilih:
/// daftar tersimpan pemilik (atau bawaan bila belum diatur),
/// DITAMBAH kategori apa pun yang sedang dipakai menu tapi
/// belum terdaftar — data lama tidak boleh kehilangan
/// kategorinya hanya karena daftarnya berganti.
List<String> kategoriEfektif(AppSettings settings, List<MenuItem> menus) {
  final dasar = settings.menuCategories.isNotEmpty ? settings.menuCategories : kategoriBawaan;
  final hasil = <String>[...dasar];
  for (final m in menus) {
    if (!hasil.contains(m.category)) hasil.add(m.category);
  }
  return hasil;
}

List<MenuItem> seedMenus() => <MenuItem>[
  MenuItem(id: 'k1', name: 'Kopi Susu Gula Aren', category: 'Kopi', price: 18000, color: Color(0xFF8D6E63), icon: Ikon.local_cafe, isDrink: true),
  MenuItem(id: 'k2', name: 'Americano', category: 'Kopi', price: 15000, color: Color(0xFF4E342E), icon: Ikon.coffee, isDrink: true),
  MenuItem(id: 'k3', name: 'Caffe Latte', category: 'Kopi', price: 22000, color: Color(0xFFA1887F), icon: Ikon.local_cafe, isDrink: true),
  MenuItem(id: 'k4', name: 'Butterscotch Latte', category: 'Kopi', price: 24000, color: Color(0xFFBCAAA4), icon: Ikon.coffee_maker, isDrink: true),
  MenuItem(id: 'k5', name: 'Kopi Tubruk', category: 'Kopi', price: 12000, color: Color(0xFF3E2723), icon: Ikon.coffee, isDrink: true),
  MenuItem(id: 'n1', name: 'Matcha Latte', category: 'Non-Kopi', price: 22000, color: Color(0xFF7CB342), icon: Ikon.emoji_food_beverage, isDrink: true),
  MenuItem(id: 'n2', name: 'Coklat Klasik', category: 'Non-Kopi', price: 20000, color: Color(0xFF6D4C41), icon: Ikon.emoji_food_beverage, isDrink: true),
  MenuItem(id: 'n3', name: 'Es Teh Lemon', category: 'Non-Kopi', price: 12000, color: Color(0xFFF9A825), icon: Ikon.local_drink, isDrink: true),
  MenuItem(id: 'n4', name: 'Red Velvet Latte', category: 'Non-Kopi', price: 22000, color: Color(0xFFC62828), icon: Ikon.local_drink, isDrink: true),
  MenuItem(id: 'm1', name: 'Nasi Ayam Geprek', category: 'Makanan', price: 25000, color: Color(0xFFEF6C00), icon: Ikon.rice_bowl),
  MenuItem(id: 'm2', name: 'Nasi Goreng Kampung', category: 'Makanan', price: 28000, color: Color(0xFFD84315), icon: Ikon.dinner_dining),
  MenuItem(id: 'm3', name: 'Mie Goreng Telur', category: 'Makanan', price: 22000, color: Color(0xFFFF8F00), icon: Ikon.ramen_dining),
  MenuItem(id: 'm4', name: 'Nasi Ayam Teriyaki', category: 'Makanan', price: 30000, color: Color(0xFF5D4037), icon: Ikon.set_meal),
  MenuItem(id: 'c1', name: 'Kentang Goreng', category: 'Camilan', price: 15000, color: Color(0xFFFBC02D), icon: Ikon.fastfood),
  MenuItem(id: 'c2', name: 'Pisang Goreng Coklat', category: 'Camilan', price: 16000, color: Color(0xFFFFA000), icon: Ikon.bakery_dining),
  MenuItem(id: 'c3', name: 'Roti Bakar Coklat Keju', category: 'Camilan', price: 18000, color: Color(0xFF8D6E63), icon: Ikon.breakfast_dining),
  MenuItem(id: 'c4', name: 'Dimsum Ayam (4 pcs)', category: 'Camilan', price: 17000, color: Color(0xFFAD1457), icon: Ikon.tapas),
  MenuItem(id: 'p1', name: 'Paket Hemat Kopi + Roti', category: 'Paket', price: 32000, color: Color(0xFF00695C), icon: Ikon.card_giftcard),
  MenuItem(id: 'p2', name: 'Paket Berdua', category: 'Paket', price: 68000, color: Color(0xFF00838F), icon: Ikon.group),
  MenuItem(id: 'p3', name: 'Paket Nongkrong Berempat', category: 'Paket', price: 119000, color: Color(0xFF4527A0), icon: Ikon.groups),
];

// ---------- Keranjang ----------
class CartItem {
  CartItem({required this.menu, required this.variant, this.note = '', this.qty = 1, required this.unitPrice});
  final MenuItem menu;
  final String variant;
  String note;
  int qty;
  final int unitPrice;
  int get total => unitPrice * qty;
  String get key => '${menu.id}|$variant';
}

// ---------- Dapur ----------
enum KitchenStatus { baru, dimasak, selesai }

extension KitchenStatusLabel on KitchenStatus {
  String get label => switch (this) {
        KitchenStatus.baru => 'Baru Masuk',
        KitchenStatus.dimasak => 'Dimasak',
        KitchenStatus.selesai => 'Selesai',
      };
  String get nextLabel => switch (this) {
        KitchenStatus.baru => 'Mulai Masak',
        KitchenStatus.dimasak => 'Tandai Selesai',
        KitchenStatus.selesai => 'Sudah Diantar',
      };
}

class KitchenOrderLine {
  const KitchenOrderLine(this.name, this.qty, [this.note = '']);
  final String name;
  final int qty;
  final String note;

  Map<String, dynamic> toJson() => {'name': name, 'qty': qty, 'note': note};

  factory KitchenOrderLine.fromJson(Map<String, dynamic> j) => KitchenOrderLine(
        j['name'] as String? ?? '',
        (j['qty'] as num?)?.toInt() ?? 0,
        j['note'] as String? ?? '',
      );
}

class KitchenOrder {
  KitchenOrder({required this.id, required this.label, required this.lines, required this.status, required this.time, this.orderType = 'Dine-in'});
  final String id;

  /// Penanda pesanan di tiket dapur: nama pelanggan dari kolom
  /// 'Atas nama' bila diisi, selain itu jenis pesanannya
  /// ('Bungkus'/'Dine-in'). Dulu bernama tableLabel (fitur Meja
  /// dihapus total di v0.38.0); fromJson tetap membaca kunci
  /// lama 'tableLabel' supaya data lama tidak rusak.
  final String label;
  final List<KitchenOrderLine> lines;
  KitchenStatus status;
  final String time;
  final String orderType;

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'lines': lines.map((l) => l.toJson()).toList(),
        'status': status.name,
        'time': time,
        'orderType': orderType,
      };

  factory KitchenOrder.fromJson(Map<String, dynamic> j) => KitchenOrder(
        id: j['id'] as String? ?? '',
        label: j['label'] as String? ?? j['tableLabel'] as String? ?? '',
        lines: ((j['lines'] as List?) ?? const []).map((e) => KitchenOrderLine.fromJson((e as Map).cast<String, dynamic>())).toList(),
        status: KitchenStatus.values.asNameMap()[j['status'] as String?] ?? KitchenStatus.baru,
        time: j['time'] as String? ?? '',
        orderType: j['orderType'] as String? ?? 'Dine-in',
      );
}

/// Satu baris keranjang sebagaimana tersimpan di disk (v0.16.0):
/// menu dirujuk lewat id supaya sesudah aplikasi dibuka lagi
/// baris ini bisa disambung ke menu yang sama. Baris yang
/// menunya sudah dihapus pemilik dibuang saat pemulihan.
class BarisKeranjang {
  const BarisKeranjang({required this.menuId, required this.variant, this.note = '', required this.qty, required this.unitPrice});
  final String menuId;
  final String variant;
  final String note;
  final int qty;
  final int unitPrice;

  Map<String, dynamic> toJson() => {'menuId': menuId, 'variant': variant, 'note': note, 'qty': qty, 'unitPrice': unitPrice};

  factory BarisKeranjang.fromJson(Map<String, dynamic> j) => BarisKeranjang(
        menuId: j['menuId'] as String? ?? '',
        variant: j['variant'] as String? ?? '',
        note: j['note'] as String? ?? '',
        qty: (j['qty'] as num?)?.toInt() ?? 1,
        unitPrice: (j['unitPrice'] as num?)?.toInt() ?? 0,
      );
}

/// Draf kasir yang sedang berjalan (v0.16.0): isi keranjang,
/// nomor urut pesanan, jenis pesanan, dan promo
/// terpilih — disimpan lokal tiap ada perubahan supaya pesanan
/// yang belum dibayar TIDAK hilang bila aplikasi tertutup paksa
/// atau HP mati. Lokal saja, tidak ikut sinkron.
class DraftKasir {
  DraftKasir({this.items = const [], this.counter = 1043, this.jenis = 'Dine-in', this.promoId});
  final List<BarisKeranjang> items;
  final int counter;
  final String jenis;
  final String? promoId;

  Map<String, dynamic> toJson() => {
        'items': items.map((b) => b.toJson()).toList(),
        'counter': counter,
        'jenis': jenis,
        'promoId': promoId,
      };

  factory DraftKasir.fromJson(Map<String, dynamic> j) => DraftKasir(
        items: ((j['items'] as List?) ?? const []).map((e) => BarisKeranjang.fromJson((e as Map).cast<String, dynamic>())).toList(),
        counter: (j['counter'] as num?)?.toInt() ?? 1043,
        jenis: j['jenis'] as String? ?? 'Dine-in',
        promoId: j['promoId'] as String?,
      );
}

List<KitchenOrder> seedKitchenOrders() => [
      KitchenOrder(id: 'A-1042', label: 'Budi', time: '19:42', status: KitchenStatus.baru, lines: const [
        KitchenOrderLine('Kopi Susu Gula Aren', 2, 'Less sugar'),
        KitchenOrderLine('Nasi Ayam Geprek', 1, 'Pedas sedang'),
        KitchenOrderLine('Kentang Goreng', 1),
      ]),
      KitchenOrder(id: 'A-1041', label: 'PT Sinar', time: '19:36', status: KitchenStatus.baru, lines: const [
        KitchenOrderLine('Caffe Latte', 3),
        KitchenOrderLine('Mie Goreng Telur', 2),
      ]),
      KitchenOrder(id: 'A-1040', label: 'Bungkus', orderType: 'Takeaway', time: '19:29', status: KitchenStatus.dimasak, lines: const [
        KitchenOrderLine('Americano', 1),
        KitchenOrderLine('Roti Bakar Coklat Keju', 1),
      ]),
      KitchenOrder(id: 'A-1039', label: 'Rina', time: '19:21', status: KitchenStatus.dimasak, lines: const [
        KitchenOrderLine('Matcha Latte', 1),
        KitchenOrderLine('Nasi Goreng Kampung', 1, 'Tidak pedas'),
      ]),
      KitchenOrder(id: 'A-1038', label: 'Sari', time: '19:14', status: KitchenStatus.selesai, lines: const [
        KitchenOrderLine('Kopi Tubruk', 2),
        KitchenOrderLine('Pisang Goreng Coklat', 1),
      ]),
    ];

// ---------- Stok bahan ----------
enum StockStatus { aman, kritis, habis }

/// Status sinkronisasi awan (Supabase) untuk ikon indikator di
/// Beranda: belum diatur / sedang menyinkron / tersinkron / gagal.
enum StatusSinkron { belumDiatur, menyinkron, tersinkron, gagal }

class Ingredient {
  Ingredient({
    String? id,
    required this.name,
    required this.stock,
    required this.unit,
    required this.minStock,
    required this.maxStock,
    this.costPerUnit = 0,
    String? satuanResep,
    List<String>? mutasiDiterapkan,
    this.diubahPada,
  })  : id = id ?? 'b${name.hashCode.abs()}',
        satuanResep = (satuanResep == null || satuanResep.isEmpty) ? unit : satuanResep,
        mutasiDiterapkan = mutasiDiterapkan ?? <String>[];

  /// Id stabil untuk sinkronisasi (data lama diturunkan dari nama).
  final String id;
  String name;
  double stock;
  String unit;
  double minStock;
  double maxStock;

  /// Satuan penulisan takaran resep per porsi (v0.29.0,
  /// permintaan Adnan: resep jangan ditulis dalam kg).
  /// Stok tetap tercatat dalam [unit] (kg/liter); takaran
  /// resep boleh lebih kecil (gram/ml) dan dikonversi
  /// otomatis saat memotong stok & menghitung HPP.
  String satuanResep;

  /// Harga beli per satuan (Rp) — dasar hitung HPP menu dari
  /// resep (permintaan Adnan 2026-11-15). 0 = belum diisi.
  int costPerUnit;

  /// Id mutasi stok yang SUDAH tercermin di [stock] bahan
  /// ini (v0.62.0). Inilah kunci gabungan stok antar
  /// perangkat berbasis delta: mutasi dari perangkat lain
  /// yang belum ada di daftar ini diterapkan ke stok,
  /// bukan menimpa stok dengan nilai mutlak basi — akar
  /// "barang masuk hilang selang beberapa detik" (klien
  /// 22 Des: masuk +9 kg lalu +1 kg dari stok basi, hasil
  /// akhir malah stok basi +1). Kosong = data lama sebelum
  /// v0.62.0 / tulisan perangkat lama; gabungan
  /// memperlakukannya sebagai "semua mutasi yang dikenal
  /// sudah tercermin" lalu menyemai daftarnya.
  List<String> mutasiDiterapkan;

  /// Cap terakhir kolom bahan (nama/satuan/batas/harga/
  /// satuan resep) diubah — penentu pemenang kolom saat
  /// dua perangkat mengedit bahan yang sama. Stok TIDAK
  /// memakai cap ini (stok digabung per delta mutasi).
  /// Null = data lama.
  DateTime? diubahPada;

  /// Tandai mutasi [idMutasi] sudah tercermin di stok.
  /// Daftar dibatasi supaya JSON bahan tidak membengkak;
  /// mutasi sendiri dibatasi 800 terbaru.
  void tandaiMutasi(String idMutasi) {
    if (!mutasiDiterapkan.contains(idMutasi)) mutasiDiterapkan.add(idMutasi);
    if (mutasiDiterapkan.length > 1600) {
      mutasiDiterapkan.removeRange(0, mutasiDiterapkan.length - 1600);
    }
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'stock': stock,
        'unit': unit,
        'minStock': minStock,
        'maxStock': maxStock,
        'costPerUnit': costPerUnit,
        'satuanResep': satuanResep,
        'mutasiDiterapkan': mutasiDiterapkan,
        if (diubahPada != null) 'diubahPada': diubahPada!.toUtc().toIso8601String(),
      };

  factory Ingredient.fromJson(Map<String, dynamic> j) => Ingredient(
        id: j['id'] as String?,
        name: j['name'] as String,
        stock: (j['stock'] as num).toDouble(),
        unit: j['unit'] as String,
        minStock: (j['minStock'] as num).toDouble(),
        maxStock: (j['maxStock'] as num).toDouble(),
        costPerUnit: (j['costPerUnit'] as num?)?.toInt() ?? 0,
        satuanResep: j['satuanResep'] as String?,
        mutasiDiterapkan: (j['mutasiDiterapkan'] as List?)?.map((e) => e.toString()).toList(),
        diubahPada: DateTime.tryParse(j['diubahPada'] as String? ?? ''),
      );
  StockStatus get status {
    if (stock <= 0) return StockStatus.habis;
    if (stock <= minStock) return StockStatus.kritis;
    return StockStatus.aman;
  }

  double get ratio => maxStock == 0 ? 0 : (stock / maxStock).clamp(0, 1).toDouble();
}

List<Ingredient> seedIngredients() => <Ingredient>[
  Ingredient(name: 'Biji Kopi Arabika', stock: 0.85, unit: 'kg', minStock: 1, maxStock: 10),
  Ingredient(name: 'Susu Segar', stock: 3.5, unit: 'liter', minStock: 4, maxStock: 20),
  Ingredient(name: 'Gula Aren Cair', stock: 1.2, unit: 'liter', minStock: 1.5, maxStock: 8),
  Ingredient(name: 'Bubuk Matcha', stock: 0, unit: 'kg', minStock: 0.3, maxStock: 2),
  Ingredient(name: 'Bubuk Coklat', stock: 1.8, unit: 'kg', minStock: 0.5, maxStock: 5),
  Ingredient(name: 'Beras', stock: 18, unit: 'kg', minStock: 5, maxStock: 25),
  Ingredient(name: 'Ayam Fillet', stock: 4.2, unit: 'kg', minStock: 3, maxStock: 15),
  Ingredient(name: 'Telur', stock: 42, unit: 'butir', minStock: 20, maxStock: 90),
  Ingredient(name: 'Kentang Beku', stock: 6, unit: 'kg', minStock: 2, maxStock: 12),
  Ingredient(name: 'Roti Tawar', stock: 5, unit: 'pak', minStock: 2, maxStock: 10),
  Ingredient(name: 'Mie Telur', stock: 0.9, unit: 'kg', minStock: 1, maxStock: 6),
  Ingredient(name: 'Gelas Cup 12oz', stock: 68, unit: 'pcs', minStock: 100, maxStock: 500),
];

// ---------- Transaksi ----------

/// Satu pembayaran yang selesai di kasir. Dicatat permanen supaya
/// Beranda & Laporan menampilkan penjualan ASLI hasil jualan —
/// bukan angka contoh.
/// Satu baris item di dalam transaksi (nama, keterangan
/// varian/catatan, jumlah, total baris). Disimpan sejak
/// v0.10.6 supaya halaman Detail Transaksi bisa menampilkan
/// rincian pesanan; transaksi lama tidak punya baris ini.
class TxLine {
  TxLine({required this.nama, this.keterangan = '', required this.qty, required this.total});

  final String nama;
  final String keterangan;
  final int qty;
  final int total;

  Map<String, dynamic> toJson() => {'nama': nama, 'keterangan': keterangan, 'qty': qty, 'total': total};

  factory TxLine.fromJson(Map<String, dynamic> j) => TxLine(
        nama: j['nama'] as String? ?? 'Item',
        keterangan: j['keterangan'] as String? ?? '',
        qty: (j['qty'] as num?)?.toInt() ?? 1,
        total: (j['total'] as num?)?.toInt() ?? 0,
      );
}

/// Satu bagian pembayaran campuran (metode Multi, v0.35.0):
/// nama metode + jumlah yang dibayar lewat metode itu.
/// Jumlah semua bagian = total transaksi.
class BagianBayar {
  const BagianBayar({required this.metode, required this.jumlah});
  final String metode;
  final int jumlah;

  Map<String, dynamic> toJson() => {'metode': metode, 'jumlah': jumlah};

  factory BagianBayar.fromJson(Map<String, dynamic> j) => BagianBayar(
        metode: j['metode'] as String? ?? 'Tunai',
        jumlah: (j['jumlah'] as num?)?.toInt() ?? 0,
      );
}

/// Total per metode dari transaksi [txs] (pemanggil yang
/// menyaring status/cabang/periode). Transaksi Multi dipecah
/// menurut [TxRecord.bagianBayar]; transaksi biasa dihitung
/// penuh di metodenya. Dipakai laporan & sesi supaya angka
/// per cara bayar selalu cocok antarmuka.
Map<String, int> totalPerMetode(Iterable<TxRecord> txs) {
  final hasil = <String, int>{};
  for (final t in txs) {
    if (t.bagianBayar.isNotEmpty) {
      for (final b in t.bagianBayar) {
        if (b.jumlah > 0) hasil[b.metode] = (hasil[b.metode] ?? 0) + b.jumlah;
      }
    } else {
      hasil[t.method] = (hasil[t.method] ?? 0) + t.total;
    }
  }
  return hasil;
}

class TxRecord {
  TxRecord({
    required this.id,
    required this.total,
    required this.method,
    required this.at,
    required this.items,
    this.subtotal = 0,
    this.service = 0,
    this.tax = 0,
    this.branchId = '',
    this.uuid = '',
    this.lines = const [],
    this.status = 'Lunas',
    this.diskon = 0,
    this.promoNama = '',
    this.tamu = 0,
    this.namaPelanggan = '',
    this.bagianBayar = const [],
    this.jenis = '',
    this.namaKasir = '',
  });
  final String id;

  /// Id unik lintas perangkat untuk sinkronisasi (id tampilan
  /// 'A-1043' bisa sama di dua HP berbeda). Data lama memakai id.
  final String uuid;
  final int total;
  final String method; // 'Tunai' | 'QRIS' | 'Transfer Bank' | 'E-Wallet' | 'Multi'
  final DateTime at;
  final int items; // jumlah barang pada transaksi ini

  /// Rincian uang (untuk Laporan Pajak & Laba Rugi kelak) + cabang
  /// asal transaksi (multi-cabang). Transaksi lama (v0.5–v0.6) belum
  /// punya rincian ini → fromJson memberi nilai aman.
  final int subtotal;
  final int service;
  final int tax;
  final String branchId;

  /// Rincian item transaksi (kosong untuk transaksi lama
  /// sebelum v0.10.6).
  final List<TxLine> lines;

  /// Status transaksi: 'Lunas' (bawaan) | 'Batal' | 'Refund' |
  /// 'Belum bayar'. Kolom disiapkan v0.10.11 (badge Riwayat);
  /// sejak v0.23.0 status 'Batal'/'Refund' bisa ditulis dari
  /// halaman Detail Transaksi — transaksi berstatus selain
  /// 'Lunas' TIDAK dihitung di omzet & laporan mana pun, dan
  /// stok bahannya dikembalikan saat status diubah.
  final String status;

  /// Salinan transaksi ini dengan status baru (untuk alur
  /// Batal/Refund v0.23.0 — semua kolom lain tetap).
  TxRecord denganStatus(String statusBaru) => TxRecord(
        id: id,
        total: total,
        method: method,
        at: at,
        items: items,
        subtotal: subtotal,
        service: service,
        tax: tax,
        branchId: branchId,
        uuid: uuid,
        lines: lines,
        status: statusBaru,
        diskon: diskon,
        promoNama: promoNama,
        tamu: tamu,
        namaPelanggan: namaPelanggan,
        bagianBayar: bagianBayar,
        jenis: jenis,
        namaKasir: namaKasir,
      );

  /// Diskon promo yang dipakai pada transaksi ini (Rp, 0 =
  /// tanpa promo) + nama promonya. Fitur Promo & Diskon
  /// v0.11.0. [total] SUDAH dikurangi diskon ini. Transaksi
  /// lama tidak punya kolomnya → 0 / ''.
  final int diskon;
  final String promoNama;

  /// Jumlah tamu pada transaksi ini (fitur Laporan Pengunjung
  /// v0.15.0), diisi kasir di halaman Pembayaran. 0 = tidak
  /// dicatat — semua transaksi sebelum fitur ini bernilai 0 dan
  /// TIDAK dihitung sebagai kunjungan tanpa tamu.
  final int tamu;

  /// Nama pelanggan "atas nama" (v0.33.0) — diisi kasir di
  /// halaman Pembayaran, tercetak di struk, tampil di Detail
  /// Transaksi, dan jadi label tiket dapur.
  /// '' = tidak diisi; transaksi lama tidak punya kolomnya.
  final String namaPelanggan;

  /// Rincian pembayaran campuran (v0.35.0) — hanya terisi
  /// bila [method] == 'Multi': daftar (metode, jumlah) yang
  /// jumlahnya = [total]. Kosong untuk transaksi biasa dan
  /// semua transaksi sebelum fitur ini.
  final List<BagianBayar> bagianBayar;

  /// Jenis pesanan: 'Dine-in' | 'Bungkus' (v0.37.0,
  /// permintaan klien: jenis tampil di struk supaya gampang
  /// dicek saat pesanan selesai). '' untuk transaksi lama
  /// sebelum kolom ini ada.
  final String jenis;

  /// Nama kasir yang melayani transaksi ini (v0.50.0, login
  /// kasir PIN): dari kasir yang sedang login, atau nama
  /// sesi kasir yang terbuka bila login tidak aktif. ''
  /// untuk transaksi lama / tanpa nama — tampil di Detail
  /// Transaksi bila terisi. TIDAK ikut hitungan uang apa pun.
  final String namaKasir;

  Map<String, dynamic> toJson() => {
        'id': id,
        'total': total,
        'method': method,
        'at': at.toIso8601String(),
        'items': items,
        'subtotal': subtotal,
        'service': service,
        'tax': tax,
        'branchId': branchId,
        'uuid': uuid.isEmpty ? id : uuid,
        'lines': lines.map((l) => l.toJson()).toList(),
        'status': status,
        'diskon': diskon,
        'promoNama': promoNama,
        'tamu': tamu,
        'namaPelanggan': namaPelanggan,
        'bagianBayar': bagianBayar.map((b) => b.toJson()).toList(),
        'jenis': jenis,
        'namaKasir': namaKasir,
      };

  factory TxRecord.fromJson(Map<String, dynamic> j) => TxRecord(
        id: j['id'] as String,
        total: (j['total'] as num).toInt(),
        method: j['method'] as String? ?? 'Tunai',
        at: DateTime.tryParse(j['at'] as String? ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0),
        items: (j['items'] as num?)?.toInt() ?? 0,
        subtotal: (j['subtotal'] as num?)?.toInt() ?? (j['total'] as num).toInt(),
        service: (j['service'] as num?)?.toInt() ?? 0,
        tax: (j['tax'] as num?)?.toInt() ?? 0,
        branchId: j['branchId'] as String? ?? '',
        uuid: j['uuid'] as String? ?? (j['id'] as String? ?? ''),
        lines: (j['lines'] as List<dynamic>? ?? const [])
            .map((e) => TxLine.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        status: j['status'] as String? ?? 'Lunas',
        diskon: (j['diskon'] as num?)?.toInt() ?? 0,
        promoNama: j['promoNama'] as String? ?? '',
        tamu: (j['tamu'] as num?)?.toInt() ?? 0,
        namaPelanggan: j['namaPelanggan'] as String? ?? '',
        bagianBayar: (j['bagianBayar'] as List<dynamic>? ?? const [])
            .map((e) => BagianBayar.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        jenis: j['jenis'] as String? ?? '',
        namaKasir: j['namaKasir'] as String? ?? '',
      );
}

/// Kunci unik transaksi lintas perangkat (uuid; data lama
/// memakai id tampilan).
String kunciTx(TxRecord t) => t.uuid.isEmpty ? t.id : t.uuid;

/// Apakah waktu transaksi masuk rentang tanggal inklusif
/// [dari]–[sampai] (hari terakhir dihitung penuh sampai
/// 23:59). Dipakai Reset Penjualan (v0.61.0).
bool txDalamRentangTanggal(DateTime at, DateTime dari, DateTime sampai) {
  final awal = DateTime(dari.year, dari.month, dari.day);
  final akhir = DateTime(sampai.year, sampai.month, sampai.day).add(const Duration(days: 1));
  return !at.isBefore(awal) && at.isBefore(akhir);
}

/// Pratinjau Reset Penjualan (v0.61.0): transaksi dalam
/// rentang terbagi status, supaya yang menghapus tahu persis
/// yang akan hilang sebelum konfirmasi.
class RingkasanResetPenjualan {
  const RingkasanResetPenjualan({required this.daftar, required this.perStatus});

  /// Transaksi dalam rentang (semua status, semua cabang).
  final List<TxRecord> daftar;

  /// Status → (jumlah transaksi, total Rp).
  final Map<String, ({int jumlah, int total})> perStatus;

  int get jumlah => daftar.length;
  int get total => daftar.fold(0, (a, t) => a + t.total);
}

RingkasanResetPenjualan ringkasResetPenjualan(List<TxRecord> transactions, DateTime dari, DateTime sampai) {
  final daftar = [for (final t in transactions) if (txDalamRentangTanggal(t.at, dari, sampai)) t];
  final perStatus = <String, ({int jumlah, int total})>{};
  for (final t in daftar) {
    final lama = perStatus[t.status] ?? (jumlah: 0, total: 0);
    perStatus[t.status] = (jumlah: lama.jumlah + 1, total: lama.total + t.total);
  }
  return RingkasanResetPenjualan(daftar: daftar, perStatus: perStatus);
}

/// Bahan yang harus DIKEMBALIKAN ke stok bila [daftar]
/// transaksi dihapus lewat Reset Penjualan (v0.61.0):
/// hanya transaksi 'Lunas' — stoknya memang terpotong saat
/// checkout. Batal/Refund sudah mengembalikan stoknya saat
/// status diubah, jadi tidak dikembalikan dobel; Belum
/// bayar tidak pernah dibuat checkout. Resep mengikuti
/// varian yang terjual (nama varian dari keterangan baris),
/// sama seperti pengembalian stok Batal/Refund. Bahan yang
/// sudah tidak ada dilewati pemanggil dengan aman.
Map<String, double> kebutuhanKembaliReset(List<TxRecord> daftar, List<MenuItem> menus, List<Ingredient> ingredients) {
  final kebutuhan = <String, double>{};
  for (final tx in daftar) {
    if (tx.status != 'Lunas') continue;
    for (final l in tx.lines) {
      final menu = menus.where((m) => m.name == l.nama).firstOrNull;
      if (menu == null) continue;
      final namaVarian = namaVarianDariTeks(l.keterangan);
      // Takaran janggal (v0.62.2) tidak dikembalikan:
      // checkout-nya sendiri memotong angka yang salah
      // satuan, mengembalikannya menggandakan kesalahan.
      final perId = {for (final b in ingredients) b.id: b};
      final idJanggal = <String>{
        for (final r in menu.resepEfektif(namaVarian))
          if (perId[r.ingredientId] != null && takaranResepJanggal(perId[r.ingredientId]!, r.qty)) r.ingredientId,
      };
      kebutuhanBahan(menu, menus, ingredients: ingredients, namaVarian: namaVarian).forEach((idBahan, qty) {
        if (idJanggal.contains(idBahan)) return;
        kebutuhan[idBahan] = (kebutuhan[idBahan] ?? 0) + qty * l.qty;
      });
    }
  }
  return kebutuhan;
}

/// Pratinjau Reset Stok (v0.62.2, permintaan klien
/// 23 Des: "mau input dari awal, tapi nama bahan yang
/// sudah ada tidak terhapus"): berapa bahan, berapa yang
/// stoknya akan dinolkan, dan total nilai stok itu
/// (harga efektif yang sama dengan laporan lain).
({int jumlahBahan, int bahanBerstok, int totalNilai, List<Ingredient> daftar}) ringkasResetStok(
  List<Ingredient> ingredients,
  List<MutasiStok> mutasi,
) {
  final daftar = [for (final i in ingredients) if (i.stock != 0) i]
    ..sort((a, b) => a.name.compareTo(b.name));
  var nilai = 0;
  for (final i in daftar) {
    nilai += (i.stock * hargaBahanEfektif(i, mutasi)).round();
  }
  return (
    jumlahBahan: ingredients.length,
    bahanBerstok: daftar.length,
    totalNilai: nilai,
    daftar: daftar,
  );
}

/// Mutasi penol stok untuk Reset Stok (v0.62.2): satu
/// mutasi jenis 'reset-stok' per bahan berstok, jumlahnya
/// delta menuju 0 (stok minus dinolkan ke atas),
/// stokSesudah 0, alasan jelas. Nama bahan, satuan,
/// harga, dan batas minimum TIDAK disentuh — fungsi ini
/// murni membuat mutasinya; shell menolkan stok +
/// mencatat mutasi ini, dan gabungan delta mutasi
/// (v0.62.0) membuat perangkat lain ikut nol tanpa
/// menghidupkan stok lama. Riwayat mutasi lama tetap ada;
/// harga rata-rata kloter tetap dari kloter berharga
/// yang tercatat (kloter baru sesudah reset masuk
/// hitungan seperti biasa).
List<MutasiStok> mutasiResetStok(List<Ingredient> ingredients, {DateTime? waktu}) {
  final cap = waktu ?? DateTime.now();
  return [
    for (final i in ingredients)
      if (i.stock != 0)
        MutasiStok(
          ingredientId: i.id,
          namaBahan: i.name,
          jenis: 'reset-stok',
          jumlah: -i.stock,
          stokSesudah: 0,
          satuan: i.unit,
          catatan: 'Reset stok — mulai dari awal',
          waktu: cap,
        ),
  ];
}

// ---------- Margin per menu (Laporan Margin Tipis, v0.15.0) ----------

/// Status hitungan margin satu menu: terhitung penuh, belum
/// ada resepnya, atau resep ada tapi harga beli bahannya belum
/// diisi (HPP terbaca 0 — bukan berarti marginnya 100%).
enum StatusMargin { terhitung, tanpaResep, hargaBahanKosong }

/// Margin satu menu — atau SATU VARIAN dari menu bervarian
/// (v0.40.0) — dari harga jual vs HPP resep saat ini.
class MarginMenu {
  const MarginMenu({required this.menu, required this.hpp, required this.status, this.varian});
  final MenuItem menu;
  final int hpp;
  final StatusMargin status;

  /// Varian yang diwakili entri ini; null = entri tingkat
  /// menu (menu tanpa varian). Layar rincian memakai ini
  /// untuk mengedit harga/resep/kemasan VARIAN yang benar.
  final VarianMenu? varian;

  /// Harga jual entri ini: harga varian bila bervarian,
  /// selain itu harga menu.
  int get harga => varian?.harga ?? menu.price;

  /// Label tampilan: 'Nama Menu', atau
  /// 'Nama Menu · Nama Varian' untuk entri varian.
  String get label => varian == null ? menu.name : '${menu.name} · ${varian!.nama}';

  int get untung => harga - hpp;

  /// Persen margin dari harga jual: (harga − HPP) ÷ harga × 100.
  double get persen => harga <= 0 ? 0 : untung / harga * 100;
}

/// Margin SEMUA menu, terurut: yang terhitung dulu dengan
/// margin paling tipis di atas (itulah gunanya laporan ini),
/// sisanya menurut abjad nama. Menu bervarian menghasilkan
/// SATU entri PER VARIAN (v0.40.0); menu biasa satu entri.
List<MarginMenu> hitungMarginMenu({required List<MenuItem> menus, required List<Ingredient> ingredients}) {
  final hasil = <MarginMenu>[];
  MarginMenu entri(MenuItem m, VarianMenu? v) {
    final kebutuhan = kebutuhanBahan(m, menus, namaVarian: v?.nama);
    if (kebutuhan.isEmpty) {
      return MarginMenu(menu: m, hpp: 0, status: StatusMargin.tanpaResep, varian: v);
    }
    // Status ditentukan biaya BAHAN: menu yang harga
    // bahannya belum diisi tetap berstatus hargaBahanKosong
    // walau kemasannya sudah diisi (v0.30.0).
    final bahanHpp = hppBahanMenu(m, menus, ingredients, namaVarian: v?.nama);
    final hpp = hppMenu(m, menus, ingredients, namaVarian: v?.nama);
    return MarginMenu(menu: m, hpp: hpp, status: bahanHpp > 0 ? StatusMargin.terhitung : StatusMargin.hargaBahanKosong, varian: v);
  }

  for (final m in menus) {
    if (m.bervarian) {
      for (final v in m.varian) {
        hasil.add(entri(m, v));
      }
    } else {
      hasil.add(entri(m, null));
    }
  }
  hasil.sort((a, b) {
    final aHitung = a.status == StatusMargin.terhitung;
    final bHitung = b.status == StatusMargin.terhitung;
    if (aHitung && bHitung) return a.persen.compareTo(b.persen);
    if (aHitung) return -1;
    if (bHitung) return 1;
    return a.label.compareTo(b.label);
  });
  return hasil;
}

/// Kelas margin menurut ambang yang diatur pengguna
/// (menu HPP & Margin, v0.26.0).
enum KelasMargin { tipis, cukup, tebal }

KelasMargin kelasMargin(double persen, {int batasTipis = 15, int batasCukup = 30}) {
  if (persen < batasTipis) return KelasMargin.tipis;
  if (persen < batasCukup) return KelasMargin.cukup;
  return KelasMargin.tebal;
}

/// Harga jual yang memberi margin [targetPersen] dari HPP,
/// dibulatkan KE ATAS ke kelipatan Rp500 terdekat (harga
/// jual di lapangan selalu angka bulat). HPP 0 → 0 (belum
/// bisa dihitung). Target dijaga 1–90 supaya masuk akal.
int hargaUntukMargin(int hpp, int targetPersen) {
  if (hpp <= 0) return 0;
  final t = targetPersen.clamp(1, 90);
  final mentah = hpp / (1 - t / 100);
  return (mentah / 500).ceil() * 500;
}

/// Satu baris hasil simulasi margin: menu + HPP & harga
/// SESUDAH perubahan persen diterapkan. [persenBaru] null
/// bila menu belum bisa dihitung (tanpa resep / HPP 0).
/// [label] = label entri margin asalnya ('Menu' atau
/// 'Menu · Varian', v0.40.0).
class SimulasiMenu {
  const SimulasiMenu({required this.menu, required this.hppBaru, required this.hargaBaru, required this.persenBaru, required this.label});
  final MenuItem menu;
  final int hppBaru;
  final int hargaBaru;
  final double? persenBaru;
  final String label;
}

/// Hasil simulasi global menu HPP & Margin: harga jual
/// digeser [persenHarga] persen dan harga bahan digeser
/// [persenBahan] persen, TANPA mengubah data apa pun.
/// Agregat hanya menghitung menu yang marginnya terhitung.
class HasilSimulasi {
  const HasilSimulasi({required this.perMenu, required this.rataRataPersen, required this.jumlahTipis});
  final List<SimulasiMenu> perMenu;
  final double rataRataPersen;
  final int jumlahTipis;
}

HasilSimulasi simulasiMargin({
  required List<MenuItem> menus,
  required List<Ingredient> ingredients,
  required int persenHarga,
  required int persenBahan,
  int batasTipis = 15,
}) {
  final dasar = hitungMarginMenu(menus: menus, ingredients: ingredients);
  final perMenu = <SimulasiMenu>[];
  var jumlahPersen = 0.0;
  var terhitung = 0;
  var tipis = 0;
  for (final m in dasar) {
    final hppBaru = (m.hpp * (100 + persenBahan) / 100).round();
    // Harga dasar entri: harga varian untuk entri varian
    // (v0.40.0), harga menu untuk entri biasa.
    final hargaBaru = (m.harga * (100 + persenHarga) / 100).round();
    double? persenBaru;
    if (m.status == StatusMargin.terhitung && hargaBaru > 0) {
      persenBaru = (hargaBaru - hppBaru) / hargaBaru * 100;
      jumlahPersen += persenBaru;
      terhitung++;
      if (persenBaru < batasTipis) tipis++;
    }
    perMenu.add(SimulasiMenu(menu: m.menu, hppBaru: hppBaru, hargaBaru: hargaBaru, persenBaru: persenBaru, label: m.label));
  }
  return HasilSimulasi(
    perMenu: perMenu,
    rataRataPersen: terhitung == 0 ? 0 : jumlahPersen / terhitung,
    jumlahTipis: tipis,
  );
}

/// Jumlah terjual per NAMA menu dari rincian transaksi Lunas
/// pada satu cabang + rentang (dasar kolom "terjual" di
/// Laporan Margin Tipis). Pencocokan per nama, sama seperti
/// Laba Rugi — transaksi lama tanpa rincian tidak terhitung.
Map<String, int> jumlahTerjualPerMenu({
  required List<TxRecord> transactions,
  required String branchId,
  required DateTime dari,
  required DateTime sampai,
}) {
  final awal = DateTime(dari.year, dari.month, dari.day);
  final akhir = DateTime(sampai.year, sampai.month, sampai.day).add(const Duration(days: 1));
  final hasil = <String, int>{};
  for (final t in transactions) {
    if (t.status != 'Lunas') continue;
    if (t.branchId.isNotEmpty && t.branchId != branchId) continue;
    if (t.at.isBefore(awal) || !t.at.isBefore(akhir)) continue;
    for (final l in t.lines) {
      hasil[l.nama] = (hasil[l.nama] ?? 0) + l.qty;
    }
  }
  return hasil;
}

// ---------- Laporan Pengunjung (v0.15.0) ----------

/// Tamu pada satu hari (baris rincian Laporan Pengunjung).
class TamuHari {
  const TamuHari({required this.tanggal, required this.tamu, required this.transaksi});
  final DateTime tanggal;
  final int tamu;
  final int transaksi;
}

/// Ringkasan pengunjung satu rentang: hanya transaksi Lunas
/// yang jumlah tamunya diisi kasir (tamu > 0) yang terhitung —
/// transaksi tanpa catatan tamu tidak dianggap kunjungan
/// kosong, hanya tidak ikut dihitung.
class HasilPengunjung {
  const HasilPengunjung({required this.totalTamu, required this.txTercatat, required this.totalTransaksi, required this.terbanyak, required this.perHari});
  final int totalTamu;

  /// Transaksi Lunas dengan catatan tamu (tamu > 0).
  final int txTercatat;

  /// Semua transaksi Lunas pada rentang + cabang ini.
  final int totalTransaksi;

  /// Tamu terbanyak dalam satu transaksi.
  final int terbanyak;

  /// Rincian per hari, terbaru dulu; hanya hari dengan tamu.
  final List<TamuHari> perHari;

  /// Rata-rata tamu per transaksi TERCATAT.
  double get rataRata => txTercatat == 0 ? 0 : totalTamu / txTercatat;
}

HasilPengunjung hitungPengunjung({
  required List<TxRecord> transactions,
  required String branchId,
  required DateTime dari,
  required DateTime sampai,
}) {
  final awal = DateTime(dari.year, dari.month, dari.day);
  final akhir = DateTime(sampai.year, sampai.month, sampai.day).add(const Duration(days: 1));
  var totalTamu = 0;
  var txTercatat = 0;
  var totalTransaksi = 0;
  var terbanyak = 0;
  final perHariMap = <DateTime, ({int tamu, int tx})>{};
  for (final t in transactions) {
    if (t.status != 'Lunas') continue;
    if (t.branchId.isNotEmpty && t.branchId != branchId) continue;
    if (t.at.isBefore(awal) || !t.at.isBefore(akhir)) continue;
    totalTransaksi++;
    if (t.tamu <= 0) continue;
    txTercatat++;
    totalTamu += t.tamu;
    if (t.tamu > terbanyak) terbanyak = t.tamu;
    final hari = DateTime(t.at.year, t.at.month, t.at.day);
    final lama = perHariMap[hari] ?? (tamu: 0, tx: 0);
    perHariMap[hari] = (tamu: lama.tamu + t.tamu, tx: lama.tx + 1);
  }
  final perHari = perHariMap.entries.map((e) => TamuHari(tanggal: e.key, tamu: e.value.tamu, transaksi: e.value.tx)).toList()
    ..sort((a, b) => b.tanggal.compareTo(a.tanggal));
  return HasilPengunjung(totalTamu: totalTamu, txTercatat: txTercatat, totalTransaksi: totalTransaksi, terbanyak: terbanyak, perHari: perHari);
}

// ---------- Akun Kasir (login kasir PIN, v0.50.0) ----------

/// Satu akun kasir untuk login di awal aplikasi (permintaan
/// Adnan 2026-12-17: jelas siapa yang pegang kasir tiap
/// shift, bukan nama ketik bebas). Daftar kasir dikelola
/// pemilik di Pengaturan → Kelola Kasir; selama daftarnya
/// KOSONG aplikasi berjalan persis seperti sebelumnya (tanpa
/// layar login) — instalasi lama tidak terkunci sesudah
/// update. PIN disimpan sebagai hash saja (pola hashPin yang
/// sama dengan PIN pemilik), tidak pernah PIN mentah.
/// Tersimpan lokal + ikut sinkron lewat blob ekstra sublist
/// 'kasir', jadi daftar yang sama muncul di semua perangkat.
class AkunKasir {
  AkunKasir({String? id, required this.nama, required this.pinHash, String peran = peranKasir})
      : id = id ?? 'k${DateTime.now().microsecondsSinceEpoch}',
        peran = peran == peranOwner || peran == peranSuperadmin ? peran : peranKasir;

  /// Nilai peran (v0.52.0): Owner memegang semua halaman &
  /// pengaturan; Kasir fokus jualan, buka/tutup kasir, dapur.
  /// Superadmin (v0.56.0) di atas Owner — BUKAN akun di
  /// daftar kasir, hanya akun sintetis jalan darurat yang
  /// dibuat shell sesudah PIN tersembunyinya terbukti;
  /// tidak pernah tersimpan di daftar / ikut sinkron.
  static const peranOwner = 'owner';
  static const peranKasir = 'kasir';
  static const peranSuperadmin = 'superadmin';

  final String id;
  String nama;
  String pinHash;

  /// 'owner', 'kasir' (v0.52.0), atau 'superadmin'
  /// (v0.56.0, sintetis saja). Akun lama sebelum v0.52.0
  /// tidak punya field peran di JSON → terbaca 'kasir'.
  String peran;

  bool get isSuperadmin => peran == peranSuperadmin;

  /// Hak Owner ke atas: Superadmin memegang semua hak
  /// Owner, jadi semua gerbang halaman/aksi Owner cukup
  /// memeriksa ini.
  bool get isOwner => peran == peranOwner || isSuperadmin;
  String get labelPeran => isSuperadmin ? 'Superadmin' : (isOwner ? 'Owner' : 'Kasir');

  Map<String, dynamic> toJson() => {'id': id, 'nama': nama, 'pinHash': pinHash, 'peran': peran};

  factory AkunKasir.fromJson(Map<String, dynamic> j) => AkunKasir(
        id: j['id'] as String?,
        nama: j['nama'] as String? ?? '',
        pinHash: j['pinHash'] as String? ?? '',
        peran: j['peran'] as String? ?? peranKasir,
      );
}

/// Apakah daftar akun punya minimal satu Owner (v0.52.0).
bool adaOwnerAkun(List<AkunKasir> daftar) => daftar.any((k) => k.isOwner);

/// Alasan penolakan menghapus akun [target], atau null bila
/// boleh (v0.52.0). Dua pagar: Owner terakhir tidak bisa
/// dihapus (aplikasi tidak boleh terkunci tanpa Owner), dan
/// akun yang sedang login tidak bisa menghapus dirinya.
String? alasanTolakHapusAkun(List<AkunKasir> daftar, AkunKasir target, {String? loginId, bool olehSuperadmin = false}) {
  // Superadmin (v0.56.0) menembus pagar ini: itu gunanya
  // pintu darurat, dan Superadmin bukan akun di daftar
  // sehingga tidak ada "menghapus diri sendiri".
  if (olehSuperadmin) return null;
  if (loginId != null && target.id == loginId) {
    return 'Akun yang sedang login tidak bisa menghapus dirinya sendiri. Ganti Kasir dulu, lalu hapus dari akun Owner lain.';
  }
  if (target.isOwner && daftar.where((k) => k.isOwner).length <= 1) {
    return 'Ini Owner satu-satunya — tidak bisa dihapus. Buat akun Owner lain dulu.';
  }
  return null;
}

/// Alasan penolakan mengubah peran [target] menjadi
/// [peranBaru], atau null bila boleh (v0.52.0). Menurunkan
/// Owner terakhir jadi Kasir ditolak, begitu juga akun yang
/// sedang login menurunkan dirinya sendiri.
String? alasanTolakUbahPeran(List<AkunKasir> daftar, AkunKasir target, String peranBaru, {String? loginId, bool olehSuperadmin = false}) {
  if (olehSuperadmin) return null;
  if (peranBaru == target.peran) return null;
  if (target.isOwner && peranBaru != AkunKasir.peranOwner) {
    if (loginId != null && target.id == loginId) {
      return 'Akun yang sedang login tidak bisa menurunkan dirinya sendiri jadi Kasir. Ganti Kasir dulu, lalu ubah dari akun Owner lain.';
    }
    if (daftar.where((k) => k.isOwner).length <= 1) {
      return 'Ini Owner satu-satunya — tidak bisa diturunkan jadi Kasir. Buat akun Owner lain dulu.';
    }
  }
  return null;
}

/// PIN yang dimasukkan cocok dengan PIN akun Owner mana pun
/// yang terdaftar? Dipakai gerbang Batal/Refund oleh kasir
/// (v0.52.0) — [pinHash] adalah hash pola yang sama dengan
/// login (hashPin), bukan PIN mentah.
bool pinOwnerCocok(List<AkunKasir> daftar, String pinHash) =>
    pinHash.isNotEmpty && daftar.any((k) => k.isOwner && k.pinHash == pinHash);

// ---------- Superadmin tersembunyi (v0.56.0) ----------

/// Id + nama akun sintetis Superadmin. Nama ini yang
/// tercap di sesi, transaksi, dan catatan login perangkat
/// — jejaknya jujur, tapi PIN-nya tidak pernah muncul di
/// mana pun.
const idSuperadmin = 'superadmin';
const namaSuperadmin = 'Superadmin';

/// Akun sintetis Superadmin: dibuat shell sesudah PIN
/// tersembunyi terbukti di layar login. Tidak ada di
/// daftar kasir, tidak tersimpan, tidak ikut sinkron —
/// hanya hidup selama jalan aplikasi ini.
AkunKasir akunSuperadmin() => AkunKasir(
      id: idSuperadmin,
      nama: namaSuperadmin,
      pinHash: '',
      peran: AkunKasir.peranSuperadmin,
    );

/// Hash PIN Superadmin (sha256 + garam tetap). PIN aslinya
/// tidak pernah ditulis di kode, catatan, atau sinkron —
/// hanya hash ini yang dibandingkan.
const _hashPinSuperadmin = 'a4859ba78d28f10a07527bf5f2c0c9a13cacbffe049bdfe3e6bba106d0a42146';

bool pinSuperadminCocok(String pin) =>
    sha256.convert(utf8.encode('avoera-superadmin:$pin')).toString() == _hashPinSuperadmin;

/// Penjaga batas coba pintu Superadmin (v0.56.0): 5 kali
/// PIN salah berturut-turut mengunci pintu 5 menit di
/// perangkat ini. Login akun biasa tidak terpengaruh.
/// Keadaan disimpan lokal per perangkat (store.dart) supaya
/// mengunci tidak bisa dilewati dengan menutup aplikasi.
class PenjagaSuperadmin {
  PenjagaSuperadmin({this.gagalBerturut = 0, this.terkunciSampai});

  static const batasGagal = 5;
  static const lamaKunci = Duration(minutes: 5);

  int gagalBerturut;
  DateTime? terkunciSampai;

  bool terkunci(DateTime sekarang) => terkunciSampai != null && sekarang.isBefore(terkunciSampai!);

  /// Sisa kunci dalam menit (dibulatkan ke atas, minimal 1)
  /// untuk pesan ke pengguna.
  int sisaMenitKunci(DateTime sekarang) {
    final sampai = terkunciSampai;
    if (sampai == null) return 0;
    final sisa = sampai.difference(sekarang);
    if (sisa.isNegative) return 0;
    final menit = (sisa.inSeconds + 59) ~/ 60;
    return menit < 1 ? 1 : menit;
  }

  /// Catat satu PIN salah; mencapai batas = kunci mulai.
  /// Mengembalikan true bila percobaan ini yang mengunci.
  bool catatSalah(DateTime sekarang) {
    gagalBerturut++;
    if (gagalBerturut >= batasGagal) {
      terkunciSampai = sekarang.add(lamaKunci);
      gagalBerturut = 0;
      return true;
    }
    return false;
  }

  /// PIN benar: hitungan salah dibersihkan.
  void catatBenar() {
    gagalBerturut = 0;
    terkunciSampai = null;
  }

  Map<String, dynamic> toJson() => {
        'gagalBerturut': gagalBerturut,
        'terkunciSampai': terkunciSampai?.toIso8601String(),
      };

  factory PenjagaSuperadmin.fromJson(Map<String, dynamic> j) => PenjagaSuperadmin(
        gagalBerturut: (j['gagalBerturut'] as num?)?.toInt() ?? 0,
        terkunciSampai: DateTime.tryParse(j['terkunciSampai'] as String? ?? ''),
      );
}

// ---------- Catatan login perangkat (SSO, v0.55.0) ----------

/// Satu catatan masuk akun kasir di satu perangkat
/// (v0.55.0, permintaan Adnan: satu akun satu perangkat
/// kayak single sign-on). Tersimpan lokal + ikut sinkron
/// sebagai baris sendiri-sendiri jenis 'loginPerangkat',
/// jadi semua perangkat tahu akun mana sedang dipegang
/// perangkat mana. [keluarPada] null = masih aktif.
/// [caraKeluar]: 'sendiri' (Ganti Kasir/keluar akun),
/// 'owner' (dikeluarkan paksa Owner dari halaman log),
/// 'kedaluwarsa' (detak berhenti >24 jam lalu akun dipakai
/// perangkat lain). [terakhirAktif] adalah detak jantung:
/// diperbarui mengikuti sinkron, dihemat >5 menit.
class CatatanLogin {
  CatatanLogin({
    String? id,
    required this.akunId,
    required this.namaAkun,
    required this.deviceId,
    required this.namaPerangkat,
    required this.masukPada,
    DateTime? terakhirAktif,
    this.keluarPada,
    this.caraKeluar,
  })  : id = id ?? 'l${masukPada.microsecondsSinceEpoch}',
        terakhirAktif = terakhirAktif ?? masukPada;

  final String id;
  final String akunId;
  final String namaAkun;
  final String deviceId;
  String namaPerangkat;
  final DateTime masukPada;
  DateTime terakhirAktif;
  DateTime? keluarPada;
  String? caraKeluar;

  bool get aktif => keluarPada == null;

  /// Label cara keluar untuk halaman log.
  String get labelCaraKeluar => switch (caraKeluar) {
        'owner' => 'dikeluarkan Owner',
        'kedaluwarsa' => 'kedaluwarsa (perangkat lama tidak aktif)',
        _ => 'keluar sendiri',
      };

  Map<String, dynamic> toJson() => {
        'id': id,
        'akunId': akunId,
        'namaAkun': namaAkun,
        'deviceId': deviceId,
        'namaPerangkat': namaPerangkat,
        'masukPada': masukPada.toIso8601String(),
        'terakhirAktif': terakhirAktif.toIso8601String(),
        'keluarPada': keluarPada?.toIso8601String(),
        'caraKeluar': caraKeluar,
      };

  factory CatatanLogin.fromJson(Map<String, dynamic> j) => CatatanLogin(
        id: j['id'] as String?,
        akunId: j['akunId'] as String? ?? '',
        namaAkun: j['namaAkun'] as String? ?? '',
        deviceId: j['deviceId'] as String? ?? '',
        namaPerangkat: j['namaPerangkat'] as String? ?? 'Perangkat lain',
        masukPada: DateTime.tryParse(j['masukPada'] as String? ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0),
        terakhirAktif: DateTime.tryParse(j['terakhirAktif'] as String? ?? ''),
        keluarPada: DateTime.tryParse(j['keluarPada'] as String? ?? ''),
        caraKeluar: j['caraKeluar'] as String?,
      );
}

/// Batas detak jantung sebelum catatan aktif dianggap
/// kedaluwarsa (v0.55.0): perangkat yang hilang/rusak/
/// install ulang tidak mengunci akun selamanya, tapi kasir
/// yang offline SEHARIAN tidak terkunci — kedaluwarsa hanya
/// membuka jalan login BARU di perangkat lain sesudah
/// 24 jam tanpa detak, tidak pernah mengeluarkan kasir
/// yang sedang jualan di perangkatnya sendiri.
const batasKedaluwarsaLogin = Duration(hours: 24);

/// Catatan aktif yang sedang memegang [akunId] di perangkat
/// LAIN dan belum kedaluwarsa — penghalang login SSO.
/// null = akun bebas dipakai perangkat ini.
CatatanLogin? pemegangAkunDiPerangkatLain(
  List<CatatanLogin> catatan, {
  required String akunId,
  required String deviceId,
  required DateTime sekarang,
}) {
  CatatanLogin? terbaru;
  for (final c in catatan) {
    if (!c.aktif || c.akunId != akunId || c.deviceId == deviceId) continue;
    if (sekarang.difference(c.terakhirAktif) > batasKedaluwarsaLogin) continue;
    if (terbaru == null || c.masukPada.isAfter(terbaru.masukPada)) terbaru = c;
  }
  return terbaru;
}

/// Pesan penolakan login SSO (v0.55.0): menyebut perangkat
/// pemegang + sejak kapan, dan jalan keluarnya. Null =
/// boleh masuk.
String? alasanTolakMasukAkun(
  List<CatatanLogin> catatan, {
  required AkunKasir akun,
  required String deviceId,
  required DateTime sekarang,
}) {
  final pemegang = pemegangAkunDiPerangkatLain(catatan, akunId: akun.id, deviceId: deviceId, sekarang: sekarang);
  if (pemegang == null) return null;
  final sejak = pemegang.masukPada;
  final jam = '${sejak.hour.toString().padLeft(2, '0')}:${sejak.minute.toString().padLeft(2, '0')}';
  final hariSama = sejak.year == sekarang.year && sejak.month == sekarang.month && sejak.day == sekarang.day;
  final sejakTeks = hariSama ? 'sejak jam $jam' : 'sejak ${sejak.day}/${sejak.month}/${sejak.year} jam $jam';
  return 'Akun ${akun.nama} sedang masuk di ${pemegang.namaPerangkat} $sejakTeks. '
      'Keluar dulu dari perangkat itu (Ganti Kasir), atau minta Owner mengeluarkannya dari Pengaturan → Perangkat & Log Masuk.';
}

/// Gabung catatan login lokal + salinan segar dari awan
/// (v0.55.0, fungsi murni): gabungan per id; untuk id yang
/// sama salinan yang DETAKNYA paling baru menang — catatan
/// yang baru ditutup Owner di awan tidak hidup lagi oleh
/// salinan aktif lama di perangkat ini, dan sebaliknya
/// detak terbaru perangkat ini tidak mundur.
List<CatatanLogin> gabungCatatanLogin(List<CatatanLogin> lokal, List<CatatanLogin> segar) {
  final hasil = <String, CatatanLogin>{for (final c in lokal) c.id: c};
  for (final s in segar) {
    final lama = hasil[s.id];
    if (lama == null) {
      hasil[s.id] = s;
    } else if (!lama.aktif && s.aktif) {
      // Sudah tertutup di sini: tidak dibuka lagi oleh
      // salinan aktif dari mana pun.
      continue;
    } else if (!s.aktif && lama.aktif) {
      // Tertutup di awan (mis. dikeluarkan Owner): menang
      // atas salinan aktif lokal.
      hasil[s.id] = s;
    } else if (s.terakhirAktif.isAfter(lama.terakhirAktif)) {
      hasil[s.id] = s;
    }
  }
  return hasil.values.toList()..sort((a, b) => b.masukPada.compareTo(a.masukPada));
}

// ---------- Sesi Kasir (Buka & Tutup Kasir, v0.15.0) ----------

/// Satu sesi kasir: dibuka dengan modal awal, ditutup dengan
/// hitung fisik uang di laci. Penjualan TIDAK pernah diblokir
/// sesi — transaksi di luar sesi tetap tercatat, hanya tidak
/// masuk ringkasan sesi mana pun (aturan Adnan: peringatan
/// boleh, menghalangi jangan). Tersimpan lokal + ikut sinkron
/// lewat blob ekstra (sejak v0.22.0).
class SesiKasir {
  SesiKasir({
    String? id,
    required this.branchId,
    required this.dibukaPada,
    required this.modalAwal,
    this.namaKasir = '',
    this.kasirId,
    this.ditutupPada,
    this.tunaiFisik,
    this.pengeluaranLaci,
    this.potonganQris,
    this.catatan = '',
    this.ditutupOleh,
    this.perangkatBuka,
    this.perangkatTutup,
  }) : id = id ?? 's${dibukaPada.microsecondsSinceEpoch}';

  final String id;
  final String branchId;
  final DateTime dibukaPada;
  final int modalAwal;
  final String namaKasir;

  /// Id akun kasir yang membuka sesi ini (v0.50.0, login
  /// kasir PIN). null = dibuka tanpa login (nama ketik bebas)
  /// atau sesi lama sebelum kolom ini ada.
  final String? kasirId;

  /// null = sesi masih terbuka. Kolom-kolom tutup di bawah
  /// terisi saat sesi ditutup.
  DateTime? ditutupPada;
  int? tunaiFisik;
  int? pengeluaranLaci;

  /// Potongan QRIS sesi ini (v0.59.0, permintaan klien
  /// 20 Des): biaya/pajak QRIS yang langsung memotong
  /// sebelum uang masuk rekening, diisi kasir saat tutup
  /// (terisi awal perkiraan 0,7% penjualan QRIS). Uang
  /// QRIS tidak masuk laci, tapi QRIS bersihnya kini ikut
  /// terkalkulasi di bagian bawah lembar Tutup Kasir.
  /// null = sesi lama sebelum kolom ini ada / belum
  /// ditutup.
  int? potonganQris;
  String catatan;

  /// Nama kasir yang menutup sesi ini (v0.50.0) — boleh orang
  /// yang berbeda dari yang membuka (sesi menggantung sering
  /// ditutup kasir shift berikutnya); yang penting tercatat
  /// siapa yang menutup. null = ditutup tanpa login / sesi
  /// lama / ditutup otomatis.
  String? ditutupOleh;

  /// Nama perangkat yang membuka / menutup sesi ini
  /// (v0.55.0, multi device): jelas kasir dibuka dari
  /// tablet mana dan ditutup dari HP mana. null = sesi
  /// lama sebelum kolom ini ada.
  String? perangkatBuka;
  String? perangkatTutup;

  bool get terbuka => ditutupPada == null;

  /// Uang tunai yang SEHARUSNYA ada di laci saat tutup:
  /// modal awal + penjualan tunai − pengeluaran dari laci.
  int tunaiSeharusnya(RingkasanSesi r) => modalAwal + r.totalTunai - (pengeluaranLaci ?? 0);

  /// Selisih hitung fisik vs seharusnya: 0 pas, positif lebih,
  /// negatif kurang. Murni soal uang tunai di laci — QRIS
  /// tidak ikut selisih laci (v0.59.0).
  int selisih(RingkasanSesi r) => (tunaiFisik ?? 0) - tunaiSeharusnya(r);

  /// QRIS bersih yang masuk rekening (v0.59.0): penjualan
  /// QRIS sesi ini dikurangi potongannya.
  int qrisBersih(RingkasanSesi r) => r.totalQris - (potonganQris ?? 0);

  /// Total keseluruhan sesi (v0.59.0): seharusnya di laci
  /// + QRIS bersih masuk rekening — angka bawah yang
  /// diminta klien supaya QRIS ikut terkalkulasi.
  int totalKeseluruhan(RingkasanSesi r) => tunaiSeharusnya(r) + qrisBersih(r);

  Map<String, dynamic> toJson() => {
        'id': id,
        'branchId': branchId,
        'dibukaPada': dibukaPada.toIso8601String(),
        'modalAwal': modalAwal,
        'namaKasir': namaKasir,
        'kasirId': kasirId,
        'ditutupPada': ditutupPada?.toIso8601String(),
        'tunaiFisik': tunaiFisik,
        'pengeluaranLaci': pengeluaranLaci,
        'potonganQris': potonganQris,
        'catatan': catatan,
        'ditutupOleh': ditutupOleh,
        'perangkatBuka': perangkatBuka,
        'perangkatTutup': perangkatTutup,
      };

  factory SesiKasir.fromJson(Map<String, dynamic> j) => SesiKasir(
        id: j['id'] as String?,
        branchId: j['branchId'] as String? ?? '',
        dibukaPada: DateTime.tryParse(j['dibukaPada'] as String? ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0),
        modalAwal: (j['modalAwal'] as num?)?.toInt() ?? 0,
        namaKasir: j['namaKasir'] as String? ?? '',
        kasirId: j['kasirId'] as String?,
        ditutupPada: DateTime.tryParse(j['ditutupPada'] as String? ?? ''),
        tunaiFisik: (j['tunaiFisik'] as num?)?.toInt(),
        pengeluaranLaci: (j['pengeluaranLaci'] as num?)?.toInt(),
        potonganQris: (j['potonganQris'] as num?)?.toInt(),
        catatan: j['catatan'] as String? ?? '',
        ditutupOleh: j['ditutupOleh'] as String?,
        perangkatBuka: j['perangkatBuka'] as String?,
        perangkatTutup: j['perangkatTutup'] as String?,
      );
}

/// Ringkasan angka satu sesi dari transaksi + pengeluaran
/// yang jatuh di jendela waktunya (dibuka s.d. ditutup;
/// sesi terbuka = sampai sekarang).
class RingkasanSesi {
  const RingkasanSesi({
    required this.jumlahTransaksi,
    required this.totalPenjualan,
    required this.totalTunai,
    required this.totalQris,
    required this.totalDiskon,
    required this.totalPengeluaran,
  });

  final int jumlahTransaksi;
  final int totalPenjualan;
  final int totalTunai;
  final int totalQris;
  final int totalDiskon;

  /// Semua pengeluaran tercatat pada jendela sesi (dasar
  /// isian awal "pengeluaran dari laci" saat tutup kasir —
  /// kasir boleh membetulkannya bila ada yang dibayar
  /// lewat transfer, bukan dari laci).
  final int totalPengeluaran;
}

RingkasanSesi ringkasSesi({
  required SesiKasir sesi,
  required List<TxRecord> transactions,
  required List<Pengeluaran> expenses,
}) {
  bool diJendela(DateTime t) => !t.isBefore(sesi.dibukaPada) && (sesi.ditutupPada == null || !t.isAfter(sesi.ditutupPada!));
  bool diCabang(String b) => b.isEmpty || b == sesi.branchId;
  var n = 0;
  var jual = 0;
  var diskon = 0;
  var keluar = 0;
  final terpilih = <TxRecord>[];
  for (final t in transactions) {
    if (t.status != 'Lunas' || !diCabang(t.branchId) || !diJendela(t.at)) continue;
    n++;
    jual += t.total;
    diskon += t.diskon;
    terpilih.add(t);
  }
  // Per metode dihitung persis (v0.35.0): Multi dipecah,
  // Transfer Bank/E-Wallet TIDAK lagi kehitung tunai.
  final perMetode = totalPerMetode(terpilih);
  final tunai = perMetode['Tunai'] ?? 0;
  final qris = perMetode['QRIS'] ?? 0;
  for (final e in expenses) {
    if (!diCabang(e.branchId) || !diJendela(e.tanggal)) continue;
    keluar += e.jumlah;
  }
  return RingkasanSesi(jumlahTransaksi: n, totalPenjualan: jual, totalTunai: tunai, totalQris: qris, totalDiskon: diskon, totalPengeluaran: keluar);
}

/// Perkiraan potongan QRIS (v0.59.0): 0,7% dari penjualan
/// QRIS, dibulatkan — isian awal kolom Potongan QRIS di
/// lembar Tutup Kasir. Kasir bebas mengubah/mengosongkan
/// sesuai potongan sebenarnya dari penyedia QRIS-nya.
int perkiraanPotonganQris(int totalQris) => (totalQris * 0.007).round();

// ---------- Pengeluaran & Laba Rugi ----------

/// Kategori pengeluaran bawaan yang ditawarkan formulir
/// (nilainya disimpan sebagai teks biasa; kategori di luar
/// daftar ini dari data lama tetap tampil apa adanya).
const kategoriPengeluaran = ['Sewa', 'Gaji', 'Listrik & Air', 'Bahan Tambahan', 'Kemasan', 'Transport', 'Perawatan', 'Lainnya'];

/// Kategori pengeluaran menurut KELOMPOKNYA (v0.27.0,
/// diminta Adnan: pengeluaran terbagi dua) — 'bahan' untuk
/// bahan baku yang ikut HPP, 'operasional' untuk biaya
/// jalan usaha. Formulir menawarkan kategori sesuai
/// kelompok yang dipilih.
const kategoriPengeluaranBahan = ['Bahan Baku', 'Bahan Tambahan', 'Kemasan', 'Gas & Es', 'Lainnya'];
const kategoriPengeluaranOperasional = ['Sewa', 'Gaji', 'Listrik & Air', 'Transport', 'Perawatan', 'Promosi', 'Lainnya'];

/// Kelompok pengeluaran untuk data LAMA (sebelum kolom
/// kelompok ada): kategori bahan yang dikenal masuk
/// 'bahan', sisanya 'operasional'.
String kelompokPengeluaranLama(String kategori) => (kategori == 'Bahan Baku' || kategori == 'Bahan Tambahan' || kategori == 'Kemasan') ? 'bahan' : 'operasional';

/// Satu catatan pengeluaran operasional (fitur Laporan Laba
/// Rugi, diminta Adnan 2026-11-16): sewa, gaji, listrik, dll —
/// uang keluar di LUAR pembelian bahan lewat kasir. Tersimpan
/// LOKAL di perangkat (belum ikut sinkron, seperti mutasi &
/// pemberitahuan) dan tercatat per cabang.
class Pengeluaran {
  Pengeluaran({
    String? id,
    required this.tanggal,
    required this.kategori,
    this.keterangan = '',
    required this.jumlah,
    this.branchId = '',
    this.kelompok = 'operasional',
    this.dicatatOleh = '',
  }) : id = id ?? 'p${DateTime.now().microsecondsSinceEpoch}';

  final String id;
  final DateTime tanggal;
  final String kategori;
  final String keterangan;

  /// Jumlah keluar (Rp, selalu positif).
  final int jumlah;
  final String branchId;

  /// Kelompok pengeluaran (v0.27.0): 'bahan' = bahan baku
  /// (ikut HPP), 'operasional' = biaya jalan usaha.
  final String kelompok;

  /// Nama akun yang mencatat pengeluaran ini (v0.57.0,
  /// kasir kini bisa mencatat pengeluaran sendiri) —
  /// dicap shell dari akun yang sedang login, ikut sinkron,
  /// tampil di daftar. Kosong = catatan lama sebelum
  /// v0.57.0 / tanpa akun. Edit TIDAK mengganti pencatat
  /// asal supaya jejaknya tidak hilang.
  final String dicatatOleh;

  Pengeluaran salin({DateTime? tanggal, String? kategori, String? keterangan, int? jumlah, String? branchId, String? kelompok, String? dicatatOleh}) => Pengeluaran(
        id: id,
        tanggal: tanggal ?? this.tanggal,
        kategori: kategori ?? this.kategori,
        keterangan: keterangan ?? this.keterangan,
        jumlah: jumlah ?? this.jumlah,
        branchId: branchId ?? this.branchId,
        kelompok: kelompok ?? this.kelompok,
        dicatatOleh: dicatatOleh ?? this.dicatatOleh,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'tanggal': tanggal.toIso8601String(),
        'kategori': kategori,
        'keterangan': keterangan,
        'jumlah': jumlah,
        'branchId': branchId,
        'kelompok': kelompok,
        'dicatatOleh': dicatatOleh,
      };

  factory Pengeluaran.fromJson(Map<String, dynamic> j) => Pengeluaran(
        id: j['id'] as String? ?? '',
        tanggal: DateTime.tryParse(j['tanggal'] as String? ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0),
        kategori: j['kategori'] as String? ?? 'Lainnya',
        keterangan: j['keterangan'] as String? ?? '',
        jumlah: (j['jumlah'] as num?)?.toInt() ?? 0,
        branchId: j['branchId'] as String? ?? '',
        kelompok: j['kelompok'] as String? ?? kelompokPengeluaranLama(j['kategori'] as String? ?? ''),
        dicatatOleh: j['dicatatOleh'] as String? ?? '',
      );
}

/// Satu catatan pemasukan SELAIN penjualan kasir (v0.27.0,
/// diminta Adnan bersama pembagian pengeluaran bahan baku
/// vs operasional): modal masuk, pendapatan lain-lain, dll.
/// Penjualan TIDAK dicatat di sini — penjualan terbaca
/// otomatis dari transaksi kasir. Tersimpan lokal + ikut
/// sinkron lewat blob ekstra, tercatat per cabang.
class Pemasukan {
  Pemasukan({
    String? id,
    required this.tanggal,
    this.keterangan = '',
    required this.jumlah,
    this.branchId = '',
  }) : id = id ?? 'i${DateTime.now().microsecondsSinceEpoch}';

  final String id;
  final DateTime tanggal;
  final String keterangan;

  /// Jumlah masuk (Rp, selalu positif).
  final int jumlah;
  final String branchId;

  Pemasukan salin({DateTime? tanggal, String? keterangan, int? jumlah, String? branchId}) => Pemasukan(
        id: id,
        tanggal: tanggal ?? this.tanggal,
        keterangan: keterangan ?? this.keterangan,
        jumlah: jumlah ?? this.jumlah,
        branchId: branchId ?? this.branchId,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'tanggal': tanggal.toIso8601String(),
        'keterangan': keterangan,
        'jumlah': jumlah,
        'branchId': branchId,
      };

  factory Pemasukan.fromJson(Map<String, dynamic> j) => Pemasukan(
        id: j['id'] as String? ?? '',
        tanggal: DateTime.tryParse(j['tanggal'] as String? ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0),
        keterangan: j['keterangan'] as String? ?? '',
        jumlah: (j['jumlah'] as num?)?.toInt() ?? 0,
        branchId: j['branchId'] as String? ?? '',
      );
}

/// Hasil hitung Laporan Laba Rugi satu periode & cabang.
/// HPP dihitung dari resep menu & harga beli bahan SAAT INI
/// (bukan saat transaksi terjadi — aplikasi tidak menyimpan
/// potret HPP per penjualan). Baris penjualan yang menunya
/// sudah dihapus / belum punya resep tidak bisa dihitung
/// modalnya: dihitung di [barisTakDikenal] supaya layar bisa
/// memperingatkan bahwa laba sebenarnya lebih kecil.
class HasilLabaRugi {
  HasilLabaRugi({
    required this.pendapatan,
    required this.jumlahTx,
    required this.hpp,
    required this.totalBiaya,
    required this.rincianBiaya,
    required this.barisTakDikenal,
    required this.adaTxTanpaRincian,
    this.pendapatanLain = 0,
    this.biayaBahan = 0,
    this.biayaOperasional = 0,
    this.barisTakaranJanggal = 0,
    this.barisBahanHilang = 0,
  });

  final int pendapatan;
  final int jumlahTx;
  final int hpp;
  final int totalBiaya;

  /// Pemasukan selain penjualan dalam periode (v0.27.0).
  final int pendapatanLain;

  /// Total pengeluaran kelompok bahan baku (v0.27.0).
  final int biayaBahan;

  /// Total pengeluaran kelompok operasional (v0.27.0).
  final int biayaOperasional;

  /// (kategori, total) terurut terbesar dulu.
  final List<(String, int)> rincianBiaya;
  final int barisTakDikenal;
  final bool adaTxTanpaRincian;

  /// Baris transaksi yang resepnya memuat takaran janggal
  /// (≥1 kg/liter per porsi, v0.62.2) — takaran itu tidak
  /// ikut dihitung HPP, layar memperingatkan supaya
  /// satuan resepnya dibetulkan pemilik.
  final int barisTakaranJanggal;

  /// Baris transaksi yang resepnya menunjuk bahan yang
  /// sudah terhapus (v0.62.2) — modalnya belum terhitung
  /// penuh, disebut terus terang di catatan laporan.
  final int barisBahanHilang;

  int get labaKotor => pendapatan - hpp;
  int get labaBersih => labaKotor + pendapatanLain - totalBiaya;

  /// Margin laba kotor terhadap pendapatan (0..1); 0 bila
  /// belum ada pendapatan.
  double get marginKotor => pendapatan <= 0 ? 0 : labaKotor / pendapatan;
}

/// Hitung laba rugi murni dari data yang ada. [dari]/[sampai]
/// inklusif per hari kalender. Hanya transaksi 'Lunas' yang
/// dihitung sebagai pendapatan. Cabang mengikuti pola aplikasi:
/// catatan bercabang kosong (data lama) ikut di semua cabang.
HasilLabaRugi hitungLabaRugi({
  required List<TxRecord> transactions,
  required List<MenuItem> menus,
  required List<Ingredient> ingredients,
  required List<Pengeluaran> expenses,
  required String branchId,
  required DateTime dari,
  required DateTime sampai,
  List<Pemasukan> pemasukan = const [],

  /// Riwayat mutasi untuk harga rata-rata kloter
  /// (v0.62.1): HPP memakai harga yang sama dengan
  /// Laporan Arus Stok. Kosong = harga beli bahan.
  List<MutasiStok> mutasi = const [],
}) {
  final awal = DateTime(dari.year, dari.month, dari.day);
  final akhir = DateTime(sampai.year, sampai.month, sampai.day).add(const Duration(days: 1));
  bool diRentang(DateTime t) => !t.isBefore(awal) && t.isBefore(akhir);
  bool diCabang(String b) => b.isEmpty || b == branchId;

  final menuPerNama = <String, MenuItem>{};
  for (final m in menus) {
    menuPerNama.putIfAbsent(m.name, () => m);
  }

  var pendapatan = 0;
  var jumlahTx = 0;
  var hpp = 0;
  var takDikenal = 0;
  var takaranJanggal = 0;
  var bahanHilang = 0;
  var adaTxLama = false;
  for (final t in transactions) {
    if (t.status != 'Lunas' || !diCabang(t.branchId) || !diRentang(t.at)) continue;
    pendapatan += t.total;
    jumlahTx++;
    if (t.lines.isEmpty) {
      adaTxLama = true;
      continue;
    }
    for (final l in t.lines) {
      final m = menuPerNama[l.nama];
      // Nama varian dari keterangan baris (v0.62.0): tanpa ini
      // menu bervarian selalu terlihat "tanpa resep" (resep
      // tingkat menu memang kosong pada Model B) dan HPP laba
      // rugi jadi Rp0 walau resep varian sudah diinput —
      // laporan klien 22 Des.
      final namaVarian = namaVarianDariTeks(l.keterangan);
      if (m == null || kebutuhanBahan(m, menus, ingredients: ingredients, namaVarian: namaVarian).isEmpty) {
        takDikenal++;
        continue;
      }
      final masalah = masalahResepMenu(m, menus, ingredients, namaVarian: namaVarian);
      if (masalah.janggal > 0) takaranJanggal++;
      if (masalah.bahanHilang > 0) bahanHilang++;
      hpp += hppMenu(m, menus, ingredients, namaVarian: namaVarian, mutasi: mutasi) * l.qty;
    }
  }

  var totalBiaya = 0;
  var biayaBahan = 0;
  var biayaOperasional = 0;
  final perKategori = <String, int>{};
  for (final e in expenses) {
    if (!diCabang(e.branchId) || !diRentang(e.tanggal)) continue;
    totalBiaya += e.jumlah;
    if (e.kelompok == 'bahan') {
      biayaBahan += e.jumlah;
    } else {
      biayaOperasional += e.jumlah;
    }
    perKategori[e.kategori] = (perKategori[e.kategori] ?? 0) + e.jumlah;
  }
  final rincian = perKategori.entries.map((e) => (e.key, e.value)).toList()..sort((a, b) => b.$2.compareTo(a.$2));

  var pendapatanLain = 0;
  for (final p in pemasukan) {
    if (!diCabang(p.branchId) || !diRentang(p.tanggal)) continue;
    pendapatanLain += p.jumlah;
  }

  return HasilLabaRugi(
    pendapatan: pendapatan,
    jumlahTx: jumlahTx,
    hpp: hpp,
    totalBiaya: totalBiaya,
    rincianBiaya: rincian,
    barisTakDikenal: takDikenal,
    adaTxTanpaRincian: adaTxLama,
    pendapatanLain: pendapatanLain,
    biayaBahan: biayaBahan,
    biayaOperasional: biayaOperasional,
    barisTakaranJanggal: takaranJanggal,
    barisBahanHilang: bahanHilang,
  );
}

// ---------- Hutang ----------

/// Satu catatan hutang usaha (fitur Laporan Hutang v0.11.0,
/// diminta Adnan sebagai bagian update besar): uang yang
/// dipinjam usaha dari pemasok / orang / pihak lain, dicatat
/// manual oleh pemilik. Tersimpan LOKAL di perangkat (belum
/// ikut sinkron, seperti pengeluaran & mutasi) dan tercatat
/// per cabang. Dipakai juga oleh Neraca (total belum lunas)
/// dan Arus Kas (hutang baru = masuk, pelunasan = keluar).
class Hutang {
  Hutang({
    String? id,
    required this.tanggal,
    required this.kreditur,
    this.keterangan = '',
    required this.jumlah,
    this.jatuhTempo,
    this.lunas = false,
    this.tanggalLunas,
    this.branchId = '',
  }) : id = id ?? 'h${DateTime.now().microsecondsSinceEpoch}';

  final String id;

  /// Tanggal hutang dibuat / uang diterima.
  final DateTime tanggal;

  /// Nama pihak yang memberi hutang (pemasok, orang, bank).
  final String kreditur;
  final String keterangan;

  /// Jumlah hutang (Rp, selalu positif).
  final int jumlah;

  /// Batas waktu bayar (boleh kosong).
  final DateTime? jatuhTempo;
  final bool lunas;

  /// Tanggal dilunasi (terisi saat ditandai lunas).
  final DateTime? tanggalLunas;
  final String branchId;

  /// Sudah lewat jatuh tempo & belum lunas pada [pada].
  bool terlambat(DateTime pada) => !lunas && jatuhTempo != null && DateTime(pada.year, pada.month, pada.day).isAfter(DateTime(jatuhTempo!.year, jatuhTempo!.month, jatuhTempo!.day));

  Hutang salin({DateTime? tanggal, String? kreditur, String? keterangan, int? jumlah, DateTime? jatuhTempo, bool adaJatuhTempo = true, bool? lunas, DateTime? tanggalLunas, bool adaTanggalLunas = true, String? branchId}) => Hutang(
        id: id,
        tanggal: tanggal ?? this.tanggal,
        kreditur: kreditur ?? this.kreditur,
        keterangan: keterangan ?? this.keterangan,
        jumlah: jumlah ?? this.jumlah,
        jatuhTempo: adaJatuhTempo ? (jatuhTempo ?? this.jatuhTempo) : null,
        lunas: lunas ?? this.lunas,
        tanggalLunas: adaTanggalLunas ? (tanggalLunas ?? this.tanggalLunas) : null,
        branchId: branchId ?? this.branchId,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'tanggal': tanggal.toIso8601String(),
        'kreditur': kreditur,
        'keterangan': keterangan,
        'jumlah': jumlah,
        'jatuhTempo': jatuhTempo?.toIso8601String(),
        'lunas': lunas,
        'tanggalLunas': tanggalLunas?.toIso8601String(),
        'branchId': branchId,
      };

  factory Hutang.fromJson(Map<String, dynamic> j) => Hutang(
        id: j['id'] as String? ?? '',
        tanggal: DateTime.tryParse(j['tanggal'] as String? ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0),
        kreditur: j['kreditur'] as String? ?? '',
        keterangan: j['keterangan'] as String? ?? '',
        jumlah: (j['jumlah'] as num?)?.toInt() ?? 0,
        jatuhTempo: DateTime.tryParse(j['jatuhTempo'] as String? ?? ''),
        lunas: j['lunas'] as bool? ?? false,
        tanggalLunas: DateTime.tryParse(j['tanggalLunas'] as String? ?? ''),
        branchId: j['branchId'] as String? ?? '',
      );
}

/// Total hutang BELUM lunas sampai akhir hari [tanggal]
/// (aturan cabang sama seperti laporan lain: cabang kosong
/// ikut di semua cabang).
int totalHutangBelumLunas(List<Hutang> hutang, {required String branchId, required DateTime tanggal}) {
  final batas = DateTime(tanggal.year, tanggal.month, tanggal.day).add(const Duration(days: 1));
  var total = 0;
  for (final h in hutang) {
    if (h.lunas) continue;
    if (h.branchId.isNotEmpty && h.branchId != branchId) continue;
    if (!h.tanggal.isBefore(batas)) continue;
    total += h.jumlah;
  }
  return total;
}

// ---------- Promo & Diskon ----------

/// Satu promo yang bisa dipakai di kasir (fitur Promo &
/// Diskon v0.11.0). [jenis] 'persen' (nilai = persen dari
/// subtotal) atau 'nominal' (nilai = Rp potongan langsung).
/// Tersimpan LOKAL di perangkat (belum ikut sinkron).
class Promo {
  Promo({
    String? id,
    required this.nama,
    required this.jenis,
    required this.nilai,
    this.minBelanja = 0,
    this.aktif = true,
  }) : id = id ?? 'pr${DateTime.now().microsecondsSinceEpoch}';

  final String id;
  final String nama;
  final String jenis; // 'persen' | 'nominal'
  final int nilai;
  final int minBelanja;
  final bool aktif;

  Promo salin({String? nama, String? jenis, int? nilai, int? minBelanja, bool? aktif}) => Promo(
        id: id,
        nama: nama ?? this.nama,
        jenis: jenis ?? this.jenis,
        nilai: nilai ?? this.nilai,
        minBelanja: minBelanja ?? this.minBelanja,
        aktif: aktif ?? this.aktif,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'nama': nama,
        'jenis': jenis,
        'nilai': nilai,
        'minBelanja': minBelanja,
        'aktif': aktif,
      };

  factory Promo.fromJson(Map<String, dynamic> j) => Promo(
        id: j['id'] as String? ?? '',
        nama: j['nama'] as String? ?? '',
        jenis: j['jenis'] as String? ?? 'persen',
        nilai: (j['nilai'] as num?)?.toInt() ?? 0,
        minBelanja: (j['minBelanja'] as num?)?.toInt() ?? 0,
        aktif: j['aktif'] as bool? ?? true,
      );
}

/// Besar diskon (Rp) untuk [promo] pada [subtotal]. 0 bila
/// promo kosong / nonaktif / subtotal di bawah syarat minimal
/// belanja. Hasil TIDAK PERNAH melebihi subtotal dan tidak
/// pernah negatif — satu-satunya sumber kebenaran hitungan
/// diskon, dipakai tampilan kasir DAN pencatatan transaksi
/// supaya keduanya tidak pernah berbeda.
int hitungDiskonPromo(Promo? promo, int subtotal) {
  if (promo == null || !promo.aktif || subtotal <= 0) return 0;
  if (subtotal < promo.minBelanja) return 0;
  final mentah = promo.jenis == 'persen' ? (subtotal * promo.nilai.clamp(0, 100) / 100).round() : promo.nilai;
  if (mentah < 0) return 0;
  return mentah > subtotal ? subtotal : mentah;
}

// ---------- Persediaan ----------

/// Nilai persediaan satu bahan: stok kini × harga pokok.
class RincianPersediaan {
  RincianPersediaan({required this.bahan, required this.stok, required this.satuan, required this.hargaPokok, required this.nilai});
  final Ingredient bahan;
  final double stok;
  final String satuan;
  final int hargaPokok;
  final int nilai;
}

/// Nilai persediaan semua bahan dari stok & harga pokok
/// TERKINI. Mengembalikan (total, rincian terurut nilai
/// terbesar dulu). Dipakai Laporan Persediaan & Neraca.
(int, List<RincianPersediaan>) nilaiPersediaan(List<Ingredient> ingredients, {List<MutasiStok> mutasi = const []}) {
  final harga = petaHargaEfektif(ingredients, mutasi);
  final rincian = <RincianPersediaan>[];
  var total = 0;
  for (final ing in ingredients) {
    final hargaPokok = harga[ing.id] ?? ing.costPerUnit;
    final nilai = ing.stock <= 0 ? 0 : (ing.stock * hargaPokok).round();
    total += nilai;
    rincian.add(RincianPersediaan(bahan: ing, stok: ing.stock, satuan: ing.unit, hargaPokok: hargaPokok, nilai: nilai));
  }
  rincian.sort((a, b) => b.nilai.compareTo(a.nilai));
  return (total, rincian);
}

// ---------- Neraca ----------

/// Hasil hitung Neraca (laporan posisi keuangan) per akhir
/// hari [tanggal]. Semua angka diturunkan dari catatan yang
/// ADA di aplikasi — kas adalah PERKIRAAN (penjualan tunai
/// lunas tercatat dikurangi pengeluaran tercatat; pembelian
/// bahan & pergerakan di luar aplikasi tidak tercatat).
/// Modal pemilik adalah angka PENYEIMBANG (aktiva −
/// kewajiban − laba ditahan) supaya neraca selalu seimbang;
/// layar menuliskannya apa adanya.
class HasilNeraca {
  HasilNeraca({
    required this.kasTunai,
    required this.saldoQris,
    required this.nilaiPersediaan,
    required this.rincianPersediaan,
    required this.piutang,
    required this.jumlahPiutang,
    required this.utang,
    required this.jumlahUtang,
    required this.labaDitahan,
    required this.pendapatanKumulatif,
    required this.hppKumulatif,
    required this.biayaKumulatif,
  });

  final int kasTunai;
  final int saldoQris;
  final int nilaiPersediaan;
  final List<RincianPersediaan> rincianPersediaan;
  final int piutang;
  final int jumlahPiutang;
  final int utang;
  final int jumlahUtang;
  final int labaDitahan;
  final int pendapatanKumulatif;
  final int hppKumulatif;
  final int biayaKumulatif;

  int get totalAktiva => kasTunai + saldoQris + nilaiPersediaan + piutang;
  int get totalKewajiban => utang;

  /// Angka penyeimbang: modal awal pemilik yang tersirat
  /// dari catatan (aktiva − kewajiban − laba ditahan).
  int get modalPenyeimbang => totalAktiva - totalKewajiban - labaDitahan;
  int get totalModal => modalPenyeimbang + labaDitahan;
  int get totalPasiva => totalKewajiban + totalModal;
  bool get seimbang => totalAktiva == totalPasiva;
}

HasilNeraca hitungNeraca({
  required List<TxRecord> transactions,
  required List<MenuItem> menus,
  required List<Ingredient> ingredients,
  required List<Pengeluaran> expenses,
  required List<Hutang> hutang,
  required String branchId,
  required DateTime tanggal,
  List<MutasiStok> mutasi = const [],
}) {
  final batas = DateTime(tanggal.year, tanggal.month, tanggal.day).add(const Duration(days: 1));
  bool sampaikah(DateTime t) => t.isBefore(batas);
  bool diCabang(String b) => b.isEmpty || b == branchId;

  var kasMasuk = 0;
  var qris = 0;
  var piutang = 0;
  var jumlahPiutang = 0;
  for (final t in transactions) {
    if (!diCabang(t.branchId) || !sampaikah(t.at)) continue;
    if (t.status == 'Lunas') {
      // Persis per metode (v0.35.0): hanya Tunai yang kas,
      // hanya QRIS yang saldo QRIS; metode lain (transfer,
      // e-wallet, bagian Multi non-tunai/qris) bukan keduanya.
      final pm = totalPerMetode([t]);
      kasMasuk += pm['Tunai'] ?? 0;
      qris += pm['QRIS'] ?? 0;
    } else if (t.status == 'Belum bayar') {
      piutang += t.total;
      jumlahPiutang++;
    }
  }
  var biaya = 0;
  for (final e in expenses) {
    if (diCabang(e.branchId) && sampaikah(e.tanggal)) biaya += e.jumlah;
  }
  var utangTotal = 0;
  var jumlahUtang = 0;
  for (final h in hutang) {
    if (h.lunas || !diCabang(h.branchId) || !sampaikah(h.tanggal)) continue;
    utangTotal += h.jumlah;
    jumlahUtang++;
  }
  final (totalStok, rincianStok) = nilaiPersediaan(ingredients, mutasi: mutasi);
  final laba = hitungLabaRugi(
    transactions: transactions,
    menus: menus,
    ingredients: ingredients,
    expenses: expenses,
    branchId: branchId,
    dari: DateTime(2000),
    sampai: tanggal,
      mutasi: mutasi,
  );
  return HasilNeraca(
    kasTunai: kasMasuk - biaya,
    saldoQris: qris,
    nilaiPersediaan: totalStok,
    rincianPersediaan: rincianStok,
    piutang: piutang,
    jumlahPiutang: jumlahPiutang,
    utang: utangTotal,
    jumlahUtang: jumlahUtang,
    labaDitahan: laba.labaBersih,
    pendapatanKumulatif: laba.pendapatan,
    hppKumulatif: laba.hpp,
    biayaKumulatif: laba.totalBiaya,
  );
}

// ---------- Arus Kas ----------

/// Hasil hitung Laporan Arus Kas satu periode & cabang.
/// Masuk: penjualan tunai + QRIS lunas + hutang baru. Keluar:
/// pembelian bahan (mutasi barang masuk, dinilai harga pokok
/// kini), pengeluaran operasional, pelunasan hutang. Mutasi
/// gudang tidak tercatat per cabang → pembelian bahan selalu
/// angka seluruh usaha (dijelaskan di layar). [saldoAwal]
/// dihitung dengan aturan yang sama untuk semua catatan
/// SEBELUM periode mulai, jadi saldo akhir = saldo awal +
/// arus bersih konsisten.
class HasilArusKas {
  HasilArusKas({
    required this.masukTunai,
    required this.masukQris,
    required this.hutangBaru,
    required this.pembelianBahan,
    required this.biayaOperasional,
    required this.rincianBiaya,
    required this.bayarHutang,
    required this.saldoAwal,
    this.pemasukanLain = 0,
  });

  final int masukTunai;
  final int masukQris;
  final int hutangBaru;
  final int pembelianBahan;
  final int biayaOperasional;
  final List<(String, int)> rincianBiaya;
  final int bayarHutang;
  final int saldoAwal;

  /// Pemasukan selain penjualan & hutang (v0.27.0).
  final int pemasukanLain;

  int get totalMasuk => masukTunai + masukQris + hutangBaru + pemasukanLain;
  int get totalKeluar => pembelianBahan + biayaOperasional + bayarHutang;
  int get arusBersih => totalMasuk - totalKeluar;
  int get saldoAkhir => saldoAwal + arusBersih;
}

HasilArusKas hitungArusKas({
  required List<TxRecord> transactions,
  required List<Pengeluaran> expenses,
  required List<MutasiStok> mutasi,
  required List<Ingredient> ingredients,
  required List<Hutang> hutang,
  required String branchId,
  required DateTime dari,
  required DateTime sampai,
  List<Pemasukan> pemasukan = const [],
}) {
  final awal = DateTime(dari.year, dari.month, dari.day);
  final akhir = DateTime(sampai.year, sampai.month, sampai.day).add(const Duration(days: 1));
  bool diCabang(String b) => b.isEmpty || b == branchId;
  final hargaPokok = petaHargaEfektif(ingredients, mutasi);
  final hargaPerNama = <String, int>{for (final i in ingredients) i.name: hargaPokok[i.id] ?? i.costPerUnit};
  int nilaiMasuk(MutasiStok m) {
    // Harga kloter tercatat menang (v0.62.1): nilai yang
    // benar-benar dibayar saat itu, sama dengan Laporan
    // Pembelian & Arus Stok.
    final kloter = hargaKloterTotal(m);
    if (kloter != null) return kloter;
    final harga = hargaPokok[m.ingredientId] ?? hargaPerNama[m.namaBahan] ?? 0;
    return (m.jumlah * harga).round();
  }

  /// (tunai, qris, hutangBaru, pembelian, biaya, bayarHutang,
  /// pemasukanLain) untuk catatan yang tanggalnya lolos [uji].
  (int, int, int, int, int, int, int) jumlahkan(bool Function(DateTime) uji) {
    var tunai = 0, qris = 0, hBaru = 0, beli = 0, biaya = 0, bayar = 0, lain = 0;
    for (final t in transactions) {
      if (t.status != 'Lunas' || !diCabang(t.branchId) || !uji(t.at)) continue;
      final pm = totalPerMetode([t]);
      tunai += pm['Tunai'] ?? 0;
      qris += pm['QRIS'] ?? 0;
    }
    for (final m in mutasi) {
      if (m.jenis == 'masuk' && uji(m.waktu)) beli += nilaiMasuk(m);
    }
    for (final e in expenses) {
      if (diCabang(e.branchId) && uji(e.tanggal)) biaya += e.jumlah;
    }
    for (final p in pemasukan) {
      if (diCabang(p.branchId) && uji(p.tanggal)) lain += p.jumlah;
    }
    for (final h in hutang) {
      if (!diCabang(h.branchId)) continue;
      if (uji(h.tanggal)) hBaru += h.jumlah;
      if (h.lunas && h.tanggalLunas != null && uji(h.tanggalLunas!)) bayar += h.jumlah;
    }
    return (tunai, qris, hBaru, beli, biaya, bayar, lain);
  }

  final (tunai, qris, hBaru, beli, biaya, bayar, lain) = jumlahkan((t) => !t.isBefore(awal) && t.isBefore(akhir));
  final (aTunai, aQris, aHBaru, aBeli, aBiaya, aBayar, aLain) = jumlahkan((t) => t.isBefore(awal));
  final perKategori = <String, int>{};
  for (final e in expenses) {
    if (diCabang(e.branchId) && !e.tanggal.isBefore(awal) && e.tanggal.isBefore(akhir)) {
      perKategori[e.kategori] = (perKategori[e.kategori] ?? 0) + e.jumlah;
    }
  }
  final rincian = perKategori.entries.map((e) => (e.key, e.value)).toList()..sort((a, b) => b.$2.compareTo(a.$2));
  return HasilArusKas(
    masukTunai: tunai,
    masukQris: qris,
    hutangBaru: hBaru,
    pembelianBahan: beli,
    biayaOperasional: biaya,
    rincianBiaya: rincian,
    bayarHutang: bayar,
    saldoAwal: (aTunai + aQris + aHBaru + aLain) - (aBeli + aBiaya + aBayar),
    pemasukanLain: lain,
  );
}

// ---------- Arus Stok & Pembelian ----------

/// Rekap pergerakan stok satu bahan dalam periode (dari
/// riwayat mutasi gudang). [terpakai] = jumlah terjual
/// (mutasi 'jual' tersimpan negatif → dibalik positif).
class RekapArusStok {
  RekapArusStok({
    required this.ingredientId,
    required this.nama,
    required this.satuan,
    required this.masuk,
    required this.terpakai,
    required this.opname,
    required this.edit,
    required this.peristiwa,
    this.totalRupiahMasuk = 0,
    this.rataRataHarga = 0,
    this.kloterBerharga = 0,
    this.kloterTotal = 0,
  });
  final String ingredientId;
  final String nama;
  final String satuan;
  final double masuk;
  final double terpakai;
  final double opname;
  final double edit;
  final int peristiwa;

  /// Total rupiah bahan masuk periode ini + harga
  /// rata-rata tertimbang per satuan (v0.62.1, permintaan
  /// klien 23 Des — tampil di samping Bersih). Hanya dari
  /// kloter yang harganya tercatat; [kloterBerharga] dari
  /// [kloterTotal] kloter masuk periode ini.
  final int totalRupiahMasuk;
  final int rataRataHarga;
  final int kloterBerharga;
  final int kloterTotal;
  double get perubahanBersih => masuk - terpakai + opname + edit;
}

/// Ringkas mutasi stok per bahan untuk periode [dari]–[sampai]
/// (inklusif per hari). Terurut nama bahan.
List<RekapArusStok> ringkasArusStok(List<MutasiStok> mutasi, {required DateTime dari, required DateTime sampai}) {
  final awal = DateTime(dari.year, dari.month, dari.day);
  final akhir = DateTime(sampai.year, sampai.month, sampai.day).add(const Duration(days: 1));
  final per = <String, ({String nama, String satuan, double masuk, double jual, double opname, double edit, int peristiwa})>{};
  for (final m in mutasi) {
    if (m.waktu.isBefore(awal) || !m.waktu.isBefore(akhir)) continue;
    final lama = per[m.ingredientId];
    var masuk = lama?.masuk ?? 0.0;
    var jual = lama?.jual ?? 0.0;
    var opname = lama?.opname ?? 0.0;
    var edit = lama?.edit ?? 0.0;
    switch (m.jenis) {
      case 'masuk':
        masuk += m.jumlah;
      case 'jual':
        jual += m.jumlah;
      case 'opname':
        opname += m.jumlah;
      default:
        edit += m.jumlah;
    }
    per[m.ingredientId] = (
      nama: m.namaBahan,
      satuan: m.satuan,
      masuk: masuk,
      jual: jual,
      opname: opname,
      edit: edit,
      peristiwa: (lama?.peristiwa ?? 0) + 1,
    );
  }
  final hasil = per.entries.map((e) {
    final r = e.value;
    final kloter = ringkasHargaKloter(mutasi, e.key, dari: dari, sampai: sampai);
    return RekapArusStok(
      ingredientId: e.key,
      nama: r.nama,
      satuan: r.satuan,
      masuk: r.masuk,
      terpakai: -r.jual,
      opname: r.opname,
      edit: r.edit,
      peristiwa: r.peristiwa,
      totalRupiahMasuk: kloter.totalRupiah,
      rataRataHarga: kloter.rataRata,
      kloterBerharga: kloter.kloterBerharga,
      kloterTotal: kloter.kloterTotal,
    );
  }).toList()
    ..sort((a, b) => a.nama.compareTo(b.nama));
  return hasil;
}

/// Rincian peristiwa satu bahan dalam periode (v0.62.1,
/// permintaan klien 23 Des: "peristiwanya apakah bisa
/// dilihat kapan dan berapa penambahannya"): semua mutasi
/// bahan itu, urut TERBARU dulu, lengkap dengan harga
/// kloternya untuk barang masuk.
List<MutasiStok> rincianPeristiwaBahan(List<MutasiStok> mutasi, String ingredientId, {required DateTime dari, required DateTime sampai}) {
  final awal = DateTime(dari.year, dari.month, dari.day);
  final akhir = DateTime(sampai.year, sampai.month, sampai.day).add(const Duration(days: 1));
  return mutasi.where((m) => m.ingredientId == ingredientId && !m.waktu.isBefore(awal) && m.waktu.isBefore(akhir)).toList()
    ..sort((a, b) => b.waktu.compareTo(a.waktu));
}

// ---------- Laporan Penjualan per Kategori & per Faktur ----------

/// Satu baris menu/varian dalam Laporan Penjualan per
/// Kategori (v0.62.0, permintaan klien 22 Des meniru
/// contoh PDF mereka).
class BarisKategoriPenjualan {
  BarisKategoriPenjualan({required this.label, required this.terjual, required this.total});
  final String label;
  final int terjual;
  final int total;
}

/// Satu kategori + baris menu/variannya + subtotalnya.
class KelompokKategoriPenjualan {
  KelompokKategoriPenjualan({required this.kategori, required this.baris});
  final String kategori;
  final List<BarisKategoriPenjualan> baris;
  int get terjual => baris.fold(0, (a, b) => a + b.terjual);
  int get subtotal => baris.fold(0, (a, b) => a + b.total);
}

class HasilPenjualanPerKategori {
  HasilPenjualanPerKategori({required this.kelompok, required this.totalPenjualan, required this.totalTerjual, required this.jumlahTransaksi});
  final List<KelompokKategoriPenjualan> kelompok;
  final int totalPenjualan;
  final int totalTerjual;
  final int jumlahTransaksi;
}

/// Ringkas penjualan LUNAS per kategori menu → menu/varian
/// (terjual + total), subtotal kategori, total penjualan.
/// Varian terpisah barisnya ("Alpukat Original Small").
/// Menu yang sudah dihapus masuk kategori "Lainnya";
/// transaksi lama tanpa rincian item masuk baris "Tanpa
/// rincian item" supaya totalnya tetap cocok dengan
/// omzet. Periode inklusif per hari, cabang kosong ikut
/// semua cabang (pola laporan lain).
HasilPenjualanPerKategori ringkasPenjualanPerKategori({
  required List<TxRecord> transactions,
  required List<MenuItem> menus,
  required String branchId,
  required DateTime dari,
  required DateTime sampai,
}) {
  final awal = DateTime(dari.year, dari.month, dari.day);
  final akhir = DateTime(sampai.year, sampai.month, sampai.day).add(const Duration(days: 1));
  bool diCabang(String b) => b.isEmpty || b == branchId;
  final menuPerNama = <String, MenuItem>{};
  for (final m in menus) {
    menuPerNama.putIfAbsent(m.name, () => m);
  }
  // Urutan kategori mengikuti urutan kemunculan di daftar
  // menu; kategori tak dikenal di belakang.
  final urutanKategori = <String>[];
  for (final m in menus) {
    if (!urutanKategori.contains(m.category)) urutanKategori.add(m.category);
  }

  final perKategori = <String, Map<String, ({int terjual, int total})>>{};
  var totalPenjualan = 0;
  var totalTerjual = 0;
  var jumlahTransaksi = 0;
  void tambah(String kategori, String label, int qty, int total) {
    final perLabel = perKategori[kategori] ??= {};
    final lama = perLabel[label];
    perLabel[label] = (terjual: (lama?.terjual ?? 0) + qty, total: (lama?.total ?? 0) + total);
    totalTerjual += qty;
    totalPenjualan += total;
  }

  for (final t in transactions) {
    if (t.status != 'Lunas' || !diCabang(t.branchId) || t.at.isBefore(awal) || !t.at.isBefore(akhir)) continue;
    jumlahTransaksi++;
    if (t.lines.isEmpty) {
      tambah('Lainnya', 'Tanpa rincian item', t.items, t.total);
      continue;
    }
    for (final l in t.lines) {
      final m = menuPerNama[l.nama];
      final kategori = m?.category ?? 'Lainnya';
      final namaVarian = namaVarianDariTeks(l.keterangan);
      final varianCocok = m != null && namaVarian.isNotEmpty && m.varianDariNama(namaVarian) != null;
      final label = varianCocok ? '${l.nama} $namaVarian' : l.nama;
      tambah(kategori, label, l.qty, l.total);
    }
  }

  final kategoriTerurut = perKategori.keys.toList()
    ..sort((a, b) {
      final ia = urutanKategori.indexOf(a);
      final ib = urutanKategori.indexOf(b);
      if (ia >= 0 && ib >= 0) return ia.compareTo(ib);
      if (ia >= 0) return -1;
      if (ib >= 0) return 1;
      return a.compareTo(b);
    });
  return HasilPenjualanPerKategori(
    kelompok: [
      for (final kategori in kategoriTerurut)
        KelompokKategoriPenjualan(
          kategori: kategori,
          baris: [
            for (final e in (perKategori[kategori]!.entries.toList()..sort((a, b) => b.value.total.compareTo(a.value.total))))
              BarisKategoriPenjualan(label: e.key, terjual: e.value.terjual, total: e.value.total),
          ],
        ),
    ],
    totalPenjualan: totalPenjualan,
    totalTerjual: totalTerjual,
    jumlahTransaksi: jumlahTransaksi,
  );
}

/// Daftar transaksi per faktur dalam periode (v0.62.0),
/// urut waktu naik, semua status tampil dengan statusnya.
/// [totalLunas] hanya menjumlah yang Lunas.
({List<TxRecord> daftar, int totalLunas, int jumlahLunas}) daftarFakturPenjualan({
  required List<TxRecord> transactions,
  required String branchId,
  required DateTime dari,
  required DateTime sampai,
}) {
  final awal = DateTime(dari.year, dari.month, dari.day);
  final akhir = DateTime(sampai.year, sampai.month, sampai.day).add(const Duration(days: 1));
  bool diCabang(String b) => b.isEmpty || b == branchId;
  final daftar = transactions.where((t) => diCabang(t.branchId) && !t.at.isBefore(awal) && t.at.isBefore(akhir)).toList()
    ..sort((a, b) => a.at.compareTo(b.at));
  var totalLunas = 0;
  var jumlahLunas = 0;
  for (final t in daftar) {
    if (t.status == 'Lunas') {
      totalLunas += t.total;
      jumlahLunas++;
    }
  }
  return (daftar: daftar, totalLunas: totalLunas, jumlahLunas: jumlahLunas);
}

/// Hasil hitung Laporan Pembelian: semua mutasi barang masuk
/// dalam periode. Nilai tiap kloter memakai harga kloter
/// yang tercatat saat barang masuk (v0.62.1); kloter lama
/// tanpa harga dinilai harga efektif bahan saat ini
/// (rata-rata kloter / harga beli — satu sumber dengan
/// Arus Stok & HPP). [entri] terurut terbaru dulu.
class HasilPembelian {
  HasilPembelian({required this.totalNilai, required this.totalQty, required this.entri, required this.perBahan});
  final int totalNilai;
  final double totalQty;
  final List<(MutasiStok, int)> entri; // (mutasi, nilai Rp)
  final List<(String, String, double, int)> perBahan; // (nama, satuan, qty, nilai)
}

HasilPembelian ringkasPembelian(List<MutasiStok> mutasi, List<Ingredient> ingredients, {required DateTime dari, required DateTime sampai}) {
  final awal = DateTime(dari.year, dari.month, dari.day);
  final akhir = DateTime(sampai.year, sampai.month, sampai.day).add(const Duration(days: 1));
  final hargaPokok = petaHargaEfektif(ingredients, mutasi);
  final hargaPerNama = <String, int>{for (final i in ingredients) i.name: hargaPokok[i.id] ?? i.costPerUnit};
  final entri = <(MutasiStok, int)>[];
  final per = <String, ({String nama, String satuan, double qty, int nilai})>{};
  var totalNilai = 0;
  var totalQty = 0.0;
  final masuk = mutasi.where((m) => m.jenis == 'masuk' && !m.waktu.isBefore(awal) && m.waktu.isBefore(akhir)).toList()
    ..sort((a, b) => b.waktu.compareTo(a.waktu));
  for (final m in masuk) {
    final harga = hargaPokok[m.ingredientId] ?? hargaPerNama[m.namaBahan] ?? 0;
    final nilai = hargaKloterTotal(m) ?? (m.jumlah * harga).round();
    entri.add((m, nilai));
    totalNilai += nilai;
    totalQty += m.jumlah;
    final lama = per[m.ingredientId];
    per[m.ingredientId] = (
      nama: m.namaBahan,
      satuan: m.satuan,
      qty: (lama?.qty ?? 0) + m.jumlah,
      nilai: (lama?.nilai ?? 0) + nilai,
    );
  }
  final perBahan = per.values.map((r) => (r.nama, r.satuan, r.qty, r.nilai)).toList()..sort((a, b) => b.$4.compareTo(a.$4));
  return HasilPembelian(totalNilai: totalNilai, totalQty: totalQty, entri: entri, perBahan: perBahan);
}

// ---------- Cabang ----------

/// Satu cabang usaha. Multi-cabang: menu/stok masih bersama
/// (menu pusat), transaksi tercatat per cabang.
class Branch {
  Branch({required this.id, required this.name, this.address = '', this.phone = '', this.diubahPada});
  final String id;
  String name;

  /// Alamat & telepon cabang (diisi lewat wizard tambah cabang).
  String address;
  String phone;

  /// Cap terakhir cabang diubah (v0.62.1, pola menu):
  /// gabungan cabang antar perangkat dimenangkan cap
  /// terbaru, perangkat basi tidak menimpa nama/alamat
  /// cabang yang lebih baru. Null = data lama.
  DateTime? diubahPada;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'address': address,
        'phone': phone,
        if (diubahPada != null) 'diubahPada': diubahPada!.toUtc().toIso8601String(),
      };
  factory Branch.fromJson(Map<String, dynamic> j) => Branch(
        id: j['id'] as String,
        name: j['name'] as String? ?? 'Cabang',
        address: j['address'] as String? ?? '',
        phone: j['phone'] as String? ?? '',
        diubahPada: DateTime.tryParse(j['diubahPada'] as String? ?? ''),
      );
}

/// Cabang yatim: transaksi menyebut branchId yang tidak ada di daftar
/// cabang → buat baris cabang pengganti dengan id yang sama, supaya
/// transaksinya nyambung lagi dan cabangnya muncul kembali (kejadian
/// 2026-11-17: baris cabang kehapus dari awan, transaksinya selamat).
/// Nama diberi tanda jelas supaya pemilik tahu harus menggantinya
/// dari Pengaturan. Transaksi lama tanpa branchId (kosong) dilewati.
List<Branch> pulihkanCabangYatim(List<Branch> cabang, List<TxRecord> transaksi, {Set<String> terhapus = const {}}) {
  final ada = {for (final b in cabang) b.id};
  final hasil = [...cabang];
  for (final t in transaksi) {
    // Cabang yang SENGAJA dihapus (v0.24.0) tidak dipulihkan,
    // walau transaksinya masih ada.
    if (t.branchId.isEmpty || ada.contains(t.branchId) || terhapus.contains(t.branchId)) continue;
    ada.add(t.branchId);
    hasil.add(Branch(id: t.branchId, name: 'Cabang (dipulihkan)'));
  }
  return hasil;
}

// ---------- Pemberitahuan ----------

/// Satu pemberitahuan TERSIMPAN (permintaan Adnan 2026-11-15:
/// notifikasi difungsikan beneran — bukan daftar hitungan sesaat).
/// Dibuat dari kejadian nyata: stok kritis/habis, sinkron gagal.
/// [kunci] dipakai mencegah duplikat untuk keadaan yang sama.
class AppNotification {
  AppNotification({
    required this.id,
    required this.judul,
    required this.isi,
    required this.waktu,
    required this.jenis,
    this.kunci = '',
    this.dibaca = false,
  });
  final String id;
  final String judul;
  final String isi;
  final DateTime waktu;

  /// 'stok' | 'sinkron' | 'info'
  final String jenis;
  final String kunci;
  bool dibaca;

  Map<String, dynamic> toJson() => {
        'id': id,
        'judul': judul,
        'isi': isi,
        'waktu': waktu.toIso8601String(),
        'jenis': jenis,
        'kunci': kunci,
        'dibaca': dibaca,
      };

  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(
        id: j['id'] as String,
        judul: j['judul'] as String? ?? '',
        isi: j['isi'] as String? ?? '',
        waktu: DateTime.tryParse(j['waktu'] as String? ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0),
        jenis: j['jenis'] as String? ?? 'info',
        kunci: j['kunci'] as String? ?? '',
        dibaca: j['dibaca'] as bool? ?? false,
      );
}

/// Satu baris riwayat pergerakan stok (modul Gudang, v0.10.0):
/// setiap perubahan jumlah bahan WAJIB lewat sini supaya ketahuan
/// berubah karena apa — barang masuk, terpotong penjualan, opname,
/// atau ubah manual. Nama bahan & satuan DISALIN (snapshot) supaya
/// riwayat tetap utuh walau bahan diganti nama atau dihapus.
/// [jumlah] bertanda: positif = stok bertambah, negatif = berkurang.
class MutasiStok {
  MutasiStok({
    String? id,
    required this.ingredientId,
    required this.namaBahan,
    required this.jenis,
    required this.jumlah,
    required this.stokSesudah,
    required this.satuan,
    this.catatan = '',
    DateTime? waktu,
    this.hargaTotal,
    this.hargaSatuan,
  })  : id = id ?? 'm${DateTime.now().microsecondsSinceEpoch}',
        waktu = waktu ?? DateTime.now();

  final String id;
  final String ingredientId;
  final String namaBahan;

  /// 'masuk' | 'jual' | 'opname' | 'edit'
  final String jenis;
  final double jumlah;
  final double stokSesudah;
  final String satuan;
  final String catatan;
  final DateTime waktu;

  /// Harga kloter barang masuk ini (v0.62.1, permintaan
  /// klien 23 Des): total rupiah yang dibayar untuk jumlah
  /// ini + harga per satuannya saat itu. Hanya mutasi
  /// 'masuk' yang mengisinya. Null = mutasi lama sebelum
  /// harga dicatat / harga memang tidak diisi — tampilan
  /// menulis "harga tidak tercatat", tidak mengarang.
  final int? hargaTotal;
  final int? hargaSatuan;

  Map<String, dynamic> toJson() => {
        'id': id,
        'ingredientId': ingredientId,
        'namaBahan': namaBahan,
        'jenis': jenis,
        'jumlah': jumlah,
        'stokSesudah': stokSesudah,
        'satuan': satuan,
        'catatan': catatan,
        'waktu': waktu.toIso8601String(),
        if (hargaTotal != null) 'hargaTotal': hargaTotal,
        if (hargaSatuan != null) 'hargaSatuan': hargaSatuan,
      };

  factory MutasiStok.fromJson(Map<String, dynamic> j) => MutasiStok(
        id: j['id'] as String?,
        ingredientId: j['ingredientId'] as String? ?? '',
        namaBahan: j['namaBahan'] as String? ?? '',
        jenis: j['jenis'] as String? ?? 'edit',
        jumlah: (j['jumlah'] as num?)?.toDouble() ?? 0,
        stokSesudah: (j['stokSesudah'] as num?)?.toDouble() ?? 0,
        satuan: j['satuan'] as String? ?? '',
        catatan: j['catatan'] as String? ?? '',
        waktu: DateTime.tryParse(j['waktu'] as String? ?? ''),
        hargaTotal: (j['hargaTotal'] as num?)?.toInt(),
        hargaSatuan: (j['hargaSatuan'] as num?)?.toInt(),
      );
}
