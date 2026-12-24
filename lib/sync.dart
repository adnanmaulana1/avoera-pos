import 'dart:convert';

import 'package:supabase/supabase.dart';

import 'data.dart';
import 'foto_sinkron.dart';
import 'struk.dart';

/// Sinkronisasi Supabase (permintaan Adnan 2026-11-14 — backend
/// gratis). Modelnya: data LOKAL tetap utama (aplikasi jalan penuh
/// tanpa internet); tombol "Sinkronkan Sekarang" mengunggah data
/// lokal lalu menarik data server dan menggabungkannya:
/// menu/bahan/cabang/pengaturan = server menang bila perangkat ini
/// masih kosong datanya? Tidak — penggabungan per id, yang di
/// server menimpa lokal untuk id yang sama (terakhir sinkron
/// menang), transaksi digabung berdasarkan uuid (tidak dobel).
///
/// Keamanan: baris ditandai Kode Usaha; RLS di server hanya
/// melayani baris yang kodenya cocok dengan header yang dikirim.
/// Kredensial (URL/kunci/kode usaha) TIDAK ikut diunggah
/// (dibuang dari salinan pengaturan sebelum kirim). HASH PIN
/// kasir ikut sejak v0.31.0 — bukan PIN mentah, hanya hasil
/// acaknya — supaya perangkat baru bisa memeriksa PIN usaha
/// saat bergabung (wizard gabung), sesuai permintaan Adnan.

/// Ubah error sinkron mentah menjadi sebab singkat yang bisa dibaca
/// pemilik di layar (permintaan Adnan 2026-11-14: pesan "periksa URL,
/// kunci, internet" tidak membantu — sebut sebab aslinya).
String ringkasErrorSinkron(Object e) {
  if (e is PostgrestException) {
    final kode = (e.code ?? '').trim();
    final pesan = e.message.trim();
    return kode.isEmpty ? pesan : '$pesan (kode $kode)';
  }
  if (e.toString().contains('TimeoutException')) {
    return 'server terlalu lama menjawab — periksa koneksi internet, lalu coba lagi.';
  }
  final s = e.toString();
  if (s.contains('SocketException') ||
      s.contains('Failed host lookup') ||
      s.contains('ClientException')) {
    return 'tidak bisa menjangkau server Supabase — periksa koneksi internet & alamat URL proyek.';
  }
  if (s.contains('Invalid argument') || s.contains('FormatException')) {
    return 'format URL proyek tidak sah — harus berbentuk https://xxxx.supabase.co.';
  }
  return s.length > 140 ? '${s.substring(0, 140)}…' : s;
}

/// Id yang aman dihapus dari server (PERBAIKAN BUG 2026-11-15:
/// barang yang dihapus di HP BALIK LAGI sesudah sinkron, karena
/// unggah hanya upsert — tidak pernah menghapus baris server —
/// lalu tarik-gabung menganggapnya barang baru dan
/// mengembalikannya).
///
/// Aturannya: sebuah id server boleh dihapus HANYA bila perangkat
/// ini PERNAH mengenalnya (pernah terlihat pada sinkron
/// sebelumnya) DAN sekarang tidak ada lagi di daftar lokal —
/// artinya memang dihapus di perangkat ini. Id server yang belum
/// dikenal tidak disentuh: itu barang baru dari perangkat lain.
List<String> idHantuDiServer({required Set<String> idServer, required Set<String> idLokal, required Set<String> idDikenal}) =>
    idServer.intersection(idDikenal).difference(idLokal).toList();

/// Data "lainnya" yang ikut sinkron sejak v0.22.0 (permintaan
/// Adnan: SEMUA data harus masuk awan, termasuk yang kecil-kecil
/// seperti resep & bundle — resep/bundle sendiri adalah kolom di
/// dalam data menu, jadi sudah tersinkron sejak awal; yang baru
/// di sini adalah data yang sebelumnya hanya lokal).
///
/// Disimpan sebagai SATU baris blob id 'extras' di tabel
/// avoera_settings yang sudah ada — tanpa tabel baru di server.
/// Isinya: promo, pengeluaran, hutang, mutasi stok, sesi
/// kasir, antrean dapur, pemasukan, daftar akun kasir
/// (v0.50.0), desain struk, dan draf keranjang.
/// Notifikasi SENGAJA tidak ikut: isinya peringatan yang dibuat
/// otomatis di tiap perangkat dari datanya (datanya sendiri
/// sudah tersinkron, jadi peringatannya muncul sendiri).
class DataEkstra {
  DataEkstra({
    this.promos = const [],
    this.expenses = const [],
    this.hutang = const [],
    this.mutasi = const [],
    this.sesi = const [],
    this.dapur = const [],
    this.pemasukan = const [],
    this.kasir = const [],
    this.loginPerangkat = const [],
    this.struk,
    this.draft,
  });

  final List<Promo> promos;
  final List<Pengeluaran> expenses;
  final List<Hutang> hutang;
  final List<MutasiStok> mutasi;
  final List<SesiKasir> sesi;
  final List<KitchenOrder> dapur;
  final List<Pemasukan> pemasukan;

  /// Daftar akun kasir login PIN (v0.50.0) — sublist ekstra
  /// seperti yang lain, ikut pelacakan dirty-ID (v0.41.0)
  /// supaya edit lokal (tambah/ubah/hapus kasir, reset PIN)
  /// tidak ditimpa salinan server.
  final List<AkunKasir> kasir;

  /// Catatan login per perangkat (v0.55.0, SSO satu akun
  /// satu perangkat): sublist ekstra seperti yang lain.
  final List<CatatanLogin> loginPerangkat;
  final DesainStruk? struk;
  final DraftKasir? draft;

  int get jumlah => promos.length + expenses.length + hutang.length + mutasi.length + sesi.length + dapur.length + pemasukan.length + kasir.length + loginPerangkat.length;

  Map<String, dynamic> toJson() => {
        'promos': [for (final p in promos) p.toJson()],
        'expenses': [for (final e in expenses) e.toJson()],
        'hutang': [for (final h in hutang) h.toJson()],
        'mutasi': [for (final m in mutasi) m.toJson()],
        'sesi': [for (final s in sesi) s.toJson()],
        'dapur': [for (final d in dapur) d.toJson()],
        'pemasukan': [for (final p in pemasukan) p.toJson()],
        'kasir': [for (final k in kasir) k.toJson()],
        'loginPerangkat': [for (final l in loginPerangkat) l.toJson()],
        if (struk != null) 'struk': struk!.toJson(),
        if (draft != null) 'draft': draft!.toJson(),
      };

  static List<T> _daftar<T>(Map<String, dynamic> j, String kunci, T Function(Map<String, dynamic>) dari) {
    final mentah = j[kunci];
    if (mentah is! List) return <T>[];
    return [for (final e in mentah) if (e is Map) dari(e.cast<String, dynamic>())];
  }

  factory DataEkstra.fromJson(Map<String, dynamic> j) => DataEkstra(
        promos: _daftar(j, 'promos', Promo.fromJson),
        expenses: _daftar(j, 'expenses', Pengeluaran.fromJson),
        hutang: _daftar(j, 'hutang', Hutang.fromJson),
        mutasi: _daftar(j, 'mutasi', MutasiStok.fromJson),
        sesi: _daftar(j, 'sesi', SesiKasir.fromJson),
        dapur: _daftar(j, 'dapur', KitchenOrder.fromJson),
        pemasukan: _daftar(j, 'pemasukan', Pemasukan.fromJson),
        // Blob lama (sebelum v0.50.0) tidak punya kunci
        // 'kasir' → daftar kosong, login tidak aktif.
        kasir: _daftar(j, 'kasir', AkunKasir.fromJson),
        // Blob perangkat lama tidak punya kunci ini →
        // daftar kosong; baris loginPerangkat di awan tetap
        // jadi sumbernya (perangkat lama tidak rusak).
        loginPerangkat: _daftar(j, 'loginPerangkat', CatatanLogin.fromJson),
        struk: j['struk'] is Map ? DesainStruk.fromJson((j['struk'] as Map).cast<String, dynamic>()) : null,
        draft: j['draft'] is Map ? DraftKasir.fromJson((j['draft'] as Map).cast<String, dynamic>()) : null,
      );
}

/// Gabungan data ekstra (fungsi murni — bisa dites tanpa
/// jaringan). Per daftar: gabung per id, server menang untuk id
/// yang sama; lalu id HANTU dibuang (pernah dikenal perangkat
/// ini, sudah tidak ada di lokal = dihapus di sini, walau server
/// masih punya salinannya). Benda tunggal (desain struk & draf
/// keranjang): yang menang adalah sisi yang BERUBAH sejak
/// sinkron terakhir menurut bendera kotor dari shell — lokal
/// kotor berarti lokal menang; tidak kotor berarti server
/// menang bila punya (perubahan dari perangkat lain masuk).
DataEkstra gabungEkstra({
  required DataEkstra lokal,
  required DataEkstra server,
  required Map<String, Set<String>> dikenal,
  required bool strukKotor,
  required bool draftKotor,
  Map<String, Set<String>> kotor = const {},
  Set<String> pengeluaranTerhapus = const {},
}) {
  List<T> per<T>(String sub, List<T> lo, List<T> sv, String Function(T) idOf) {
    // Id yang BERUBAH di perangkat ini sejak sinkron terakhir
    // (v0.41.0): lokal yang menang. Tanpa pengecualian ini,
    // server selalu menang per id dan EDIT lokal (ubah
    // pengeluaran/pemasukan, tutup sesi kasir) selalu
    // tertimpa salinan lama dari server — bug yang dilaporkan
    // klien 2026-12-09: "edit tidak tersimpan" dan "tutup
    // kasir tidak bisa" (sesi adalah data ekstra juga).
    final kotorSub = kotor['x:$sub'] ?? const <String>{};
    final hasil = <T>[...lo];
    for (final s in sv) {
      final i = hasil.indexWhere((e) => idOf(e) == idOf(s));
      if (i >= 0) {
        // Sesi tertutup tidak boleh dikalahkan salinan
        // terbuka (v0.55.0, kejadian video 19 Des): edit
        // lokal pada salinan yang masih terbuka kalah dari
        // penutupan yang sudah tercatat di server.
        final tertutupMenang = sub == 'sesi' &&
            s is SesiKasir &&
            hasil[i] is SesiKasir &&
            !s.terbuka &&
            (hasil[i] as SesiKasir).terbuka;
        if (tertutupMenang || !kotorSub.contains(idOf(s))) hasil[i] = s;
      } else {
        hasil.add(s);
      }
    }
    final hantu = idHantuDiServer(
      idServer: {for (final e in sv) idOf(e)},
      idLokal: {for (final e in lo) idOf(e)},
      idDikenal: dikenal['x:$sub'] ?? const <String>{},
    );
    if (hantu.isNotEmpty) hasil.removeWhere((e) => hantu.contains(idOf(e)));
    return hasil;
  }

  // Mutasi disimpan terbaru-di-depan (penulisnya insert(0, …)),
  // jadi hasil gabungan diurutkan menurun menurut waktu.
  final mutasi = per('mutasi', lokal.mutasi, server.mutasi, (m) => m.id)..sort((a, b) => b.waktu.compareTo(a.waktu));
  return DataEkstra(
    promos: per('promos', lokal.promos, server.promos, (p) => p.id),
    // Penanda hapus pengeluaran (v0.62.2) menyaring
    // salinan blob perangkat lama yang masih memuatnya.
    expenses: per('expenses', lokal.expenses, server.expenses, (e) => e.id).where((e) => !pengeluaranTerhapus.contains(e.id)).toList(),
    hutang: per('hutang', lokal.hutang, server.hutang, (h) => h.id),
    mutasi: mutasi,
    sesi: per('sesi', lokal.sesi, server.sesi, (s) => s.id),
    dapur: per('dapur', lokal.dapur, server.dapur, (d) => d.id),
    pemasukan: per('pemasukan', lokal.pemasukan, server.pemasukan, (p) => p.id),
    kasir: per('kasir', lokal.kasir, server.kasir, (k) => k.id),
    loginPerangkat: per('loginPerangkat', lokal.loginPerangkat, server.loginPerangkat, (l) => l.id),
    struk: strukKotor ? (lokal.struk ?? server.struk) : (server.struk ?? lokal.struk),
    draft: draftKotor ? (lokal.draft ?? server.draft) : (server.draft ?? lokal.draft),
  );
}

/// Potret data ekstra hasil gabungan yang baru diterapkan —
/// dasar perbandingan kotor pada sinkron berikutnya
/// (v0.41.0). WAJIB salinan dalam (v0.50.1): daftar data
/// hidup shell diisi dari objek hasil gabungan yang sama,
/// jadi potret yang hanya menunjuk objek itu ikut berubah
/// saat data hidup diubah di tempat (mis. _tutupSesi
/// mengubah ditutupPada) — perbandingan kotor lalu melihat
/// "tidak ada yang berubah" dan gabungan berikutnya
/// mengambil salinan lama server. Kejadian nyata
/// 2026-12-17: kasir yang baru ditutup muncul terbuka lagi
/// tepat di jeda sinkron 2 detik. Salinan lewat JSON
/// memastikan tidak ada objek bersama dengan data hidup.
DataEkstra potretEkstra(DataEkstra hasil) => DataEkstra.fromJson(hasil.toJson());

/// Id data ekstra yang BERUBAH di perangkat ini sejak
/// sinkron terakhir (v0.41.0): bandingkan [lokal] dengan
/// [snapshot] — hasil gabungan yang diterapkan pada sinkron
/// terakhir yang berhasil. Id baru dan id yang isinya beda
/// dianggap kotor. Kunci memakai bentuk 'x:<sub>' seperti
/// [dikenalEkstra].
Map<String, Set<String>> ekstraKotorDariSnapshot({required DataEkstra lokal, required DataEkstra snapshot}) {
  Set<String> per<T>(List<T> lo, List<T> sv, String Function(T) idOf, Map<String, dynamic> Function(T) jsonOf) {
    final petaSnapshot = {for (final e in sv) idOf(e): jsonEncode(jsonOf(e))};
    return {
      for (final e in lo)
        if (petaSnapshot[idOf(e)] != jsonEncode(jsonOf(e))) idOf(e),
    };
  }

  return {
    'x:promos': per(lokal.promos, snapshot.promos, (p) => p.id, (p) => p.toJson()),
    'x:expenses': per(lokal.expenses, snapshot.expenses, (e) => e.id, (e) => e.toJson()),
    'x:hutang': per(lokal.hutang, snapshot.hutang, (h) => h.id, (h) => h.toJson()),
    'x:mutasi': per(lokal.mutasi, snapshot.mutasi, (m) => m.id, (m) => m.toJson()),
    'x:sesi': per(lokal.sesi, snapshot.sesi, (s) => s.id, (s) => s.toJson()),
    'x:dapur': per(lokal.dapur, snapshot.dapur, (d) => d.id, (d) => d.toJson()),
    'x:pemasukan': per(lokal.pemasukan, snapshot.pemasukan, (p) => p.id, (p) => p.toJson()),
    'x:kasir': per(lokal.kasir, snapshot.kasir, (k) => k.id, (k) => k.toJson()),
    'x:loginPerangkat': per(lokal.loginPerangkat, snapshot.loginPerangkat, (l) => l.id, (l) => l.toJson()),
  };
}

/// Keanggotaan id data ekstra sesudah gabungan — dicatat shell
/// sebagai dasar keputusan hantu pada sinkron berikutnya.
Map<String, Set<String>> dikenalEkstra(DataEkstra g) => {
      'x:promos': {for (final p in g.promos) p.id},
      'x:expenses': {for (final e in g.expenses) e.id},
      'x:hutang': {for (final h in g.hutang) h.id},
      'x:mutasi': {for (final m in g.mutasi) m.id},
      'x:sesi': {for (final s in g.sesi) s.id},
      'x:dapur': {for (final d in g.dapur) d.id},
      'x:pemasukan': {for (final p in g.pemasukan) p.id},
      'x:kasir': {for (final k in g.kasir) k.id},
      'x:loginPerangkat': {for (final l in g.loginPerangkat) l.id},
    };

/// Sublist data ekstra yang sejak v0.53.0 disimpan sebagai
/// BARIS SENDIRI-SENDIRI di tabel `avoera_items`
/// (business_key, jenis, id, data, updated_at) — bukan lagi
/// hanya di dalam satu blob 'extras'. Nama jenis persis
/// nama kunci blob-nya. Desain struk & draf keranjang
/// (objek tunggal) tetap tinggal di blob.
const sublistBarisEkstra = ['promos', 'expenses', 'hutang', 'mutasi', 'sesi', 'dapur', 'pemasukan', 'kasir', 'loginPerangkat'];

/// Jenis baris penanda hapus di `avoera_items`: id-nya
/// `<sub>:<id item>`. Penanda ini yang membuat penghapusan
/// menyebar ke perangkat lain dan tidak hidup lagi dari
/// cermin blob perangkat versi lama — di dunia blob murni
/// penghapusan antar perangkat memang tidak pernah menyebar
/// (yang menghapus mengunggah blob tanpa itemnya, perangkat
/// lain menggabung dan mengunggahnya kembali).
const jenisPenandaHapus = 'hapus';

/// Awalan id penanda hapus transaksi di `avoera_items`
/// (v0.61.0, Reset Penjualan): id penandanya
/// `transaksi:<uuid>`. Gabungan ekstra versi lama mengabaikan
/// penanda berawalan ini (sublist-nya tidak dikenal) dan
/// tidak pernah menghapus barisnya, jadi penanda aman dari
/// perangkat yang belum update.
const awalanPenandaTx = 'transaksi:';

/// Awalan id penanda hapus bahan di `avoera_items`
/// (v0.62.0): id penandanya `bahan:<id bahan>`. Sama seperti
/// penanda transaksi: perangkat lama mengabaikannya dan
/// tidak pernah menghapus barisnya, jadi bahan yang dihapus
/// tidak bangkit dari unggahan perangkat lama.
const awalanPenandaBahan = 'bahan:';

/// Awalan id penanda hapus menu di `avoera_items`
/// (v0.62.1): id penandanya `menu:<id menu>`. Pola sama
/// dengan penanda bahan/transaksi.
const awalanPenandaMenu = 'menu:';

/// Gabungan transaksi lokal + server dengan penanda hapus
/// Reset Penjualan (v0.61.0, fungsi murni): transaksi
/// berpenanda [terhapus] dibuang dari DUA sumber — salinan
/// perangkat lain yang masih memegangnya tidak bisa
/// menghidupkannya lagi di perangkat ini. Id sama: salinan
/// server menang (perilaku lama). Hasil terurut waktu.
List<TxRecord> gabungTransaksi(List<TxRecord> lokal, List<TxRecord> server, Set<String> terhapus) {
  final hasil = <String, TxRecord>{};
  for (final t in lokal) {
    if (!terhapus.contains(kunciTx(t))) hasil[kunciTx(t)] = t;
  }
  for (final t in server) {
    if (!terhapus.contains(kunciTx(t))) hasil[kunciTx(t)] = t;
  }
  return hasil.values.toList()..sort((a, b) => a.at.compareTo(b.at));
}

/// Kekayaan isi satu menu untuk gabungan tanpa cap:
/// varian + baris resep + bundle + alamat foto. Menu
/// basi/contoh (varian/resep/foto kosong) kalah dari menu
/// yang isinya lengkap — kosong ditafsirkan "belum pernah
/// punya", bukan "sengaja dikosongkan".
int _kekayaanMenu(MenuItem m) =>
    m.varian.length * 10 +
    m.recipe.length +
    m.bundle.length +
    m.varian.fold<int>(0, (a, v) => a + v.resep.length) +
    ((m.fotoUrl != null && m.fotoUrl!.isNotEmpty) ? 1 : 0);

/// Gabungan menu lokal + server anti-timpa (v0.62.1,
/// fungsi murni). Sebelumnya menu diunggah utuh SEBELUM
/// ditarik: perangkat basi yang membuka aplikasi menimpa
/// menu bagus di awan (insiden 22–23 Des: varian/resep/
/// fotoUrl 5 menu Alpukat kosong, pulih dari tablet kafe).
///
/// Aturan per id menu:
/// - Dua-duanya punya cap [MenuItem.diubahPada] berbeda →
///   cap lebih baru menang (edit eksplisit, termasuk
///   mengosongkan varian dengan sengaja).
/// - Cap sama-sama kosong/sama (data lama) → isi lebih
///   kaya menang; seri → salinan server.
/// - Alamat foto kosong tidak mengosongkan yang terisi,
///   kecuali pemenangnya cap-nya tegas lebih baru.
/// - Berkas foto lokal + penanda kotor milik perangkat
///   ini dipertahankan walau salinan server yang menang.
/// - Menu berpenanda [terhapus] dibuang dari dua sumber,
///   kecuali ditambah lagi dengan cap lebih baru dari
///   waktu penanda (hidup lagi).
List<MenuItem> gabungMenu({
  required List<MenuItem> lokal,
  required List<MenuItem> server,
  Set<String> terhapus = const {},
  Map<String, DateTime> waktuHapus = const {},
}) {
  final serverPerId = {for (final m in server) m.id: m};
  final hasil = <MenuItem>[];
  final sudah = <String>{};

  MenuItem pilih(MenuItem lo, MenuItem sv) {
    final capLo = lo.diubahPada;
    final capSv = sv.diubahPada;
    final MenuItem menang;
    final MenuItem kalah;
    var tegas = false;
    if (capLo != null && capSv != null && capLo != capSv) {
      tegas = true;
      menang = capLo.isAfter(capSv) ? lo : sv;
      kalah = menang == lo ? sv : lo;
    } else if (_kekayaanMenu(lo) > _kekayaanMenu(sv)) {
      menang = lo;
      kalah = sv;
    } else {
      menang = sv;
      kalah = lo;
    }
    // Foto awan kosong tidak mengosongkan yang terisi
    // (salinan perangkat lama tidak mengenal fotoUrl).
    if (!tegas && (menang.fotoUrl == null || menang.fotoUrl!.isEmpty) && kalah.fotoUrl != null && kalah.fotoUrl!.isNotEmpty) {
      menang.fotoUrl = kalah.fotoUrl;
    }
    // Cache foto perangkat ini tetap milik perangkat ini.
    if (menang == sv) {
      if (lo.imagePath != null && lo.imagePath!.isNotEmpty) menang.imagePath = lo.imagePath;
      if (lo.fotoKotor) menang.fotoKotor = true;
    }
    // Cap gabungan = yang terbaru dari dua sisi.
    menang.diubahPada = (capLo != null && capSv != null) ? (capLo.isAfter(capSv) ? capLo : capSv) : (capLo ?? capSv);
    return menang;
  }

  void proses(MenuItem? lo, MenuItem? sv) {
    final acuan = lo ?? sv!;
    if (terhapus.contains(acuan.id)) {
      final waktu = waktuHapus[acuan.id];
      final hidupLagi = waktu != null && [lo?.diubahPada, sv?.diubahPada].any((t) => t != null && t.isAfter(waktu));
      if (!hidupLagi) return;
    }
    hasil.add(lo != null && sv != null ? pilih(lo, sv) : acuan);
  }

  for (final lo in lokal) {
    sudah.add(lo.id);
    proses(lo, serverPerId[lo.id]);
  }
  for (final sv in server) {
    if (!sudah.contains(sv.id)) proses(null, sv);
  }
  return hasil;
}

/// Gabungan cabang anti-timpa (v0.62.1): cap
/// [Branch.diubahPada] terbaru menang per id; tanpa cap
/// salinan server menang dan alamat/telepon kosong tidak
/// mengosongkan yang terisi.
List<Branch> gabungCabang({required List<Branch> lokal, required List<Branch> server}) {
  final serverPerId = {for (final b in server) b.id: b};
  final hasil = <Branch>[];
  final sudah = <String>{};
  for (final lo in lokal) {
    sudah.add(lo.id);
    final sv = serverPerId[lo.id];
    if (sv == null) {
      hasil.add(lo);
      continue;
    }
    final capLo = lo.diubahPada;
    final capSv = sv.diubahPada;
    if (capLo != null && capSv != null && capLo != capSv) {
      hasil.add(capLo.isAfter(capSv) ? lo : sv);
    } else {
      if (sv.address.isEmpty && lo.address.isNotEmpty) sv.address = lo.address;
      if (sv.phone.isEmpty && lo.phone.isNotEmpty) sv.phone = lo.phone;
      sv.diubahPada = capLo ?? capSv;
      hasil.add(sv);
    }
  }
  for (final sv in server) {
    if (!sudah.contains(sv.id)) hasil.add(sv);
  }
  return hasil;
}

/// Bagian-bagian pengaturan yang digabung per bagian
/// (v0.62.1) beserta kunci JSON-nya. Cap tiap bagian ada
/// di `diubahPadaBagian`.
const bagianPengaturan = <String, List<String>>{
  'profil': ['businessName', 'businessAddress', 'businessPhone', 'businessPhotoUrl'],
  'kategori': ['menuCategories'],
  'persen': ['servicePercent', 'taxPercent'],
  'margin': ['batasMarginTipis', 'batasMarginCukup', 'targetMargin', 'versiAmbangMargin'],
  'dapur': ['kitchenEnabled'],
  'pin': ['pinHash'],
};

bool _profilContoh(Map<String, dynamic> j) =>
    j['businessName'] == 'Avorea Cafe & Resto' && j['businessAddress'] == 'Jl. Merdeka No. 10, Polewali Mandar' && j['businessPhone'] == '0812-3456-7890';

bool _kategoriContoh(Object? v) {
  if (v is! List || v.isEmpty) return true;
  final daftar = v.map((e) => e.toString()).toList();
  return daftar.length == kategoriBawaan.length && daftar.every(kategoriBawaan.contains);
}

/// Gabungan pengaturan lokal + server per bagian
/// anti-timpa (v0.62.1, fungsi murni). Sebelumnya baris
/// pengaturan diunggah utuh sebelum ditarik: perangkat
/// basi/contoh mengembalikan profil usaha awan jadi
/// contoh (insiden 22–23 Des).
///
/// Aturan per bagian: cap `diubahPadaBagian` lebih baru
/// menang; cap sama/kosong (data lama) → server menang,
/// KECUALI nilai contoh/kosong tidak pernah menimpa nilai
/// asli (profil contoh, kategori bawaan/kosong, logo
/// kosong). Daftar penanda hapus digabung union, cap
/// bagian diambil yang terbaru. Server null → lokal apa
/// adanya (usaha baru).
Map<String, dynamic> gabungPengaturan({required Map<String, dynamic> lokal, required Map<String, dynamic>? server}) {
  if (server == null) return Map<String, dynamic>.from(lokal);
  final hasil = Map<String, dynamic>.from(server);
  final capLokal = (lokal['diubahPadaBagian'] as Map?)?.cast<String, dynamic>() ?? const {};
  final capServer = (server['diubahPadaBagian'] as Map?)?.cast<String, dynamic>() ?? const {};
  final capHasil = <String, String>{};

  for (final bagian in bagianPengaturan.entries) {
    final tLo = DateTime.tryParse('${capLokal[bagian.key] ?? ''}');
    final tSv = DateTime.tryParse('${capServer[bagian.key] ?? ''}');
    final capMenang = (tLo != null && tSv != null) ? (tLo.isAfter(tSv) ? tLo : tSv) : (tLo ?? tSv);
    if (capMenang != null) capHasil[bagian.key] = capMenang.toUtc().toIso8601String();

    final bool lokalMenang;
    if (tLo != null && tSv != null && tLo != tSv) {
      lokalMenang = tLo.isAfter(tSv);
    } else if (bagian.key == 'profil' && _profilContoh(lokal) && !_profilContoh(server)) {
      lokalMenang = false;
    } else if (bagian.key == 'profil' && _profilContoh(server) && !_profilContoh(lokal)) {
      lokalMenang = true;
    } else if (bagian.key == 'kategori' && _kategoriContoh(lokal['menuCategories']) && !_kategoriContoh(server['menuCategories'])) {
      lokalMenang = false;
    } else if (bagian.key == 'kategori' && _kategoriContoh(server['menuCategories']) && !_kategoriContoh(lokal['menuCategories'])) {
      lokalMenang = true;
    } else if (bagian.key == 'pin' && (lokal['pinHash'] as String? ?? '').isNotEmpty && (server['pinHash'] as String? ?? '').isEmpty) {
      lokalMenang = true;
    } else {
      // Tanpa cap pembeda: server menang — perangkat lama
      // yang belum mengenal cap tidak menimpa awan.
      lokalMenang = false;
    }
    final sumber = lokalMenang ? lokal : server;
    for (final kunci in bagian.value) {
      if (sumber.containsKey(kunci)) hasil[kunci] = sumber[kunci];
    }
    // Logo kosong tidak mengosongkan logo terisi, kecuali
    // bagian profil menang tegas lewat cap lebih baru.
    if (bagian.key == 'profil') {
      final tegas = tLo != null && tSv != null && tLo != tSv;
      final logoHasil = hasil['businessPhotoUrl'] as String?;
      final logoLain = (lokalMenang ? server : lokal)['businessPhotoUrl'] as String?;
      if (!tegas && (logoHasil == null || logoHasil.isEmpty) && logoLain != null && logoLain.isNotEmpty) {
        hasil['businessPhotoUrl'] = logoLain;
      }
    }
  }

  // Penanda hapus: union, hanya boleh bertambah.
  for (final kunci in ['cabangTerhapus', 'txTerhapus', 'bahanTerhapus', 'menuTerhapus', 'pengeluaranTerhapus']) {
    final gabung = <String>{
      ...((lokal[kunci] as List?)?.map((e) => e.toString()) ?? const <String>[]),
      ...((server[kunci] as List?)?.map((e) => e.toString()) ?? const <String>[]),
    };
    hasil[kunci] = gabung.toList();
  }
  if (lokal['onboarded'] == true || server['onboarded'] == true) hasil['onboarded'] = true;
  hasil['diubahPadaBagian'] = capHasil;
  // Kunci khusus perangkat tidak ikut hasil gabungan,
  // walau baris server lama masih menyimpannya.
  for (final k in ['supabaseUrl', 'supabaseAnonKey', 'businessKey', 'lastSyncLabel', 'modeTema', 'warnaTema', 'branches', 'activeBranchId', 'backendBawaanDitanam', 'businessPhotoPath', 'businessPhotoKotor', 'cloudSyncEnabled']) {
    hasil.remove(k);
  }
  return hasil;
}

/// Gabungan bahan lokal + server berbasis DELTA mutasi
/// (v0.62.0, fungsi murni). Sebelumnya stok adalah nilai
/// mutlak dan penulis terakhir menang: perangkat A masuk
/// +9 kg (stok 5,28 → 14,28), perangkat B yang masih
/// memegang stok basi 5,28 masuk +1 kg lalu sinkron —
/// stok akhir 6,28, yang +9 hilang walau mutasinya
/// tercatat (laporan klien 22 Des 10:39).
///
/// Sekarang tiap bahan mengingat id mutasi yang sudah
/// tercermin di stoknya ([Ingredient.mutasiDiterapkan]).
/// Stok gabungan = stok satu sisi + delta mutasi sisi
/// lain yang belum tercermin di sisi itu, jadi tulisan
/// bersamaan dua perangkat dua-duanya nempel: contoh di
/// atas hasilnya 15,28. Mutasi yang sama (id sama) tidak
/// pernah diterapkan dua kali, dan barang masuk dobel
/// persis (bahan/jumlah/stokSesudah/catatan sama dalam
/// 2 menit — kejadian +7 kg dua kali 20 Des) dihitung
/// sekali.
///
/// Data lama / tulisan perangkat lama (mutasiDiterapkan
/// kosong): dianggap semua mutasi yang dikenal sudah
/// tercermin di stoknya, lalu daftarnya disemai dari
/// gabungan ini. Bila dua-duanya lama DAN rantai
/// stokSesudah mutasinya patah (bukti tulisan bersamaan
/// yang saling menimpa), stok dibangun ulang dari dasar
/// mutasi tertua + semua delta unik — itu memulihkan
/// +9 yang hilang pada kejadian klien. Batasnya: mutasi
/// yang hilang dari tengah riwayat (pangkas 800) membuat
/// pembangunan ulang tidak bisa dipercaya; rantai yang
/// utuh tidak pernah dibangun ulang.
///
/// Kolom selain stok (nama/satuan/batas/harga/satuan
/// resep) dimenangkan cap [Ingredient.diubahPada]
/// terbaru; sama-sama lama → lokal menang (perilaku
/// unggah-dulu yang lama). Bahan berpenanda [terhapus]
/// dibuang dari dua sumber.
List<Ingredient> gabungBahan({
  required List<Ingredient> lokal,
  required List<Ingredient> server,
  required List<MutasiStok> mutasi,
  Set<String> terhapus = const {},
  Map<String, DateTime> waktuHapus = const {},
}) {
  const eps = 0.000001;
  // Mutasi per bahan, urut waktu naik.
  final perBahan = <String, List<MutasiStok>>{};
  for (final m in mutasi) {
    (perBahan[m.ingredientId] ??= []).add(m);
  }
  for (final daftar in perBahan.values) {
    daftar.sort((a, b) => a.waktu.compareTo(b.waktu));
  }

  // Delta efektif per id mutasi: barang masuk dobel persis
  // dalam 2 menit (input yang sama tercatat dua kali)
  // delta keduanya 0 supaya stok tidak mengganda.
  final delta = <String, double>{};
  perBahan.forEach((_, daftar) {
    MutasiStok? sebelumnya;
    for (final m in daftar) {
      var d = m.jumlah;
      final s = sebelumnya;
      if (s != null &&
          m.jenis == 'masuk' &&
          s.jenis == 'masuk' &&
          (m.jumlah - s.jumlah).abs() < eps &&
          (m.stokSesudah - s.stokSesudah).abs() < eps &&
          m.catatan == s.catatan &&
          m.waktu.difference(s.waktu).inSeconds.abs() <= 120) {
        d = 0;
      } else {
        sebelumnya = m;
      }
      delta[m.id] = d;
    }
  });

  Ingredient salinDari(Ingredient sumber, double stok, List<String> diterapkan) => Ingredient(
        id: sumber.id,
        name: sumber.name,
        stock: stok,
        unit: sumber.unit,
        minStock: sumber.minStock,
        maxStock: sumber.maxStock,
        costPerUnit: sumber.costPerUnit,
        satuanResep: sumber.satuanResep,
        mutasiDiterapkan: diterapkan,
        diubahPada: sumber.diubahPada,
      );

  final serverPerId = {for (final i in server) i.id: i};
  final hasil = <Ingredient>[];
  final sudah = <String>{};

  void proses(Ingredient? lo, Ingredient? sv) {
    final acuan = lo ?? sv!;
    if (terhapus.contains(acuan.id)) {
      // Bahan yang ditambah LAGI sesudah dihapus (id sama,
      // mis. nama sama) hidup lagi: cap diubahPada-nya lebih
      // baru dari waktu penanda hapus. Salinan basi perangkat
      // lama capnya kosong/lebih tua — tetap dibuang.
      final waktu = waktuHapus[acuan.id];
      final hidupLagi = waktu != null &&
          [lo?.diubahPada, sv?.diubahPada].any((t) => t != null && t.isAfter(waktu));
      if (!hidupLagi) return;
    }
    final daftarMutasi = perBahan[acuan.id] ?? const <MutasiStok>[];
    final dikenal = {for (final m in daftarMutasi) m.id};

    // Satu sisi saja: pakai apa adanya, semai daftar
    // mutasi yang dikenal supaya sinkron berikutnya bisa
    // membedakan delta baru. Mutasi dikenal yang belum
    // tercermin (dari perangkat ketiga) diterapkan.
    if (lo == null || sv == null) {
      final satu = acuan;
      var stok = satu.stock;
      final diterapkan = {...satu.mutasiDiterapkan};
      if (diterapkan.isNotEmpty) {
        for (final m in daftarMutasi) {
          if (!diterapkan.contains(m.id)) stok += delta[m.id] ?? m.jumlah;
        }
      }
      diterapkan.addAll(dikenal);
      hasil.add(salinDari(satu, stok, diterapkan.toList()));
      return;
    }

    final loLama = lo.mutasiDiterapkan.isEmpty;
    final svLama = sv.mutasiDiterapkan.isEmpty;
    final loSet = loLama ? {...dikenal} : {...lo.mutasiDiterapkan};
    final svSet = svLama ? {...dikenal} : {...sv.mutasiDiterapkan};

    double jumlahDelta(Set<String> ids) {
      var total = 0.0;
      for (final id in ids) {
        total += delta[id] ?? 0;
      }
      return total;
    }

    final double stok;
    if (loLama && svLama) {
      // Dua-duanya data lama: periksa rantai stokSesudah.
      // Rantai patah = tulisan bersamaan saling menimpa;
      // bangun ulang dari dasar mutasi tertua.
      var patah = false;
      for (var i = 1; i < daftarMutasi.length; i++) {
        final dasarBerikut = daftarMutasi[i].stokSesudah - daftarMutasi[i].jumlah;
        if ((dasarBerikut - daftarMutasi[i - 1].stokSesudah).abs() > 0.001) {
          // Dobel masuk persis juga mematahkan rantai tapi
          // bukan kehilangan stok — delta-nya sudah 0 di
          // peta delta, pembangunan ulang tetap benar.
          patah = true;
          break;
        }
      }
      if (patah && daftarMutasi.isNotEmpty) {
        final dasar = daftarMutasi.first.stokSesudah - daftarMutasi.first.jumlah;
        stok = dasar + jumlahDelta(dikenal);
      } else {
        stok = sv.stock;
      }
    } else if (loLama) {
      // Lokal tulisan lama, server sudah delta: dasar
      // server + delta yang hanya dikenal lokal-lama
      // (semua mutasi dikenal) belum tercermin di server.
      stok = sv.stock + jumlahDelta(loSet.difference(svSet));
    } else if (svLama) {
      stok = lo.stock + jumlahDelta(svSet.difference(loSet));
    } else {
      // Dua-duanya delta: simetris, dua-duanya nempel.
      stok = lo.stock + jumlahDelta(svSet.difference(loSet));
    }

    // Kolom selain stok: cap ubah terbaru menang.
    final capLo = lo.diubahPada;
    final capSv = sv.diubahPada;
    final pemenangKolom = (capSv != null && (capLo == null || capSv.isAfter(capLo))) ? sv : lo;
    final diterapkan = {...loSet, ...svSet, ...dikenal}.toList();
    final gabung = salinDari(pemenangKolom, stok, diterapkan);
    gabung.diubahPada = (capLo != null && capSv != null) ? (capLo.isAfter(capSv) ? capLo : capSv) : (capLo ?? capSv);
    hasil.add(gabung);
  }

  for (final lo in lokal) {
    sudah.add(lo.id);
    proses(lo, serverPerId[lo.id]);
  }
  for (final sv in server) {
    if (!sudah.contains(sv.id)) proses(null, sv);
  }
  return hasil;
}

/// Hasil gabungan baris (v0.53.0): data gabungan siap
/// diterapkan shell, baris yang harus di-upsert, baris yang
/// harus dihapus, dan cermin blob untuk perangkat versi
/// lama yang masih membaca/menulis blob.
class HasilGabungBaris {
  HasilGabungBaris({required this.gabungan, required this.upsert, required this.hapusBaris, required this.cermin});

  final DataEkstra gabungan;

  /// Baris siap upsert: {jenis, id, data, updated_at}
  /// (business_key ditambah pemanggil). HANYA item yang
  /// berubah/baru/terimpor — bukan seluruh daftar.
  final List<Map<String, dynamic>> upsert;

  /// Baris yang harus dihapus (item terhapus lokal atau
  /// penanda hapus yang kalah oleh edit lokal).
  final List<({String jenis, String id})> hapusBaris;

  /// Isi blob 'extras' cermin: sublist hasil gabungan
  /// (dengan cap diubahPada bila dikenal) + struk/draft.
  final Map<String, dynamic> cermin;
}

/// Kesamaan isi JSON yang dalam (peta/daftar/skalar),
/// mengabaikan cap 'diubahPada' di tingkat teratas item.
/// Perbandingan teks JSON tidak cukup: jsonb Postgres tidak
/// menjaga urutan kunci, jadi salinan baris dan salinan
/// model bisa beda urutan walau isinya sama persis.
bool _samaIsiItem(Map<String, dynamic>? a, Map<String, dynamic>? b) {
  if (a == null || b == null) return a == b;
  bool sama(Object? x, Object? y) {
    if (x is Map && y is Map) {
      if (x.length != y.length) return false;
      for (final k in x.keys) {
        if (!y.containsKey(k) || !sama(x[k], y[k])) return false;
      }
      return true;
    }
    if (x is List && y is List) {
      if (x.length != y.length) return false;
      for (var i = 0; i < x.length; i++) {
        if (!sama(x[i], y[i])) return false;
      }
      return true;
    }
    return x == y;
  }

  final aa = {...a}..remove('diubahPada');
  final bb = {...b}..remove('diubahPada');
  return sama(aa, bb);
}

DateTime? _capItem(Map<String, dynamic>? j) {
  final c = j?['diubahPada'];
  return c is String ? DateTime.tryParse(c) : null;
}

/// Gabungan data ekstra per baris (v0.53.0, fungsi murni).
///
/// Kenapa: sublist blob hidup dalam SATU berkas; tiap
/// sinkron mengunggah seluruh berkas, jadi dua perangkat
/// yang sinkron berdekatan saling menimpa (penutupan kasir
/// hilang tertimpa salinan lama — keluhan berulang Adnan).
/// Sekarang tiap item adalah baris sendiri di
/// `avoera_items`; perangkat hanya meng-upsert item yang
/// berubah, jadi perubahan perangkat lain pada item lain
/// tidak pernah tertimpa.
///
/// Sumber per item: lokal perangkat ini, baris server,
/// blob server (cermin untuk perangkat versi lama +
/// tulisan perangkat versi lama), dan potret hasil
/// gabungan sinkron terakhir yang berhasil (dasar
/// "berubah sejak sinkron terakhir"). Aturannya:
/// - Edit lokal (kotor vs potret) menang atas semuanya,
///   termasuk penanda hapus — pola v0.41.0 dipertahankan.
/// - Hapus lokal menang atas baris yang tidak berubah;
///   edit dari perangkat lain mengalahkan hapus lokal
///   (aman untuk data uang: yang diedit tidak hilang).
/// - Penanda hapus dari perangkat lain menghapus item
///   lokal yang tidak berubah, dan memblokir item itu
///   hidup lagi dari blob perangkat lama.
/// - Baris vs blob sama-sama berubah: cap diubahPada
///   terbaru menang; blob tanpa cap (tulisan perangkat
///   lama / cermin lama) kalah dari baris — kecuali
///   penutupan sesi dari perangkat lama (ditutupPada
///   terisi melawan baris yang masih terbuka) tetap
///   diimpor, dan blob tidak pernah boleh MEMBUKA LAGI
///   sesi yang di potret sudah tertutup (unggahan basi
///   perangkat lama tidak membatalkan penutupan).
/// - Blob berubah sendirian (perangkat lama mengubah /
///   migrasi pertama): diimpor dan di-upsert jadi baris.
///   Kunci yang tidak dikenal perangkat lama (peran akun,
///   cap) dipertahankan dari potret/baris supaya edit nama
///   dari aplikasi lama tidak menurunkan Owner jadi Kasir.
/// - Penghapusan lewat blob TIDAK diimpor: blob yang
///   kehilangan item tidak bisa dibedakan dari unggahan
///   basi yang belum melihat item itu. Hapus dari
///   perangkat lama baru menyebar sesudah perangkat itu
///   update — batas masa peralihan yang disadari.
/// - Item pemenang yang belum punya baris (migrasi)
///   di-upsert; mutasi dipangkas 800 terbaru, sisanya
///   dihapus barisnya + diberi penanda.
HasilGabungBaris gabungBarisEkstra({
  required DataEkstra lokal,
  required DataEkstra snapshot,
  required Map<String, Set<String>> dikenal,
  required Map<String, Set<String>> kotor,
  required List<Map<String, dynamic>> barisServer,
  required Map<String, dynamic>? blobServer,
  required bool strukKotor,
  required bool draftKotor,
  required DateTime sekarang,
}) {
  final capSekarang = sekarang.toUtc().toIso8601String();
  final lokalJson = lokal.toJson();
  final snapshotJson = snapshot.toJson();

  // Baris server dipisah: item hidup per jenis + penanda.
  final barisPerJenis = <String, Map<String, Map<String, dynamic>>>{
    for (final sub in sublistBarisEkstra) sub: {},
  };
  final penanda = <String, Map<String, dynamic>>{}; // '<sub>:<id>' -> data penanda
  for (final r in barisServer) {
    final jenis = r['jenis'] as String?;
    final id = r['id'] as String?;
    final data = r['data'];
    if (jenis == null || id == null || data is! Map) continue;
    if (jenis == jenisPenandaHapus) {
      penanda[id] = data.cast<String, dynamic>();
    } else if (barisPerJenis.containsKey(jenis)) {
      barisPerJenis[jenis]![id] = data.cast<String, dynamic>();
    }
  }

  Map<String, Map<String, dynamic>> petaDari(Object? mentah) {
    if (mentah is! List) return {};
    return {
      for (final e in mentah)
        if (e is Map && e['id'] is String) e['id'] as String: e.cast<String, dynamic>(),
    };
  }

  final upsert = <Map<String, dynamic>>[];
  final hapusBaris = <({String jenis, String id})>[];
  final cermin = <String, dynamic>{};
  final gabunganJson = <String, dynamic>{};

  void antreUpsert(String jenis, String id, Map<String, dynamic> data) {
    upsert.add({'jenis': jenis, 'id': id, 'data': data, 'updated_at': capSekarang});
  }

  for (final sub in sublistBarisEkstra) {
    final lo = petaDari(lokalJson[sub]);
    final sn = petaDari(snapshotJson[sub]);
    final rw = barisPerJenis[sub]!;
    final bl = petaDari(blobServer?[sub]);
    final kotorSub = kotor['x:$sub'] ?? const <String>{};
    final dikenalSub = dikenal['x:$sub'] ?? const <String>{};

    // Urutan hasil: urutan lokal dulu (tampilan tidak
    // melompat), lalu id yang hanya ada di sumber lain.
    final urutanId = <String>[
      ...lo.keys,
      for (final id in rw.keys)
        if (!lo.containsKey(id)) id,
      for (final id in bl.keys)
        if (!lo.containsKey(id) && !rw.containsKey(id)) id,
      for (final id in sn.keys)
        if (!lo.containsKey(id) && !rw.containsKey(id) && !bl.containsKey(id)) id,
    ];

    final pemenang = <String, Map<String, dynamic>>{};

    for (final id in urutanId) {
      final l = lo[id];
      final s = sn[id];
      final r = rw[id];
      var b = bl[id];
      final tanda = penanda['$sub:$id'];
      final lKotor = l != null && kotorSub.contains(id);
      // Dikenal perangkat ini tapi sudah tidak ada di lokal
      // = dihapus di sini (v0.62.0: potret boleh kosong —
      // pengeluaran lama "Grab Barang" bangkit lagi karena
      // hapusnya hanya diakui bila potret memuatnya).
      final lHapus = l == null && dikenalSub.contains(id) && (s != null || r != null || b != null);
      final rBerubah = r != null && !_samaIsiItem(r, s);
      var bBerubah = b != null && !_samaIsiItem(b, s);

      // Blob dari perangkat lama kehilangan kunci yang
      // belum dikenalnya (peran akun v0.52.0, cap): kunci
      // itu dipertahankan dari baris/potret, lalu perubahan
      // blob dinilai ulang — edit nama dari aplikasi lama
      // tidak boleh menurunkan Owner jadi Kasir.
      if (b != null && bBerubah) {
        final acuan = r ?? s;
        if (acuan != null) {
          final dilengkapi = {...b};
          for (final kunci in acuan.keys) {
            if (!dilengkapi.containsKey(kunci)) dilengkapi[kunci] = acuan[kunci];
          }
          b = dilengkapi;
          bBerubah = !_samaIsiItem(b, s);
        }
      }
      // Blob tidak pernah membuka lagi sesi tertutup.
      final blobMembukaLagi = sub == 'sesi' && s != null && s['ditutupPada'] != null && b != null && b['ditutupPada'] == null;

      // Sesi tertutup menang atas salinan terbuka untuk id
      // yang sama (v0.55.0, kejadian video 19 Des): cap
      // yang lebih baru pada salinan terbuka perangkat lain
      // tidak boleh membuka lagi sesi yang sudah ditutup.
      // Dua-duanya tertutup → aturan cap biasa di bawah.
      final sesiTertutupBaris = sub == 'sesi' && r != null && r['ditutupPada'] != null;
      final sesiTertutupBlob = sub == 'sesi' && b != null && b['ditutupPada'] != null;
      final sesiLokalTerbuka = sub == 'sesi' && l != null && l['ditutupPada'] == null;

      Map<String, dynamic>? menang;
      if (lKotor && sesiLokalTerbuka && sesiTertutupBaris) {
        // Edit lokal pada salinan terbuka kalah dari
        // penutupan di baris server; tidak ada upsert.
        menang = r;
        if (tanda != null) hapusBaris.add((jenis: jenisPenandaHapus, id: '$sub:$id'));
      } else if (lKotor && sesiLokalTerbuka && sesiTertutupBlob) {
        // Penutupan dari perangkat lama (blob) juga menang
        // atas edit terbuka lokal: impor + jadikan baris.
        menang = {...b, 'diubahPada': _capItem(b)?.toUtc().toIso8601String() ?? capSekarang};
        antreUpsert(sub, id, menang);
        if (tanda != null) hapusBaris.add((jenis: jenisPenandaHapus, id: '$sub:$id'));
      } else if (lKotor) {
        // Edit lokal menang atas semuanya, termasuk penanda
        // hapus perangkat lain.
        menang = {...l, 'diubahPada': capSekarang};
        antreUpsert(sub, id, menang);
        if (tanda != null) hapusBaris.add((jenis: jenisPenandaHapus, id: '$sub:$id'));
      } else if (lHapus) {
        if (rBerubah && s != null) {
          // Diedit perangkat lain sesudah potret: edit
          // mengalahkan hapus lokal, item hidup lagi di sini.
          menang = r;
        } else {
          // Hapus lokal menyebar: baris dihapus + penanda
          // dipasang supaya perangkat lain ikut menghapus
          // dan blob lama tidak menghidupkannya lagi.
          if (r != null) hapusBaris.add((jenis: sub, id: id));
          if (tanda == null) {
            antreUpsert(jenisPenandaHapus, '$sub:$id', {'diubahPada': capSekarang});
          }
          menang = null;
        }
      } else if (tanda != null) {
        // Dihapus perangkat lain; lokal tidak berubah →
        // terima penghapusan. Penanda menang juga atas
        // BARIS yang diunggah ulang perangkat lama/basi
        // (v0.62.2, Grab Barang "ada terus" di lapangan):
        // sebelumnya penanda hanya menang bila baris
        // server kosong, jadi unggahan ulang barisnya
        // menghidupkan pengeluaran itu lagi. Salinan hidup
        // hanya menang bila cap ubahnya tegas lebih baru
        // dari cap penanda (diedit/ditambah lagi sesudah
        // dihapus); cap kosong/lama kalah.
        final capTanda = _capItem(tanda);
        Map<String, dynamic>? hidupLagi;
        for (final calon in [r, b, l]) {
          final cap = _capItem(calon);
          if (calon != null && cap != null && (capTanda == null || cap.isAfter(capTanda))) {
            if (hidupLagi == null || cap.isAfter(_capItem(hidupLagi)!)) hidupLagi = calon;
          }
        }
        if (hidupLagi != null) {
          menang = hidupLagi;
          if (r == null || !_samaIsiItem(r, hidupLagi)) antreUpsert(sub, id, menang);
          hapusBaris.add((jenis: jenisPenandaHapus, id: '$sub:$id'));
        } else {
          if (r != null) hapusBaris.add((jenis: sub, id: id));
          menang = null;
        }
      } else if (rBerubah && bBerubah && !blobMembukaLagi) {
        final rr = r;
        final bb = b!;
        final capR = _capItem(rr);
        final capB = _capItem(bb);
        // Penutupan sesi dari perangkat lama tetap diimpor
        // walau baris ikut berubah (mis. catatan diedit
        // perangkat baru): yang tertutup tidak boleh kalah
        // oleh yang masih terbuka.
        final blobMenutupSesi = sub == 'sesi' && bb['ditutupPada'] != null && rr['ditutupPada'] == null;
        // Kebalikannya juga (v0.55.0): baris tertutup
        // mengalahkan blob terbuka walau cap blob lebih baru.
        final barisMenutupSesi = sub == 'sesi' && rr['ditutupPada'] != null && bb['ditutupPada'] == null;
        if (barisMenutupSesi) {
          menang = r;
        } else if (blobMenutupSesi || (capB != null && (capR == null || capB.isAfter(capR)))) {
          menang = {...bb, 'diubahPada': capB?.toUtc().toIso8601String() ?? capSekarang};
          antreUpsert(sub, id, menang);
        } else {
          menang = r;
        }
      } else if (sub == 'sesi' && bBerubah && b != null && b['ditutupPada'] == null && sesiTertutupBaris) {
        // Blob terbuka perangkat lama tidak mengalahkan
        // baris sesi yang sudah tertutup (v0.55.0).
        menang = r;
      } else if (bBerubah && !blobMembukaLagi) {
        // Perubahan perangkat lama / migrasi union: impor
        // ke baris. Cap lama dipertahankan bila ada.
        menang = {...b!, 'diubahPada': _capItem(b)?.toUtc().toIso8601String() ?? capSekarang};
        antreUpsert(sub, id, menang);
      } else if (rBerubah) {
        menang = r;
      } else {
        // Tidak ada yang berubah: pemenang keadaan sekarang.
        // Belum punya baris (migrasi pertama) → upsert.
        menang = l ?? r ?? b;
        if (menang != null && r == null) {
          menang = {...menang, 'diubahPada': _capItem(menang)?.toUtc().toIso8601String() ?? capSekarang};
          antreUpsert(sub, id, menang);
        } else if (menang != null && r != null && _capItem(menang) == null && _capItem(r) != null) {
          // Cermin membawa cap baris supaya perangkat lama
          // yang mengunggah ulang tidak terlihat "berubah".
          menang = {...menang, 'diubahPada': r['diubahPada']};
        }
      }
      if (menang != null) pemenang[id] = menang;
    }

    var daftarMenang = [for (final id in urutanId) if (pemenang[id] != null) pemenang[id]!];
    if (sub == 'mutasi') {
      // Terbaru di depan, cap 800 seperti penulis lokal.
      daftarMenang.sort((a, b) => (b['waktu'] as String? ?? '').compareTo(a['waktu'] as String? ?? ''));
      if (daftarMenang.length > 800) {
        for (final lebih in daftarMenang.sublist(800)) {
          final idLebih = lebih['id'] as String;
          if (rw.containsKey(idLebih)) hapusBaris.add((jenis: sub, id: idLebih));
          if (!penanda.containsKey('$sub:$idLebih')) {
            antreUpsert(jenisPenandaHapus, '$sub:$idLebih', {'diubahPada': capSekarang});
          }
        }
        daftarMenang = daftarMenang.sublist(0, 800);
      }
    }
    if (sub == 'loginPerangkat') {
      // Riwayat log dibatasi 200 catatan terbaru; yang
      // masih aktif tidak pernah dipangkas (v0.55.0).
      daftarMenang.sort((a, b) => (b['masukPada'] as String? ?? '').compareTo(a['masukPada'] as String? ?? ''));
      if (daftarMenang.length > 200) {
        final simpan = <Map<String, dynamic>>[];
        for (final c in daftarMenang) {
          if (c['keluarPada'] == null || simpan.length < 200) {
            simpan.add(c);
          } else {
            final idLebih = c['id'] as String;
            if (rw.containsKey(idLebih)) hapusBaris.add((jenis: sub, id: idLebih));
            if (!penanda.containsKey('$sub:$idLebih')) {
              antreUpsert(jenisPenandaHapus, '$sub:$idLebih', {'diubahPada': capSekarang});
            }
          }
        }
        daftarMenang = simpan;
      }
    }
    gabunganJson[sub] = daftarMenang;
    cermin[sub] = daftarMenang;
  }

  // Benda tunggal tetap di blob, aturan kotor yang sama
  // seperti gabungEkstra.
  final serverEkstra = blobServer == null ? DataEkstra() : DataEkstra.fromJson(blobServer);
  final strukMenang = strukKotor ? (lokal.struk ?? serverEkstra.struk) : (serverEkstra.struk ?? lokal.struk);
  final draftMenang = draftKotor ? (lokal.draft ?? serverEkstra.draft) : (serverEkstra.draft ?? lokal.draft);
  if (strukMenang != null) {
    gabunganJson['struk'] = strukMenang.toJson();
    cermin['struk'] = strukMenang.toJson();
  }
  if (draftMenang != null) {
    gabunganJson['draft'] = draftMenang.toJson();
    cermin['draft'] = draftMenang.toJson();
  }

  return HasilGabungBaris(
    gabungan: DataEkstra.fromJson(gabunganJson),
    upsert: upsert,
    hapusBaris: hapusBaris,
    cermin: cermin,
  );
}

class HasilSinkron {
  HasilSinkron({
    required this.menus,
    required this.ingredients,
    required this.branches,
    required this.transactions,
    required this.pengaturanServer,
    required this.ringkasan,
    required this.rincian,
    required this.dikenalBaru,
    this.extras,
    this.txTerhapus = const {},
    this.bahanTerhapus = const {},
    this.menuTerhapus = const {},
    this.pengeluaranTerhapus = const {},
  });
  final List<MenuItem> menus;
  final List<Ingredient> ingredients;
  final List<Branch> branches;
  final List<TxRecord> transactions;
  final Map<String, dynamic>? pengaturanServer;

  /// Data ekstra hasil gabungan (v0.22.0). Null bila tidak
  /// diminta, atau tarikan blob gagal (data lokal dibiarkan).
  final DataEkstra? extras;
  final String ringkasan;

  /// Gabungan penanda hapus transaksi (Reset Penjualan
  /// v0.61.0) dari perangkat ini + pengaturan server +
  /// baris penanda avoera_items. Shell menyimpannya ke
  /// pengaturan lokal; penanda hanya boleh bertambah.
  final Set<String> txTerhapus;

  /// Gabungan penanda hapus bahan (v0.62.0), pola sama
  /// dengan [txTerhapus]. Shell menyimpannya ke pengaturan.
  final Set<String> bahanTerhapus;

  /// Gabungan penanda hapus menu (v0.62.1), pola sama
  /// dengan [bahanTerhapus]. Shell menyimpannya ke
  /// pengaturan.
  final Set<String> menuTerhapus;

  /// Gabungan penanda hapus pengeluaran (v0.62.2), pola
  /// sama dengan [menuTerhapus]. Shell menyimpannya ke
  /// pengaturan.
  final Set<String> pengeluaranTerhapus;

  /// Hasil per tabel (untuk halaman Status Sinkronisasi):
  /// mana yang berhasil terkirim, mana yang gagal + sebabnya.
  final List<StatusTabel> rincian;

  /// Keanggotaan id per tabel SESUDAH gabungan sinkron ini —
  /// perangkat mengingatnya untuk membedakan 'dihapus di sini'
  /// dari 'baru dari perangkat lain' pada sinkron berikutnya.
  final Map<String, Set<String>> dikenalBaru;

  bool get adaGagal => rincian.any((r) => !r.berhasil);
}

/// Nasib satu tabel dalam sekali sinkron.
class StatusTabel {
  StatusTabel({required this.kunci, required this.label, required this.berhasil, required this.jumlah, this.galat});
  final String kunci;
  final String label;
  bool berhasil;
  int jumlah;
  String? galat;

  Map<String, dynamic> toJson() => {'kunci': kunci, 'label': label, 'berhasil': berhasil, 'jumlah': jumlah, 'galat': galat};
  factory StatusTabel.fromJson(Map<String, dynamic> j) => StatusTabel(
        kunci: j['kunci'] as String,
        label: j['label'] as String? ?? '',
        berhasil: j['berhasil'] as bool? ?? false,
        jumlah: (j['jumlah'] as num?)?.toInt() ?? 0,
        galat: j['galat'] as String?,
      );
}

/// Jahitan tes: payload pengaturan yang benar-benar diunggah,
/// untuk membuktikan field khusus perangkat tidak ikut naik.
Map<String, dynamic> pengaturanAmanUntukTes(AppSettings s) => _pengaturanAman(s);

Map<String, dynamic> _pengaturanAman(AppSettings s) {
  final j = s.toJson();
  // Jangan unggah rahasia & data khusus perangkat ini.
  // (pinHash SENGAJA tidak dibuang sejak v0.31.0 — lihat
  // catatan di kepala berkas: hash PIN ikut sinkron agar
  // wizard gabung bisa memeriksa PIN usaha.)
  for (final k in [
    'supabaseUrl',
    'supabaseAnonKey',
    'businessKey',
    'lastSyncLabel',
    'modeTema',
    'warnaTema',
    'branches',
    'activeBranchId',
    'backendBawaanDitanam',
    'businessPhotoPath',
    // businessPhotoUrl SENGAJA ikut sinkron (v0.58.0):
    // alamat logo di awan, bukan berkas lokal. Penanda
    // kotornya khusus perangkat ini.
    'businessPhotoKotor',
    'cloudSyncEnabled',
  ]) {
    j.remove(k);
  }
  return j;
}

/// Jahitan tes untuk Reset Total: bila diisi, dipakai
/// menggantikan penghapusan awan sungguhan (lingkungan tes
/// tidak punya jaringan). Produksi selalu null.
Future<void> Function(AppSettings settings)? jahitanHapusCloud;

/// Hapus SEMUA baris usaha ini di awan (Reset Total, v0.20.0):
/// transaksi, menu, bahan, cabang, dan pengaturan. Melempar
/// error bila ada tabel yang gagal dihapus — pemanggil
/// membatalkan reset lokal, supaya data tidak hilang setengah
/// (awan kosong tapi HP utuh akan mengunggah ulang semuanya).
Future<void> hapusSemuaDataCloud(AppSettings settings) async {
  final kode = settings.businessKey.trim();
  var url = settings.supabaseUrl.trim();
  while (url.endsWith('/')) {
    url = url.substring(0, url.length - 1);
  }
  final client = SupabaseClient(
    url,
    settings.supabaseAnonKey.trim(),
    headers: {'x-business-key': kode},
    authOptions: const AuthClientOptions(autoRefreshToken: false),
  );
  try {
    for (final tabel in ['avoera_transactions', 'avoera_menus', 'avoera_ingredients', 'avoera_branches', 'avoera_settings', 'avoera_items']) {
      await client.from(tabel).delete().eq('business_key', kode);
    }
    // Objek foto usaha ini ikut dihapus (v0.58.0) sebisa
    // mungkin: kegagalan storage TIDAK menghalangi reset —
    // baris datanya sudah bersih, foto yatim tidak tampil
    // di mana pun lagi.
    try {
      final objek = await client.storage.from(bucketFoto).list(path: kode);
      if (objek.isNotEmpty) {
        await client.storage.from(bucketFoto).remove([for (final o in objek) '$kode/${o.name}']);
      }
    } catch (_) {
      // Best-effort — abaikan.
    }
  } finally {
    await client.dispose();
  }
}

/// Sekilas isi awan untuk wizard gabung (v0.31.0, permintaan
/// Adnan): daftar cabang + nama usaha + hash PIN usaha —
/// HANYA membaca, tidak mengubah apa pun. Null = awan tidak
/// terjangkau / belum diatur / gagal dibaca; pemanggil
/// memperlakukannya sebagai "tidak ada data awan".
class InfoAwan {
  const InfoAwan({required this.branches, required this.namaUsaha, required this.pinHash});
  final List<Branch> branches;
  final String namaUsaha;
  final String pinHash;
}

Future<InfoAwan?> intipAwan(AppSettings settings) async {
  final kode = settings.businessKey.trim();
  var url = settings.supabaseUrl.trim();
  while (url.endsWith('/')) {
    url = url.substring(0, url.length - 1);
  }
  if (kode.isEmpty || url.isEmpty || settings.supabaseAnonKey.trim().isEmpty) return null;
  final client = SupabaseClient(
    url,
    settings.supabaseAnonKey.trim(),
    headers: {'x-business-key': kode},
    authOptions: const AuthClientOptions(autoRefreshToken: false),
  );
  // Batas waktu dipasang di tingkat fungsi (pola yang sama
  // dengan batas 25 dtk sinkron di cangkang): batas di tingkat
  // builder Postgrest tidak memutus panggilan yang menggantung.
  try {
    return await _intipAwanKerja(client, kode).timeout(const Duration(seconds: 20));
  } catch (_) {
    return null;
  }
}

/// Isi pekerjaan [intipAwan]; tidak pernah melempar (semua
/// kegagalan = null) supaya sisa pekerjaannya yang tertinggal
/// sesudah batas waktu tidak jadi galat liar.
Future<InfoAwan?> _intipAwanKerja(SupabaseClient client, String kode) async {
  try {
    final barisCabang = await client.from('avoera_branches').select('data').eq('business_key', kode);
    var branches = <Branch>[
      for (final r in barisCabang)
        if (r['data'] is Map) Branch.fromJson((r['data'] as Map).cast<String, dynamic>()),
    ];
    final barisSet = await client.from('avoera_settings').select('data').eq('business_key', kode).eq('id', 'main');
    var nama = '';
    var pin = '';
    if (barisSet.isNotEmpty && barisSet.first['data'] is Map) {
      final d = (barisSet.first['data'] as Map).cast<String, dynamic>();
      nama = d['businessName'] as String? ?? '';
      pin = d['pinHash'] as String? ?? '';
      final terhapus = (d['cabangTerhapus'] as List?)?.map((e) => e.toString()).toSet() ?? const <String>{};
      if (terhapus.isNotEmpty) branches = [for (final b in branches) if (!terhapus.contains(b.id)) b];
    }
    return InfoAwan(branches: branches, namaUsaha: nama, pinHash: pin);
  } catch (_) {
    return null;
  } finally {
    await client.dispose();
  }
}

/// Hasil pemeriksaan Kode Usaha (v0.54.0): apakah usaha
/// dengan kode itu benar ada di awan, plus sekilas isinya
/// untuk layar masuk install pertama.
class InfoKodeUsaha {
  const InfoKodeUsaha({required this.ada, this.namaUsaha = '', this.jumlahCabang = 0});
  final bool ada;
  final String namaUsaha;
  final int jumlahCabang;
}

/// Jahitan tes pemeriksaan kode usaha (pola jahitanHapusCloud):
/// bila diisi, dipakai menggantikan panggilan awan sungguhan.
/// Produksi selalu null.
Future<InfoKodeUsaha> Function(String kode)? jahitanPeriksaKodeUsaha;

/// Periksa apakah Kode Usaha ada di awan (v0.54.0) — HANYA
/// membaca. Usaha dianggap ada bila ada baris pengaturan,
/// cabang, menu, atau baris avoera_items untuk kode itu.
/// Melempar error bila server tidak terjangkau, supaya
/// pemanggil bisa membedakan "kode tidak ditemukan" dari
/// "internet bermasalah" — dua-duanya tidak boleh membuat
/// usaha diam-diam.
Future<InfoKodeUsaha> periksaKodeUsaha({
  required String supabaseUrl,
  required String anonKey,
  required String kode,
}) async {
  var url = supabaseUrl.trim();
  while (url.endsWith('/')) {
    url = url.substring(0, url.length - 1);
  }
  final client = SupabaseClient(
    url,
    anonKey.trim(),
    headers: {'x-business-key': kode},
    authOptions: const AuthClientOptions(autoRefreshToken: false),
  );
  try {
    return await _periksaKodeUsahaKerja(client, kode).timeout(const Duration(seconds: 20));
  } finally {
    await client.dispose();
  }
}

Future<InfoKodeUsaha> _periksaKodeUsahaKerja(SupabaseClient client, String kode) async {
  final barisSet = await client.from('avoera_settings').select('data').eq('business_key', kode).eq('id', 'main');
  var nama = '';
  if (barisSet.isNotEmpty && barisSet.first['data'] is Map) {
    nama = (barisSet.first['data'] as Map)['businessName'] as String? ?? '';
  }
  final barisCabang = await client.from('avoera_branches').select('id').eq('business_key', kode);
  if (barisSet.isNotEmpty || barisCabang.isNotEmpty) {
    return InfoKodeUsaha(ada: true, namaUsaha: nama, jumlahCabang: barisCabang.length);
  }
  final barisMenu = await client.from('avoera_menus').select('id').eq('business_key', kode).limit(1);
  if (barisMenu.isNotEmpty) return InfoKodeUsaha(ada: true, namaUsaha: nama);
  final barisItem = await client.from('avoera_items').select('id').eq('business_key', kode).limit(1);
  return InfoKodeUsaha(ada: barisItem.isNotEmpty, namaUsaha: nama);
}

/// Jahitan tes tarikan catatan login segar (pola
/// jahitanPeriksaKodeUsaha): bila diisi, dipakai
/// menggantikan panggilan awan sungguhan. Produksi null.
Future<List<CatatanLogin>?> Function(AppSettings settings)? jahitanTarikCatatanLogin;

/// Tarik catatan login segar dari awan untuk pemeriksaan
/// SSO saat login (v0.55.0) — HANYA membaca baris
/// 'loginPerangkat', batas waktu singkat supaya layar
/// login tidak menggantung. Null = awan tidak terjangkau /
/// belum diatur / tabel belum ada; pemanggil memakai
/// catatan terakhir yang diketahui perangkat ini (kasir
/// tidak terkunci gara-gara internet mati di awal shift).
Future<List<CatatanLogin>?> tarikCatatanLoginSegar(AppSettings settings) async {
  final jahitan = jahitanTarikCatatanLogin;
  if (jahitan != null) return jahitan(settings);
  final kode = settings.businessKey.trim();
  var url = settings.supabaseUrl.trim();
  while (url.endsWith('/')) {
    url = url.substring(0, url.length - 1);
  }
  if (kode.isEmpty || url.isEmpty || settings.supabaseAnonKey.trim().isEmpty) return null;
  final client = SupabaseClient(
    url,
    settings.supabaseAnonKey.trim(),
    headers: {'x-business-key': kode},
    authOptions: const AuthClientOptions(autoRefreshToken: false),
  );
  try {
    return await _tarikCatatanLoginKerja(client, kode).timeout(const Duration(seconds: 6));
  } catch (_) {
    return null;
  }
}

Future<List<CatatanLogin>?> _tarikCatatanLoginKerja(SupabaseClient client, String kode) async {
  try {
    final rows = await client.from('avoera_items').select('data').eq('business_key', kode).eq('jenis', 'loginPerangkat');
    return [
      for (final r in rows)
        if (r['data'] is Map) CatatanLogin.fromJson((r['data'] as Map).cast<String, dynamic>()),
    ];
  } catch (_) {
    return null;
  } finally {
    await client.dispose();
  }
}

Future<HasilSinkron> sinkronkanSupabase({
  required AppSettings settings,
  required List<MenuItem> menus,
  required List<Ingredient> ingredients,
  required List<Branch> branches,
  required List<TxRecord> transactions,
  bool perbaruiSemua = false,

  /// Tarik-dulu (v0.54.0): gabung usaha dari perangkat baru.
  /// TIDAK ADA unggahan apa pun — data lokal perangkat baru
  /// (contoh/kosong) tidak boleh menimpa awan sebelum
  /// muatan awal selesai ditarik. Unggahan baru jalan pada
  /// sinkron normal berikutnya sesudah data awan mendarat.
  bool tarikDulu = false,
  Map<String, Set<String>> dikenal = const {},
  DataEkstra? extras,
  bool strukKotor = false,
  bool draftKotor = false,
  Map<String, Set<String>> ekstraKotor = const {},
  DataEkstra? ekstraSnapshot,
}) async {
  final kode = settings.businessKey.trim();
  // Jaring pengaman kedua (selain pembersihan saat disimpan):
  // URL dibersihkan dari spasi & garis miring ujung, kunci dari spasi.
  var url = settings.supabaseUrl.trim();
  while (url.endsWith('/')) {
    url = url.substring(0, url.length - 1);
  }
  final client = SupabaseClient(
    url,
    settings.supabaseAnonKey.trim(),
    headers: {'x-business-key': kode},
    // Aplikasi ini TIDAK memakai login Supabase (kunci anon saja),
    // jadi matikan auto-refresh auth: menyalakannya membuat timer
    // berkala yang tidak pernah berhenti (bocor + mengganggu tes).
    authOptions: const AuthClientOptions(autoRefreshToken: false),
  );

  try {
    return await _kerjakanSinkron(
      client,
      kode: kode,
      settings: settings,
      menus: menus,
      ingredients: ingredients,
      branches: branches,
      transactions: transactions,
      perbaruiSemua: perbaruiSemua,
      tarikDulu: tarikDulu,
      dikenal: dikenal,
      extras: extras,
      strukKotor: strukKotor,
      draftKotor: draftKotor,
      ekstraKotor: ekstraKotor,
      ekstraSnapshot: ekstraSnapshot,
    );
  } finally {
    // WAJIB dibuang: SupabaseClient menyalakan timer auto-refresh
    // auth di konstruktornya — tanpa dispose, timer itu hidup
    // selamanya (bocor di produksi, menggagalkan tes widget).
    await client.dispose();
  }
}

Future<HasilSinkron> _kerjakanSinkron(
  SupabaseClient client, {
  required String kode,
  required AppSettings settings,
  required List<MenuItem> menus,
  required List<Ingredient> ingredients,
  required List<Branch> branches,
  required List<TxRecord> transactions,
  bool perbaruiSemua = false,
  bool tarikDulu = false,
  Map<String, Set<String>> dikenal = const {},
  DataEkstra? extras,
  bool strukKotor = false,
  bool draftKotor = false,
  Map<String, Set<String>> ekstraKotor = const {},
  DataEkstra? ekstraSnapshot,
}) async {
  final sekarang = DateTime.now().toUtc().toIso8601String();
  final rincian = <String, StatusTabel>{};

  void catat(String kunci, String label, bool ok, int jumlah, [Object? e]) {
    rincian[kunci] = StatusTabel(
      kunci: kunci,
      label: label,
      berhasil: ok,
      jumlah: jumlah,
      galat: e == null ? null : ringkasErrorSinkron(e),
    );
  }

  Map<String, dynamic> barisData(String id, Map<String, dynamic> data) => {
        'business_key': kode,
        'id': id,
        'data': data,
        'updated_at': sekarang,
      };

  // ---------- PENANDA HAPUS TRANSAKSI (Reset Penjualan
  // v0.61.0): ditarik SEBELUM unggah apa pun. Tanpa ini,
  // perangkat yang masih memegang salinan transaksi yang
  // sudah direset perangkat lain akan mengunggahnya balik
  // pada sinkron ini juga (transaksi diunggah utuh tiap
  // sinkron) dan resetnya bangkit lagi. Penanda digabung
  // dari tiga sumber: pengaturan lokal, pengaturan server,
  // dan baris penanda avoera_items (yang terakhir tahan
  // terhadap unggahan pengaturan perangkat versi lama yang
  // belum mengenal field txTerhapus).
  Map<String, dynamic>? pengaturanServer;
  var pengaturanTarikGagal = false;
  try {
    final rows = await client.from('avoera_settings').select('data').eq('business_key', kode).eq('id', 'main');
    pengaturanServer = rows.isEmpty ? null : (rows.first['data'] as Map).cast<String, dynamic>();
  } catch (_) {
    pengaturanTarikGagal = true;
  }
  final penandaTxServer = <String>{};
  final penandaBahanServer = <String>{};
  final waktuHapusBahan = <String, DateTime>{};
  final penandaMenuServer = <String>{};
  final waktuHapusMenu = <String, DateTime>{};
  final penandaPengeluaranServer = <String>{};
  try {
    final rows = await client.from('avoera_items').select('id,data,updated_at').eq('business_key', kode).eq('jenis', jenisPenandaHapus);
    for (final r in rows) {
      final id = r['id'] as String? ?? '';
      if (id.startsWith(awalanPenandaTx)) penandaTxServer.add(id.substring(awalanPenandaTx.length));
      if (id.startsWith(awalanPenandaBahan)) {
        final idBahan = id.substring(awalanPenandaBahan.length);
        penandaBahanServer.add(idBahan);
        final dataPenanda = (r['data'] as Map?)?.cast<String, dynamic>();
        final waktu = DateTime.tryParse('${dataPenanda?['diubahPada'] ?? r['updated_at'] ?? ''}');
        if (waktu != null) waktuHapusBahan[idBahan] = waktu;
      }
      if (id.startsWith('expenses:')) penandaPengeluaranServer.add(id.substring('expenses:'.length));
      if (id.startsWith(awalanPenandaMenu)) {
        final idMenu = id.substring(awalanPenandaMenu.length);
        penandaMenuServer.add(idMenu);
        final dataPenanda = (r['data'] as Map?)?.cast<String, dynamic>();
        final waktu = DateTime.tryParse('${dataPenanda?['diubahPada'] ?? r['updated_at'] ?? ''}');
        if (waktu != null) waktuHapusMenu[idMenu] = waktu;
      }
    }
  } catch (_) {
    // Tabel baris tidak terjangkau: penanda pengaturan tetap
    // bekerja; baris penanda menyusul sinkron berikutnya.
  }
  final txTerhapusSet = <String>{
    ...settings.txTerhapus,
    ...((pengaturanServer?['txTerhapus'] as List?)?.map((e) => e.toString()) ?? const <String>[]),
    ...penandaTxServer,
  };
  // Penanda hapus bahan (v0.62.0): gabungan pengaturan
  // lokal + server + baris penanda + bahan yang pernah
  // dikenal perangkat ini tapi sudah tidak ada di lokal
  // (dihapus di sini). Bahan berpenanda tidak diunggah,
  // dibuang dari gabungan, barisnya dihapus, penandanya
  // dipasang — hapus bahan menyebar dan tidak bangkit.
  final bahanTerhapusSet = <String>{
    ...settings.bahanTerhapus,
    ...((pengaturanServer?['bahanTerhapus'] as List?)?.map((e) => e.toString()) ?? const <String>[]),
    ...penandaBahanServer,
    if (!tarikDulu)
      ...(dikenal['ingredients'] ?? const <String>{}).difference({for (final i in ingredients) i.id}),
  };
  // Penanda hapus menu (v0.62.1): pola yang sama —
  // pengaturan lokal + server + baris penanda + menu yang
  // pernah dikenal perangkat ini tapi sudah tidak ada di
  // lokal (dihapus di sini, termasuk Hapus Semua Menu).
  final menuTerhapusSet = <String>{
    ...settings.menuTerhapus,
    ...((pengaturanServer?['menuTerhapus'] as List?)?.map((e) => e.toString()) ?? const <String>[]),
    ...penandaMenuServer,
    if (!tarikDulu) ...(dikenal['menus'] ?? const <String>{}).difference({for (final m in menus) m.id}),
  };
  // Penanda hapus pengeluaran (v0.62.2): pengaturan
  // lokal + server + baris penanda expenses:<id>.
  // Pengeluaran berpenanda disaring dari gabungan,
  // barisnya dihapus, penandanya dipasang — hapus
  // pengeluaran nempel walau perangkat lama mengunggah
  // ulang salinannya (laporan klien 23 Des).
  final pengeluaranTerhapusSet = <String>{
    ...settings.pengeluaranTerhapus,
    ...((pengaturanServer?['pengeluaranTerhapus'] as List?)?.map((e) => e.toString()) ?? const <String>[]),
    ...penandaPengeluaranServer,
  };
  if (!tarikDulu && txTerhapusSet.isNotEmpty) {
    try {
      // Baris transaksi berpenanda dihapus dari awan dan
      // penanda yang belum ada barisnya dipasang, supaya
      // penghapusan menyebar dan tidak bangkit lagi.
      final daftar = txTerhapusSet.toList();
      for (var i = 0; i < daftar.length; i += 200) {
        final potong = daftar.sublist(i, i + 200 > daftar.length ? daftar.length : i + 200);
        await client.from('avoera_transactions').delete().eq('business_key', kode).inFilter('uuid', potong);
      }
      final belumAdaPenanda = txTerhapusSet.difference(penandaTxServer).toList();
      if (belumAdaPenanda.isNotEmpty) {
        await client.from('avoera_items').upsert([
          for (final u in belumAdaPenanda)
            {
              'business_key': kode,
              'jenis': jenisPenandaHapus,
              'id': '$awalanPenandaTx$u',
              'data': {'diubahPada': sekarang},
              'updated_at': sekarang,
            },
        ]);
      }
    } catch (e) {
      // Diamkan — penanda lokal tetap menyaring gabungan
      // perangkat ini dan dicoba lagi sinkron berikutnya.
      // ignore: avoid_print
      print('Bersihkan transaksi terhapus gagal: $e');
    }
  }

  // Menu TIDAK dibersihkan generik lagi (v0.62.1): baris
  // menu berpenanda dihapus + penandanya dipasang sesudah
  // gabungan anti-timpa, di bawah — sama seperti bahan.
  final dikenalCabang = dikenal['branches'] ?? const <String>{};
  if (!tarikDulu && settings.cabangTerhapus.isNotEmpty && dikenalCabang.isNotEmpty) {
    try {
      final rows = await client.from('avoera_branches').select('id').eq('business_key', kode);
      final idServer = {for (final r in rows) r['id'] as String};
      final target = idServer.intersection(settings.cabangTerhapus.toSet()).intersection(dikenalCabang).toList();
      if (target.isNotEmpty) {
        await client.from('avoera_branches').delete().eq('business_key', kode).inFilter('id', target);
      }
    } catch (e) {
      // Diamkan — dicoba lagi pada sinkron berikutnya.
      // ignore: avoid_print
      print('Bersihkan cabang terhapus gagal: $e');
    }
  }

  // ---------- UNGGAH (per tabel dijaga sendiri-sendiri: satu
  // tabel gagal tidak membatalkan tabel lain, dan kegagalannya
  // tercatat untuk halaman Status Sinkronisasi) ----------
  Future<void> unggah(String kunci, String label, String tabel, List<Map<String, dynamic>> baris, {bool walauKosong = false}) async {
    if (tarikDulu) {
      // Anti-timpa (v0.54.0): tidak ada unggahan pada
      // sinkron tarik-dulu, termasuk baris pengaturan —
      // pengaturan bawaan perangkat baru tidak boleh
      // menimpa pengaturan usaha di awan.
      catat(kunci, label, true, 0);
      return;
    }
    if (baris.isEmpty && !walauKosong) {
      catat(kunci, label, true, 0);
      return;
    }
    try {
      await client.from(tabel).upsert(baris);
      catat(kunci, label, true, baris.length);
    } catch (e) {
      catat(kunci, label, false, 0, e);
    }
  }

  List<Map<String, dynamic>> barisTx(List<TxRecord> txs) => [
        for (final t in txs)
          {
            'business_key': kode,
            'uuid': t.uuid.isEmpty ? t.id : t.uuid,
            'at': t.at.toUtc().toIso8601String(),
            'data': t.toJson(),
            'updated_at': sekarang,
          },
      ];

  // Cabang & menu SENGAJA tidak diunggah utuh di sini
  // (v0.62.1): ditarik + digabung per item dulu (cap
  // diubahPada / kekayaan isi), hasil gabungannya yang
  // diunggah. Mengunggah salinan lokal lebih dulu adalah
  // akar insiden 22–23 Des — perangkat basi menimpa menu
  // bagus di awan sebelum sempat menariknya.
  // Bahan SENGAJA tidak diunggah utuh di sini (v0.62.0):
  // stoknya digabung per delta mutasi sesudah mutasi
  // hasil gabungan diketahui, lalu hasil gabungannya yang
  // diunggah. Mengunggah nilai mutlak lokal lebih dulu
  // menimpa stok perangkat lain — akar barang masuk hilang.
  await unggah('transactions', 'Transaksi', 'avoera_transactions', barisTx([for (final t in transactions) if (!txTerhapusSet.contains(kunciTx(t))) t]));
  // Pengaturan yang diunggah = hasil GABUNGAN per bagian
  // lokal+server (v0.62.1), membawa union penanda hapus.
  // Tarik pengaturan gagal → TIDAK ada unggahan buta yang
  // bisa menimpa profil usaha awan; dicoba lagi sinkron
  // berikutnya.
  final pengaturanLokalAman = _pengaturanAman(settings)
    ..['txTerhapus'] = txTerhapusSet.toList()
    ..['bahanTerhapus'] = bahanTerhapusSet.toList()
    ..['menuTerhapus'] = menuTerhapusSet.toList()
    ..['pengeluaranTerhapus'] = pengeluaranTerhapusSet.toList();
  final pengaturanGabung = pengaturanTarikGagal ? null : gabungPengaturan(lokal: pengaturanLokalAman, server: pengaturanServer);
  if (pengaturanGabung != null) {
    pengaturanGabung['txTerhapus'] = txTerhapusSet.toList();
    pengaturanGabung['bahanTerhapus'] = bahanTerhapusSet.toList();
    pengaturanGabung['menuTerhapus'] = menuTerhapusSet.toList();
    pengaturanGabung['pengeluaranTerhapus'] = pengeluaranTerhapusSet.toList();
    await unggah('settings', 'Pengaturan', 'avoera_settings', [barisData('main', pengaturanGabung)], walauKosong: true);
  } else if (!tarikDulu) {
    catat('settings', 'Pengaturan', false, 0, 'tarik pengaturan gagal');
  } else {
    catat('settings', 'Pengaturan', true, 0);
  }

  // ---------- TARIK & GABUNG (per tabel juga dijaga: tarik yang
  // gagal memakai data lokal apa adanya) ----------
  Future<List<Map<String, dynamic>>?> ambil(String kunci, String tabel, {String? idSaja}) async {
    try {
      var tanya = client.from(tabel).select('data').eq('business_key', kode);
      final rows = idSaja == null ? await tanya : await tanya.eq('id', idSaja);
      return [for (final r in rows) (r['data'] as Map).cast<String, dynamic>()];
    } catch (e) {
      final lama = rincian[kunci];
      if (lama != null && lama.berhasil) {
        lama.berhasil = false;
        lama.galat = ringkasErrorSinkron(e);
      }
      return null;
    }
  }

  final menuJson = await ambil('menus', 'avoera_menus');
  final List<MenuItem> menuGabung;
  if (menuJson == null) {
    // Tarik gagal: data lokal dibiarkan (tersaring
    // penanda), TIDAK ada unggahan buta yang bisa menimpa
    // menu perangkat lain.
    menuGabung = [for (final m in menus) if (!menuTerhapusSet.contains(m.id)) m];
    if (!rincian.containsKey('menus')) catat('menus', 'Menu', false, 0, 'tarik menu gagal');
  } else {
    menuGabung = gabungMenu(
      lokal: menus,
      server: [for (final j in menuJson) MenuItem.fromJson(j)],
      terhapus: menuTerhapusSet,
      waktuHapus: waktuHapusMenu,
    );
    // Menu yang hidup lagi sesudah dihapus (cap lebih baru
    // dari penanda) keluar dari daftar terhapus.
    final hidupLagi = menuGabung.map((m) => m.id).toSet().intersection(menuTerhapusSet);
    if (hidupLagi.isNotEmpty) {
      menuTerhapusSet.removeAll(hidupLagi);
      try {
        await client
            .from('avoera_items')
            .delete()
            .eq('business_key', kode)
            .eq('jenis', jenisPenandaHapus)
            .inFilter('id', [for (final u in hidupLagi) '$awalanPenandaMenu$u']);
      } catch (_) {
        // Penanda basi dibersihkan sinkron berikutnya; cap
        // menu yang lebih baru tetap memenangkannya.
      }
    }
    await unggah('menus', 'Menu', 'avoera_menus', [for (final m in menuGabung) barisData(m.id, m.toJson())]);
    if (!tarikDulu && menuTerhapusSet.isNotEmpty) {
      try {
        final daftar = menuTerhapusSet.toList();
        for (var i = 0; i < daftar.length; i += 200) {
          final potong = daftar.sublist(i, i + 200 > daftar.length ? daftar.length : i + 200);
          await client.from('avoera_menus').delete().eq('business_key', kode).inFilter('id', potong);
        }
        final belumAdaPenanda = menuTerhapusSet.difference(penandaMenuServer).toList();
        if (belumAdaPenanda.isNotEmpty) {
          await client.from('avoera_items').upsert([
            for (final u in belumAdaPenanda)
              {
                'business_key': kode,
                'jenis': jenisPenandaHapus,
                'id': '$awalanPenandaMenu$u',
                'data': {'diubahPada': sekarang},
                'updated_at': sekarang,
              },
          ]);
        }
      } catch (e) {
        // Diamkan — penanda lokal tetap menyaring gabungan
        // perangkat ini dan dicoba lagi sinkron berikutnya.
        // ignore: avoid_print
        print('Bersihkan menu terhapus gagal: $e');
      }
    }
  }
  // Bahan digabung sesudah data ekstra (mutasi) di bawah.
  // Baris pengaturan WAJIB disaring id 'main': sejak v0.22.0
  // tabel yang sama juga menyimpan baris blob 'extras', dan
  // mengambil baris pertama tanpa saringan bisa tertukar.
  // Ditarik SEBELUM gabungan cabang karena penanda cabang
  // terhapus (v0.24.0) ikut menentukan hasil gabungan.
  // Baris pengaturan sudah ditarik di awal (penanda hapus
  // transaksi harus diketahui sebelum unggah).
  final cabangJson = await ambil('branches', 'avoera_branches');
  final List<Branch> cabangGabung;
  if (cabangJson == null) {
    cabangGabung = branches;
    if (!rincian.containsKey('branches')) catat('branches', 'Cabang', false, 0, 'tarik cabang gagal');
  } else {
    cabangGabung = gabungCabang(lokal: branches, server: [for (final j in cabangJson) Branch.fromJson(j)]);
    await unggah('branches', 'Cabang', 'avoera_branches', [for (final b in cabangGabung) barisData(b.id, b.toJson())]);
  }
  final txJson = await ambil('transactions', 'avoera_transactions');
  final txGabung = txJson == null
      ? [for (final t in transactions) if (!txTerhapusSet.contains(kunciTx(t))) t]
      : gabungTransaksi(transactions, [for (final j in txJson) TxRecord.fromJson(j)], txTerhapusSet);

  // Penanda cabang terhapus = gabungan penanda lokal + server
  // (penanda hanya boleh bertambah). Cabang berpenanda disaring
  // keluar dari hasil gabungan di semua perangkat.
  final terhapusSet = <String>{
    ...settings.cabangTerhapus,
    ...((pengaturanServer?['cabangTerhapus'] as List?)?.map((e) => e.toString()) ?? const <String>[]),
  };
  final cabangTersaring = [for (final b in cabangGabung) if (!terhapusSet.contains(b.id)) b];
  // Cabang yatim: transaksi hasil gabungan yang cabangnya tidak ada
  // di daftar cabang → cabangnya dibuatkan lagi dengan id yang sama,
  // supaya transaksi itu nyambung dan cabangnya bisa dipakai lagi.
  // Cabang berpenanda hapus TIDAK dipulihkan.
  final cabangFinal = pulihkanCabangYatim(cabangTersaring, txGabung, terhapus: terhapusSet);

  // ---------- DATA LAINNYA: promo, pengeluaran, hutang,
  // mutasi, sesi, dapur, pemasukan, akun kasir, desain
  // struk & draf keranjang. Sejak v0.53.0 sublist-nya
  // disimpan sebagai BARIS SENDIRI-SENDIRI di avoera_items
  // (lihat gabungBarisEkstra): tarik blob + tarik baris,
  // gabung per item, upsert hanya yang berubah, lalu blob
  // ditulis ulang sebagai CERMIN untuk perangkat versi
  // lama. Tabel baris tidak terjangkau (belum dibuat /
  // galat) → jatuh ke perilaku blob lama persis
  // (gabungEkstra + unggah blob), penjualan tidak pernah
  // terblokir dan sinkron berikutnya mencoba lagi.
  // Tarikan blob gagal = bagian ini gagal dan data lokal
  // dibiarkan (tidak ada unggahan buta), seperti dulu.
  DataEkstra? ekstraGabung;
  final ekstraDikenal = <String, Set<String>>{};
  if (extras != null) {
    try {
      final rows = await client.from('avoera_settings').select('data').eq('business_key', kode).eq('id', 'extras');
      final serverJson = rows.isEmpty ? null : (rows.first['data'] as Map).cast<String, dynamic>();

      List<Map<String, dynamic>>? barisServer;
      try {
        final rowsBaris = await client.from('avoera_items').select('jenis,id,data').eq('business_key', kode);
        barisServer = [for (final r in rowsBaris) r.cast<String, dynamic>()];
      } catch (_) {
        barisServer = null; // tabel belum ada / galat → blob lama
      }

      if (barisServer == null) {
        final server = serverJson == null ? DataEkstra() : DataEkstra.fromJson(serverJson);
        final gab = gabungEkstra(lokal: extras, server: server, dikenal: dikenal, strukKotor: strukKotor, draftKotor: draftKotor, kotor: ekstraKotor, pengeluaranTerhapus: pengeluaranTerhapusSet);
        ekstraGabung = gab;
        try {
          // Tarik-dulu: blob tidak ditulis ulang (anti-timpa).
          if (!tarikDulu) {
            await client.from('avoera_settings').upsert([barisData('extras', gab.toJson())]);
          }
          catat('extras', 'Data Lainnya', true, gab.jumlah);
          ekstraDikenal.addAll(dikenalEkstra(gab));
        } catch (e) {
          catat('extras', 'Data Lainnya', false, 0, e);
        }
      } else {
        final hasilBaris = gabungBarisEkstra(
          lokal: extras,
          snapshot: ekstraSnapshot ?? DataEkstra(),
          dikenal: dikenal,
          kotor: ekstraKotor,
          barisServer: barisServer,
          blobServer: serverJson,
          strukKotor: strukKotor,
          draftKotor: draftKotor,
          sekarang: DateTime.now(),
        );
        ekstraGabung = hasilBaris.gabungan;
        try {
          // Tarik-dulu (v0.54.0): hasil gabungan hanya
          // diterapkan lokal; upsert/hapus baris + cermin
          // blob menunggu sinkron normal berikutnya, sesudah
          // data awan benar-benar mendarat di perangkat ini.
          if (tarikDulu) {
            catat('extras', 'Data Lainnya', true, hasilBaris.gabungan.jumlah);
            ekstraDikenal.addAll(dikenalEkstra(hasilBaris.gabungan));
          } else {
          if (hasilBaris.upsert.isNotEmpty) {
            await client.from('avoera_items').upsert([
              for (final u in hasilBaris.upsert) {'business_key': kode, ...u},
            ]);
          }
          final hapusPerJenis = <String, List<String>>{};
          for (final h in hasilBaris.hapusBaris) {
            (hapusPerJenis[h.jenis] ??= []).add(h.id);
          }
          for (final e in hapusPerJenis.entries) {
            await client.from('avoera_items').delete().eq('business_key', kode).eq('jenis', e.key).inFilter('id', e.value);
          }
          // Cermin blob untuk perangkat versi lama.
          await client.from('avoera_settings').upsert([barisData('extras', hasilBaris.cermin)]);
          catat('extras', 'Data Lainnya', true, hasilBaris.gabungan.jumlah);
          ekstraDikenal.addAll(dikenalEkstra(hasilBaris.gabungan));
          }
        } catch (e) {
          // Gabungan tetap diterapkan lokal; potret shell
          // hanya diperbarui bila bagian ini berhasil, jadi
          // item kotor tetap kotor dan dicoba lagi sinkron
          // berikutnya.
          catat('extras', 'Data Lainnya', false, 0, e);
        }
      }
    } catch (e) {
      catat('extras', 'Data Lainnya', false, 0, e);
    }
  }

  // Pengeluaran berpenanda hapus (v0.62.2) disaring dari
  // hasil gabungan apa pun jalurnya (baris/blob), baris
  // awannya dihapus, dan penanda yang belum ada barisnya
  // dipasang supaya penghapusan menyebar. Pengeluaran
  // yang ditambah lagi di perangkat ini sudah dicabut
  // penandanya oleh shell saat ditambah/diedit.
  if (ekstraGabung != null && pengeluaranTerhapusSet.isNotEmpty) {
    final g = ekstraGabung;
    if (g.expenses.any((e) => pengeluaranTerhapusSet.contains(e.id))) {
      ekstraGabung = DataEkstra(
        promos: g.promos,
        expenses: [for (final e in g.expenses) if (!pengeluaranTerhapusSet.contains(e.id)) e],
        hutang: g.hutang,
        mutasi: g.mutasi,
        sesi: g.sesi,
        dapur: g.dapur,
        pemasukan: g.pemasukan,
        kasir: g.kasir,
        loginPerangkat: g.loginPerangkat,
        struk: g.struk,
        draft: g.draft,
      );
      ekstraDikenal['x:expenses'] = {for (final e in ekstraGabung.expenses) e.id};
    }
    if (!tarikDulu) {
      try {
        final daftar = pengeluaranTerhapusSet.toList();
        for (var i = 0; i < daftar.length; i += 200) {
          final potong = daftar.sublist(i, i + 200 > daftar.length ? daftar.length : i + 200);
          await client.from('avoera_items').delete().eq('business_key', kode).eq('jenis', 'expenses').inFilter('id', potong);
        }
        final belumAdaPenanda = pengeluaranTerhapusSet.difference(penandaPengeluaranServer).toList();
        if (belumAdaPenanda.isNotEmpty) {
          await client.from('avoera_items').upsert([
            for (final u in belumAdaPenanda)
              {
                'business_key': kode,
                'jenis': jenisPenandaHapus,
                'id': 'expenses:$u',
                'data': {'diubahPada': sekarang},
                'updated_at': sekarang,
              },
          ]);
        }
      } catch (e) {
        // Diamkan — penanda lokal tetap menyaring gabungan
        // perangkat ini dan dicoba lagi sinkron berikutnya.
        // ignore: avoid_print
        print('Bersihkan pengeluaran terhapus gagal: $e');
      }
    }
  }

  // ---------- BAHAN: tarik + gabung delta mutasi + unggah
  // hasil gabungan (v0.62.0). Mutasi hasil gabungan ekstra
  // adalah buku besarnya; bila ekstra gagal ditarik, mutasi
  // lokal dipakai apa adanya dan delta server yang belum
  // dikenal menyusul sinkron berikutnya.
  final bahanJson = await ambil('ingredients', 'avoera_ingredients');
  final mutasiGabung = ekstraGabung?.mutasi ?? extras?.mutasi ?? const <MutasiStok>[];
  final List<Ingredient> bahanGabung;
  if (bahanJson == null) {
    // Tarik gagal: data lokal dibiarkan (tersaring
    // penanda), TIDAK ada unggahan buta yang bisa menimpa
    // stok perangkat lain.
    bahanGabung = [for (final i in ingredients) if (!bahanTerhapusSet.contains(i.id)) i];
    if (!rincian.containsKey('ingredients')) catat('ingredients', 'Bahan', false, 0, 'tarik bahan gagal');
  } else {
    bahanGabung = gabungBahan(
      lokal: ingredients,
      server: [for (final j in bahanJson) Ingredient.fromJson(j)],
      mutasi: mutasiGabung,
      terhapus: bahanTerhapusSet,
      waktuHapus: waktuHapusBahan,
    );
    // Bahan yang hidup lagi sesudah dihapus (cap lebih baru
    // dari penanda) keluar dari daftar terhapus: barisnya
    // jangan dihapus lagi dan penandanya dibersihkan.
    final hidupLagi = bahanGabung.map((i) => i.id).toSet().intersection(bahanTerhapusSet);
    if (hidupLagi.isNotEmpty) {
      bahanTerhapusSet.removeAll(hidupLagi);
      try {
        await client
            .from('avoera_items')
            .delete()
            .eq('business_key', kode)
            .eq('jenis', jenisPenandaHapus)
            .inFilter('id', [for (final u in hidupLagi) '$awalanPenandaBahan$u']);
      } catch (_) {
        // Penanda basi dibersihkan sinkron berikutnya; cap
        // bahan yang lebih baru tetap memenangkannya.
      }
    }
    await unggah('ingredients', 'Bahan', 'avoera_ingredients', [for (final i in bahanGabung) barisData(i.id, i.toJson())]);
    if (!tarikDulu && bahanTerhapusSet.isNotEmpty) {
      try {
        final daftar = bahanTerhapusSet.toList();
        for (var i = 0; i < daftar.length; i += 200) {
          final potong = daftar.sublist(i, i + 200 > daftar.length ? daftar.length : i + 200);
          await client.from('avoera_ingredients').delete().eq('business_key', kode).inFilter('id', potong);
        }
        final belumAdaPenanda = bahanTerhapusSet.difference(penandaBahanServer).toList();
        if (belumAdaPenanda.isNotEmpty) {
          await client.from('avoera_items').upsert([
            for (final u in belumAdaPenanda)
              {
                'business_key': kode,
                'jenis': jenisPenandaHapus,
                'id': '$awalanPenandaBahan$u',
                'data': {'diubahPada': sekarang},
                'updated_at': sekarang,
              },
          ]);
        }
      } catch (e) {
        // Diamkan — penanda lokal tetap menyaring gabungan
        // perangkat ini dan dicoba lagi sinkron berikutnya.
        // ignore: avoid_print
        print('Bersihkan bahan terhapus gagal: $e');
      }
    }
  }

  // ---------- PERBARUI SEMUA: hasil gabungan diunggah sekali
  // lagi, supaya server persis mencerminkan keadaan gabungan
  // terakhir (permintaan Adnan: tombol 'Perbarui Semua Data').
  if (perbaruiSemua) {
    await unggah('branches', 'Cabang', 'avoera_branches', [for (final b in cabangFinal) barisData(b.id, b.toJson())]);
    await unggah('menus', 'Menu', 'avoera_menus', [for (final m in menuGabung) barisData(m.id, m.toJson())]);
    await unggah('ingredients', 'Bahan', 'avoera_ingredients', [for (final i in bahanGabung) barisData(i.id, i.toJson())]);
    await unggah('transactions', 'Transaksi', 'avoera_transactions', barisTx(txGabung));
  }

  // Keanggotaan baru = id hasil gabungan per tabel.
  final dikenalBaru = <String, Set<String>>{
    'menus': {for (final m in menuGabung) m.id},
    'ingredients': {for (final i in bahanGabung) i.id},
    'branches': {for (final b in cabangFinal) b.id},
    ...ekstraDikenal,
  };

  final daftar = rincian.values.toList();
  final gagal = daftar.where((r) => !r.berhasil).length;
  return HasilSinkron(
    menus: menuGabung,
    ingredients: bahanGabung,
    branches: cabangFinal,
    transactions: txGabung,
    // Shell menerapkan hasil GABUNGAN pengaturan
    // (v0.62.1), bukan salinan server mentah — bagian yang
    // dimenangkan edit lokal tidak revert di perangkat ini.
    pengaturanServer: pengaturanGabung ?? pengaturanServer,
    extras: ekstraGabung,
    txTerhapus: txTerhapusSet,
    bahanTerhapus: bahanTerhapusSet,
    menuTerhapus: menuTerhapusSet,
    pengeluaranTerhapus: pengeluaranTerhapusSet,
    rincian: daftar,
    dikenalBaru: dikenalBaru,
    ringkasan: gagal == 0
        ? 'Sinkron selesai: ${menuGabung.length} menu, ${bahanGabung.length} bahan, ${cabangFinal.length} cabang, ${txGabung.length} transaksi${extras != null ? ', ${ekstraGabung?.jumlah ?? 0} data lainnya' : ''}.'
        : 'Sinkron belum tuntas: $gagal dari ${daftar.length} bagian gagal — rincian di Status Sinkronisasi.',
  );
}
