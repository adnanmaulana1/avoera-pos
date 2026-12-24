import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import 'data.dart';
import 'foto_sinkron.dart';
import 'update.dart';
import 'backend_bawaan.dart';
import 'store.dart';
import 'sync.dart';
import 'theme.dart';
import 'widgets.dart';
import 'screens/beranda_screen.dart';
import 'screens/kasir_screen.dart';
import 'screens/produk_screen.dart';
import 'screens/riwayat_screen.dart';
import 'screens/notifikasi_screen.dart';
import 'screens/laporan_detail_screens.dart';
import 'screens/onboarding_screen.dart';
import 'screens/dapur_screen.dart';
import 'screens/laporan_penjualan_detail_screen.dart';
import 'screens/laporan_screen.dart';
import 'screens/stok_screen.dart';
import 'screens/opname_screen.dart';
import 'screens/pengaturan_screen.dart';
import 'screens/reset_penjualan_screen.dart';
import 'screens/reset_stok_screen.dart';
import 'screens/warna_tema_screen.dart';
import 'screens/resep_screen.dart';
import 'screens/kelola_menu_screen.dart';
import 'screens/kelola_stok_screen.dart';
import 'screens/pin_screen.dart';
import 'screens/branch_wizard_screen.dart';
import 'screens/profil_usaha_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/status_sinkron_screen.dart';
import 'screens/laba_rugi_screen.dart';
import 'screens/gudang_screen.dart';
import 'screens/neraca_screen.dart';
import 'screens/arus_kas_screen.dart';
import 'screens/kas_screen.dart';
import 'screens/cabang_screen.dart';
import 'screens/arus_stok_screen.dart';
import 'screens/persediaan_screen.dart';
import 'screens/pembelian_screen.dart';
import 'screens/hutang_screen.dart';
import 'screens/promo_screen.dart';
import 'screens/margin_tipis_screen.dart';
import 'screens/hpp_margin_screen.dart';
import 'screens/pengunjung_screen.dart';
import 'screens/sesi_kasir_screen.dart';
import 'screens/login_kasir_screen.dart';
import 'screens/perangkat_log_screen.dart';
import 'screens/kelola_kasir_screen.dart';
import 'masuk_awal.dart';
import 'screens/masuk_awal_screen.dart';
import 'screens/struk_screen.dart';
import 'screens/desain_struk_screen.dart';
import 'screens/detail_transaksi_screen.dart' show showPinOwnerDialog;
import 'screens/printer_screen.dart';
import 'struk.dart';
import 'printer.dart';
import 'package:avoera_pos/ikon.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Pengaman halaman gagal tampil (v0.55.0, video uji
  // 19 Des: halaman Produk kosong putih tanpa pesan):
  // bila satu halaman gagal digambar, pengguna melihat
  // pesan jelas + jalan keluar, bukan layar kosong yang
  // dikira aplikasi macet. Sebab aslinya tetap tercatat
  // di log untuk dibedah.
  ErrorWidget.builder = (details) {
    debugPrint('Halaman gagal tampil: ${details.exception}');
    return Material(
      color: AppColors.bg,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Ikon.warning_amber_outlined, size: 40, color: AppColors.warning),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Halaman ini gagal tampil.',
                textAlign: TextAlign.center,
                style: AppText.subtitle.copyWith(color: AppColors.ink),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Data aman, tidak ada yang hilang. Pindah ke halaman lain, atau tutup lalu buka lagi aplikasinya. Bila terus terjadi, kabari pemilik.',
                textAlign: TextAlign.center,
                style: AppText.small.copyWith(color: AppColors.muted),
              ),
            ],
          ),
        ),
      ),
    );
  };
  // Layar penuh dari ujung ke ujung, TAPI status bar & tombol navigasi
  // Android tetap terlihat. Isi aplikasi dijaga SafeArea di HomeShell
  // supaya tidak ada konten yang tertutup kedua bar itu.
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );
  runApp(const KasirFnbApp());
}

/// Jahitan uji (pola yang sama dengan jahitanHapusCloud di
/// sync.dart): bila diisi, _sinkronDenganBatasWaktu memakai
/// ini alih-alih panggilan sinkron asli — tes bisa mengatur
/// kapan sinkron "selesai" dan hasil apa yang dibawanya.
Future<HasilSinkron> Function()? jahitanSinkron;

/// Jahitan uji sinkron tarik-dulu (v0.54.0, gabung usaha
/// dari perangkat baru): terpisah dari [jahitanSinkron]
/// supaya tes bisa membuktikan jalur anti-timpa yang
/// dipakai, bukan sinkron biasa. Produksi selalu null.
Future<HasilSinkron> Function()? jahitanSinkronTarikDulu;

class KasirFnbApp extends StatefulWidget {
  const KasirFnbApp({super.key});

  @override
  State<KasirFnbApp> createState() => _KasirFnbAppState();
}

class _KasirFnbAppState extends State<KasirFnbApp> {
  /// Pilihan tema dari Pengaturan: 'terang' | 'gelap' | 'sistem'.
  /// Keadaan awal sebelum data termuat = terang, sama dengan
  /// bawaan pemasangan pertama di AppSettings.
  String _modeTema = 'terang';

  /// Warna tema kustom per komponen (v0.51.0) dari pengaturan
  /// perangkat ini. Kosong = warna bawaan persis.
  Map<String, Map<String, int>> _warnaTema = {'terang': {}, 'gelap': {}};

  /// Dipanggil HomeShell: sesudah data dimuat dan tiap warna
  /// komponen diganti di halaman Warna Tema. setState di akar
  /// membangun ulang MaterialApp dengan ThemeData baru —
  /// seluruh aplikasi berubah saat itu juga, tanpa restart.
  void _warnaBerubah(Map<String, Map<String, int>> peta) {
    setState(() => _warnaTema = peta);
  }

  /// Kunci RepaintBoundary akar tampilan — sumber tangkapan gambar
  /// tema lama untuk animasi iris.
  final GlobalKey _akarKey = GlobalKey();

  /// Tangkapan tampilan tema LAMA selama animasi iris berjalan;
  /// null = tidak ada animasi.
  ui.Image? _gambarTemaLama;

  /// Titik pusat iris (dari ketukan tombol tema); null = fallback.
  Offset? _pusatIris;

  /// Penjaga supaya tangkapan tidak tumpang tindih.
  bool _irisBerjalan = false;

  bool _gelapEfektif(String mode, Brightness platform) => switch (mode) {
        'gelap' => true,
        'terang' => false,
        _ => platform == Brightness.dark,
      };

  /// Dipanggil HomeShell: sesudah data dimuat (terapkan tanpa
  /// animasi) dan tiap pemilik mengganti pilihan tema (animasi).
  Future<void> _temaBerubah(String mode, {required bool animasi, required Brightness platform}) async {
    if (mode == _modeTema) return;
    final berubahNyata = _gelapEfektif(mode, platform) != _gelapEfektif(_modeTema, platform);
    if (!animasi || !berubahNyata || _irisBerjalan) {
      setState(() => _modeTema = mode);
      return;
    }
    // Metode iris: tangkap dulu tampilan tema LAMA, baru ganti
    // tema. Tema baru langsung terpasang di bawah; gambar lama
    // di-clip lingkaran membesar oleh AnimasiIrisTema.
    _irisBerjalan = true;
    ui.Image? gambar;
    try {
      final batas = _akarKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      gambar = await batas?.toImage(pixelRatio: 1.5);
    } catch (_) {
      gambar = null; // tangkapan gagal → ganti tema tanpa animasi
    }
    if (!mounted) {
      gambar?.dispose();
      _irisBerjalan = false;
      return;
    }
    if (gambar == null) {
      _irisBerjalan = false;
      setState(() => _modeTema = mode);
      return;
    }
    setState(() {
      _modeTema = mode;
      _gambarTemaLama = gambar;
      _pusatIris = AnimasiIrisTema.pusatDariKetukan;
      AnimasiIrisTema.pusatDariKetukan = null;
    });
  }

  /// Animasi iris selesai (atau overlay dibuang di tengah):
  /// bersihkan gambar lama dari state & memori.
  void _irisSelesai() {
    if (!mounted || _gambarTemaLama == null) return;
    final gambar = _gambarTemaLama;
    setState(() {
      _gambarTemaLama = null;
      _pusatIris = null;
      _irisBerjalan = false;
    });
    gambar?.dispose();
  }

  @override
  void dispose() {
    _gambarTemaLama?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final platform = MediaQuery.platformBrightnessOf(context);
    final gelap = _gelapEfektif(_modeTema, platform);
    AppColors.gelap = gelap;
    AppColors.terapkanOverride(_warnaTema);
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: gelap ? Brightness.light : Brightness.dark,
        statusBarBrightness: gelap ? Brightness.dark : Brightness.light,
        // Warna navbar Android = warna latar aplikasi tema aktif,
        // supaya tidak ada pita putih asing di bawah (edge-to-edge
        // tetap: ikon navbar digambar di atas warna ini).
        systemNavigationBarColor: AppColors.bg,
        systemNavigationBarIconBrightness: gelap ? Brightness.light : Brightness.dark,
      ),
    );
    return MaterialApp(
      title: 'Avorea POS',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      themeMode: switch (_modeTema) {
        'gelap' => ThemeMode.dark,
        'terang' => ThemeMode.light,
        _ => ThemeMode.system,
      },
      home: Stack(
        children: [
          // Akar tampilan dibungkus RepaintBoundary: dari sinilah
          // gambar tema lama ditangkap sebelum tema diganti.
          RepaintBoundary(
            key: _akarKey,
            child: HomeShell(
              onModeTema: (mode, animasi) => _temaBerubah(mode, animasi: animasi, platform: platform),
              onWarnaTema: _warnaBerubah,
            ),
          ),
          if (_gambarTemaLama != null)
            Positioned.fill(
              child: AnimasiIrisTema(
                gambarLama: _gambarTemaLama!,
                pusat: _pusatIris,
                onSelesai: _irisSelesai,
              ),
            ),
        ],
      ),
    );
  }
}

class _NavItem {
  const _NavItem(this.label, this.icon, this.selectedIcon);
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

const _navItems = <_NavItem>[
  _NavItem('Beranda', Ikon.home_outlined, Ikon.home),
  _NavItem('Kasir', Ikon.point_of_sale_outlined, Ikon.point_of_sale),
  _NavItem('Produk', Ikon.inventory_2_outlined, Ikon.inventory_2),
  _NavItem('Dapur', Ikon.soup_kitchen_outlined, Ikon.soup_kitchen),
  _NavItem('Laporan', Ikon.bar_chart_outlined, Ikon.bar_chart),
  _NavItem('Stok Bahan', Ikon.inventory_outlined, Ikon.inventory),
  _NavItem('Pengaturan', Ikon.settings_outlined, Ikon.settings),
  _NavItem('HPP & Margin', Ikon.percent_outlined, Ikon.percent_outlined),
];

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.onModeTema, required this.onWarnaTema});

  /// Lapor perubahan pilihan tema ke KasirFnbApp (yang memegang
  /// MaterialApp): (mode, pakaiAnimasiIris).
  final void Function(String mode, bool animasi) onModeTema;
  final void Function(Map<String, Map<String, int>> peta) onWarnaTema;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int _index = 0;
  final List<CartItem> _cart = [];
  List<KitchenOrder> _kitchen = seedKitchenOrders();
  int _orderCounter = 1043;

  /// Draf kasir berjalan (v0.16.0): jenis pesanan + promo
  /// terpilih tinggal di layar Kasir, induk memegang salinannya
  /// di sini untuk disimpan ke disk bersama isi keranjang.
  String _draftJenis = 'Dine-in';
  String? _draftPromoId;

  /// Gerbang PIN kasir: terbuka sekali per sesi aplikasi.
  bool _kasirUnlocked = false;

  // ---------- Login kasir PIN (v0.50.0) ----------
  /// Daftar akun kasir (lokal + sinkron blob ekstra). KOSONG
  /// = login kasir tidak aktif: tidak ada layar login,
  /// aplikasi jalan persis seperti sebelum v0.50.0.
  List<AkunKasir> _kasir = [];

  /// Kasir yang sedang login pada jalan aplikasi ini. Nama
  /// dan id-nya dicap ke sesi yang dibuka, sesi yang
  /// ditutup, dan transaksi yang dilayani.
  AkunKasir? _kasirLogin;

  // ---------- SSO satu akun satu perangkat (v0.55.0) ----------
  /// Catatan login semua perangkat (lokal + sinkron baris
  /// 'loginPerangkat'): siapa sedang masuk di perangkat
  /// mana, plus riwayatnya untuk halaman log Owner.
  List<CatatanLogin> _loginPerangkat = [];

  /// Identitas perangkat ini (id tetap per instalasi +
  /// nama yang bisa diganti Owner di halaman log).
  String _deviceId = '';
  String _namaPerangkat = 'Perangkat ini';

  /// Id catatan login milik jalan aplikasi ini (dibuat
  /// saat login berhasil); dasar detak jantung + deteksi
  /// dikeluarkan paksa Owner.
  String? _catatanSayaId;

  /// Penjaga batas coba pintu Superadmin (v0.56.0),
  /// tersimpan per perangkat.
  PenjagaSuperadmin _penjagaSuperadmin = PenjagaSuperadmin();

  // ---------- Role Owner/Kasir (v0.52.0) ----------
  /// Hak penuh: belum ada akun sama sekali (aplikasi terbuka
  /// persis seperti sebelum role ada — kafe pilot tidak
  /// berubah perilakunya), atau yang login Owner. Kasir
  /// biasa tidak melihat halaman/aksi khusus Owner sama
  /// sekali (disembunyikan, bukan ditolak sesudah diketuk).
  bool get _aksesPenuh => _kasir.isEmpty || (_kasirLogin?.isOwner ?? false);
  bool get _kasirBiasa => !_aksesPenuh;

  /// Indeks halaman khusus Owner di shell: Laporan (4) dan
  /// HPP & Margin (7). Pengaturan (6) tetap tampil untuk
  /// kasir, tapi isinya versi terbatas.
  static const _halamanKhususOwner = {4, 7};

  /// Pengingat tutup kasir sudah tampil pada jalan aplikasi
  /// ini (v0.50.0): tombol "Nanti" menunda hanya sampai
  /// aplikasi dibuka berikutnya / kasir berganti — tidak
  /// bisa dimatikan permanen.
  bool _pengingatSudahTampil = false;

  /// Animasi perayaan sesudah wizard pertama selesai.
  bool _celebrate = false;

  // ---------- Sinkronisasi awan (Supabase) ----------
  StatusSinkron _syncStatus = StatusSinkron.belumDiatur;
  bool _syncing = false;

  /// Nomor generasi data (v0.45.0): naik tiap ada perubahan
  /// data lokal (semua mutasi lewat _tandaiKotor). _syncNow
  /// membandingkan angka ini sebelum & sesudah sinkron
  /// terbang — berubah di tengah = hasil sinkron itu dihitung
  /// dari potret lama dan TIDAK boleh diterapkan.
  int _generasiData = 0;

  /// Reset Total sedang berjalan (v0.20.0): sinkron dibekukan
  /// supaya unggahan lama tidak menimpa penghapusan awan dan
  /// hasil gabungan lama tidak diterapkan ke data yang baru
  /// direset.
  bool _resetBerlangsung = false;
  Timer? _syncDebounce;
  Timer? _syncPeriodik;
  Timer? _syncTimeoutTimer;

  bool get _syncSiap => _settings.supabaseUrl.isNotEmpty && _settings.supabaseAnonKey.isNotEmpty && _settings.businessKey.isNotEmpty;

  /// Laporan sinkron terakhir per tabel + jumlah perubahan yang
  /// menunggu per tabel — bahan halaman Status Sinkronisasi.
  List<StatusTabel> _laporanSinkron = [];
  final Map<String, int> _kotor = {'menus': 0, 'ingredients': 0, 'branches': 0, 'transactions': 0, 'settings': 0, 'extras': 0};

  /// Id per tabel yang PERNAH terlihat perangkat ini (untuk
  /// membedakan barang yang dihapus di sini dari barang baru
  /// perangkat lain saat sinkron — lihat idHantuDiServer).
  /// Kunci 'x:' = sub-daftar data ekstra (v0.22.0).
  final Map<String, Set<String>> _dikenal = {
    'menus': {},
    'ingredients': {},
    'branches': {},
    'x:tables': {},
    'x:promos': {},
    'x:expenses': {},
    'x:hutang': {},
    'x:mutasi': {},
    'x:sesi': {},
    'x:dapur': {},
    'x:pemasukan': {},
    'x:kasir': {},
    'x:loginPerangkat': {},
  };

  /// Bendera benda tunggal data ekstra (v0.22.0): true berarti
  /// desain struk / draf keranjang di perangkat INI berubah
  /// sejak sinkron terakhir yang berhasil — penentu sisi mana
  /// yang menang saat gabungan (lihat gabungEkstra). Ikut
  /// disimpan di meta sinkron supaya selamat dari mulai ulang.
  bool _strukKotor = false;
  bool _draftKotor = false;

  /// Potret data ekstra hasil sinkron terakhir yang berhasil
  /// (v0.41.0): dasar menentukan id mana yang berubah LOKAL
  /// sejak itu (lihat ekstraKotorDariSnapshot di sync.dart).
  /// Tanpa ini, edit pengeluaran/pemasukan & tutup sesi selalu
  /// tertimpa salinan server saat gabungan.
  DataEkstra? _ekstraSnapshot;

  final ValueNotifier<int> _penandaSinkron = ValueNotifier<int>(0);

  /// Cloud Sync benar-benar jalan hanya bila diatur DAN saklarnya
  /// menyala (permintaan Adnan 2026-11-15) DAN perangkat ini
  /// sudah masuk usaha (v0.54.0): sebelum layar masuk awal
  /// selesai, tidak ada sinkron otomatis sama sekali — data
  /// contoh perangkat baru tidak boleh menyentuh awan.
  bool get _cloudAktif => _syncSiap && _settings.cloudSyncEnabled && _settings.onboarded;

  // ---------- Pemberitahuan (tersimpan) ----------
  List<AppNotification> _notifications = [];
  List<MutasiStok> _mutasi = [];

  // ---------- Pengeluaran operasional (Laba Rugi) ----------
  List<Pengeluaran> _expenses = [];

  // ---------- Pemasukan selain penjualan (v0.27.0) ----------
  List<Pemasukan> _pemasukan = [];

  // ---------- Hutang & Promo (update besar v0.11.0) ----------
  List<Hutang> _hutang = [];
  List<Promo> _promos = [];

  // ---------- Sesi Kasir (v0.15.0) ----------
  List<SesiKasir> _sesi = [];

  /// Sesi yang sedang terbuka untuk cabang aktif (null = kasir
  /// belum dibuka). Penjualan tidak pernah diblokir ini.
  SesiKasir? get _sesiTerbuka => _sesi.where((s) => s.terbuka && s.branchId == _settings.activeBranchId).firstOrNull;

  // ---------- Desain struk & printer (v0.15.0) ----------
  DesainStruk _desainStruk = DesainStruk();
  final Map<String, double> _stokDikenal = {};

  /// Tanda tangan kolom bahan (selain stok) terakhir yang
  /// dikenal shell (v0.62.0): dasar memberi cap diubahPada
  /// hanya pada bahan yang kolomnya benar-benar berubah di
  /// editor, supaya edit perangkat lain pada bahan lain
  /// tidak kalah cap basi.
  final Map<String, String> _kolomBahanDikenal = {};

  String _tandaKolomBahan(Ingredient i) => [i.name, i.unit, i.minStock, i.maxStock, i.costPerUnit, i.satuanResep].join('|');

  void _segarkanIngatanBahan() {
    _stokDikenal
      ..clear()
      ..addAll({for (final i in _ingredients) i.id: i.stock});
    _kolomBahanDikenal
      ..clear()
      ..addAll({for (final i in _ingredients) i.id: _tandaKolomBahan(i)});
  }
  int get _belumDibaca => _notifications.where((n) => !n.dibaca).length;

  /// Layar sambut brand: tampil selama data dimuat + sekejap
  /// sesudahnya (1500 mdtk) supaya logo sempat terlihat.
  bool _splashSelesai = false;

  /// Tekan-kembali ganda untuk keluar (hanya di Beranda).
  DateTime? _lastBackPress;
  final _phoneScaffoldKey = GlobalKey<ScaffoldState>();

  // ---------- Data tersimpan (dimuat dari LocalStore) ----------
  bool _ready = false;
  List<MenuItem> _menus = [];
  List<Ingredient> _ingredients = [];
  AppSettings _settings = AppSettings();
  List<TxRecord> _transactions = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Timer(const Duration(milliseconds: 1500), () {
      if (mounted) {
        setState(() => _splashSelesai = true);
        _tawarkanUpdate();
        _jadwalkanPengingatTutupKasir();
      }
    });
    // Penjaga tawaran pembaruan: mencoba lagi berkala —
    // tawaran hanya tampil bila semua syaratnya pas (Beranda
    // aktif, splash selesai, versi belum pernah ditawarkan).
    _timerTawaran = Timer.periodic(const Duration(seconds: 20), (_) => _tawarkanUpdate());
    _loadData();
  }

  /// Aplikasi kembali ke depan → periksa pembaruan lagi
  /// (paling sering 5 menit sekali): rilis yang terbit saat
  /// aplikasi sedang terbuka tetap tertangkap tanpa mulai
  /// ulang (v0.10.12).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final terakhir = _cekUpdateTerakhir;
    if (terakhir == null || DateTime.now().difference(terakhir) > const Duration(minutes: 5)) {
      _cekUpdateOtomatis();
    }
  }

  Future<void> _loadData() async {
    final data = await LocalStore.load();
    final identitas = await LocalStore.loadIdentitasPerangkat();
    _deviceId = identitas.deviceId;
    _namaPerangkat = identitas.namaPerangkat;
    _penjagaSuperadmin = await LocalStore.loadPenjagaSuperadmin();
    _desainStruk = await LocalStore.loadStruk();
    final draft = await LocalStore.loadDraftKasir();
    if (!mounted) return;
    setState(() {
      _menus = data.menus;
      _ingredients = data.ingredients;
      _settings = data.settings;
      // Migrasi backend bawaan (sekali jalan): tanam nilai
      // Supabase usaha ini ke pengaturan, menimpa isian lama —
      // isian manual kemarin terbukti meleset & bikin sinkron
      // gagal terus. Sesudah ini kolom Pengaturan yang menang.
      // Sejak v0.54.0 hanya untuk instalasi LAMA yang sudah
      // onboard: install benar-benar baru memilih usaha dulu
      // di layar masuk awal, Kode Usahanya tidak ditanam diam-diam.
      if (!_settings.backendBawaanDitanam && _settings.onboarded) {
        _settings.supabaseUrl = kSupabaseUrlBawaan;
        _settings.supabaseAnonKey = kSupabaseAnonKeyBawaan;
        _settings.businessKey = kKodeUsahaBawaan;
        _settings.backendBawaanDitanam = true;
        LocalStore.saveSettings(_settings);
      }
      // Ganti nama Avoera → Avorea (permintaan Adnan
      // 2026-11-17): nama usaha yang MASIH bawaan lama persis
      // ikut diganti; nama yang sudah diubah pemilik sendiri
      // tidak disentuh.
      if (_settings.businessName == 'Avoera Cafe & Resto') {
        _settings.businessName = 'Avorea Cafe & Resto';
        LocalStore.saveSettings(_settings);
      }
      _transactions = data.transactions;
      _notifications = data.notifications;
      _mutasi = data.mutasi;
      _expenses = data.expenses;
      _pemasukan = data.pemasukan;
      _hutang = data.hutang;
      _promos = data.promos;
      _sesi = data.sesi;
      _kasir = data.kasir;
      _loginPerangkat = data.loginPerangkat;
      // Rapikan sesi ganda warisan versi lama (v0.46.0).
      if (_rapikanSesiGanda()) LocalStore.saveSesi(_sesi);
      _kitchen = data.dapur;
      // Pulihkan draf kasir (v0.16.0): keranjang yang belum
      // dibayar, nomor urut, jenis & promo —
      // supaya pesanan tidak hilang bila aplikasi tertutup
      // paksa. Baris yang menunya sudah dihapus dibuang.
      _draftJenis = draft.jenis;
      _draftPromoId = draft.promoId;
      _orderCounter = draft.counter;
      _cart
        ..clear()
        ..addAll([
          for (final b in draft.items)
            if (_menus.any((m) => m.id == b.menuId))
              CartItem(menu: _menus.firstWhere((m) => m.id == b.menuId), variant: b.variant, note: b.note, qty: b.qty, unitPrice: b.unitPrice),
        ]);
      _segarkanIngatanBahan();
      _ready = true;
      _syncStatus = _cloudAktif ? StatusSinkron.tersinkron : StatusSinkron.belumDiatur;
    });
    // Meta pembaruan: versi tertinggi yang sudah pernah
    // ditawarkan otomatis (tawaran hanya sekali per versi).
    final metaUpdate = await LocalStore.loadUpdateMeta();
    _kodeTawaranTerakhir = (metaUpdate['tawaranKode'] as num?)?.toInt() ?? 0;
    // Kunci episode pemberitahuan yang sedang berjalan.
    _kunciNotifAktif = await LocalStore.loadKunciNotif();
    // Migrasi: pemberitahuan lama di daftar (stok & pembaruan)
    // dianggap episode berjalan, supaya tidak lahir lagi
    // sebagai belum dibaca pada pemeriksaan pertama.
    var kunciBerubah = false;
    for (final n in _notifications) {
      if ((n.jenis == 'stok' || n.kunci.startsWith('update-')) && _kunciNotifAktif.add(n.kunci)) kunciBerubah = true;
    }
    if (kunciBerubah) LocalStore.saveKunciNotif(_kunciNotifAktif);
    // Meta sinkron tersimpan (menunggu + laporan terakhir).
    final meta = await LocalStore.loadSyncMeta();
    if (mounted) {
      final k = (meta['kotor'] as Map?)?.cast<String, dynamic>();
      if (k != null) {
        k.forEach((kunci, v) {
          if (_kotor.containsKey(kunci)) _kotor[kunci] = (v as num?)?.toInt() ?? 0;
        });
      }
      final d = (meta['dikenal'] as Map?)?.cast<String, dynamic>();
      if (d != null) {
        d.forEach((kunci, v) {
          if (_dikenal.containsKey(kunci) && v is List) {
            _dikenal[kunci] = {for (final e in v) e.toString()};
          }
        });
      }
      final lap = meta['laporan'] as List?;
      if (lap != null) {
        _laporanSinkron = lap.map((e) => StatusTabel.fromJson((e as Map).cast<String, dynamic>())).toList();
      }
      _strukKotor = meta['strukKotor'] as bool? ?? false;
      _draftKotor = meta['draftKotor'] as bool? ?? false;
      final snap = meta['ekstraSnapshot'];
      if (snap is Map) _ekstraSnapshot = DataEkstra.fromJson(snap.cast<String, dynamic>());
      _penandaSinkron.value++;
    }
    widget.onModeTema(_settings.modeTema, false);
    widget.onWarnaTema(_settings.warnaTema);
    _aturTimerSinkron();
    _periksaStokNotifikasi();
    _cekUpdateOtomatis();
    if (_cloudAktif) _syncNow(diam: true);
    _jadwalkanPengingatTutupKasir();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timerTawaran?.cancel();
    _syncDebounce?.cancel();
    _syncPeriodik?.cancel();
    _syncTimeoutTimer?.cancel();
    _penandaSinkron.dispose();
    _tarikProgres.dispose();
    _tarikSiap.dispose();
    super.dispose();
  }

  /// Timer tarik-berkala: selama aplikasi terbuka & sinkron
  /// diatur, data dari perangkat lain ditarik tiap 45 detik.
  void _aturTimerSinkron() {
    _syncPeriodik?.cancel();
    _syncPeriodik = null;
    if (_cloudAktif) {
      _syncPeriodik = Timer.periodic(const Duration(seconds: 45), (_) => _syncNow(diam: true));
    }
    if (mounted) setState(() => _syncStatus = _cloudAktif ? (_syncStatus == StatusSinkron.belumDiatur ? StatusSinkron.tersinkron : _syncStatus) : StatusSinkron.belumDiatur);
  }

  /// Jadwalkan sinkron otomatis sesudah data berubah (debounce
  /// 2 detik supaya simpan beruntun tidak membanjiri server).
  void _jadwalkanSinkron() {
    if (!_cloudAktif) return;
    _syncDebounce?.cancel();
    _syncDebounce = Timer(const Duration(seconds: 2), () => _syncNow(diam: true));
  }

  /// Sedang menampilkan shimmer penyegaran (tarik-ke-bawah).
  bool _menyegarkan = false;

  /// Tarik-ke-bawah di halaman mana pun (permintaan Adnan
  /// 2026-11-15): tampilkan SHIMMER selama sinkron berjalan,
  /// TANPA toast apa pun (mode diam — kegagalan tetap tercatat
  /// sebagai pemberitahuan tersimpan). Shimmer tampil minimal
  /// 750ms supaya tidak berkedip bila jaringan sangat cepat.
  Future<void> _segarkan() async {
    if (_menyegarkan) return;
    setState(() => _menyegarkan = true);
    try {
      await Future.wait([
        _syncNow(diam: true),
        Future.delayed(const Duration(milliseconds: 750)),
      ]);
    } finally {
      if (mounted) setState(() => _menyegarkan = false);
    }
  }

  /// Akumulasi jarak tarikan melewati tepi atas pada gestur
  /// yang sedang berjalan.
  double _tarikJarak = 0;
  bool _gesturDiPuncak = false;

  /// Kemajuan tarikan 0..1 untuk indikator lingkaran di puncak
  /// layar — pengguna melihat seberapa jauh lagi harus menarik.
  final _tarikProgres = ValueNotifier<double>(0);

  /// Tarikan sudah mencapai ambang ("siap"): lingkaran
  /// indikator berubah hijau penuh. Penyegaran BARU jalan saat
  /// jari DILEPAS dalam keadaan siap — keluhan Adnan
  /// 2026-11-15 21:49: versi sebelumnya menyegarkan di tengah
  /// tarikan, sebelum lingkarannya terasa "sampai bawah".
  final _tarikSiap = ValueNotifier<bool>(false);

  /// Jarak tarikan melewati tepi atas (px) agar siap menyegar.
  static const double _tarikAmbang = 110;

  /// Detektor tarik-untuk-segar yang DISENGAJA: RefreshIndicator
  /// bawaan memicu hanya dari tarikan ±40px di puncak daftar,
  /// jadi menggulir biasa pun sering menyalakan shimmer (keluhan
  /// Adnan 2026-11-15 12:03). Kini jarak tarikan jari melewati
  /// tepi atas diakumulasi dari OverscrollNotification
  /// (ScrollUpdateNotification kelaparan di tepi yang mentok —
  /// posisi tidak berubah jadi tidak ada update), gestur WAJIB
  /// mulai di puncak, dan penyegaran hanya jalan saat jari
  /// dilepas sesudah tarikan mencapai ambang penuh.
  bool _padaNotifikasiGulir(ScrollNotification n) {
    if (n.metrics.axis != Axis.vertical) return false;
    if (n is ScrollStartNotification) {
      // Penjaga utama: gestur harus DIMULAI saat daftar sudah di
      // puncak. Tarikan yang mulai dari tengah (menggulir naik
      // lalu jarinya kelewat di atas) tidak pernah dihitung —
      // itulah tarikan "tidak sengaja" yang dikeluhkan Adnan.
      _gesturDiPuncak = n.dragDetails != null && n.metrics.pixels <= n.metrics.minScrollExtent + 1;
      _tarikJarak = 0;
      _tarikSiap.value = false;
      _tarikProgres.value = 0;
      return false;
    }
    if (n is ScrollEndNotification) {
      final siap = _tarikSiap.value;
      _tarikJarak = 0;
      _gesturDiPuncak = false;
      _tarikSiap.value = false;
      _tarikProgres.value = 0;
      // Segar hanya saat dilepas dalam keadaan siap — bukan di
      // tengah tarikan.
      if (siap && !_menyegarkan) _segarkan();
      return false;
    }
    if (_menyegarkan || !_gesturDiPuncak) return false;
    if (n is OverscrollNotification && n.dragDetails != null && n.overscroll < 0) {
      _tarikJarak += -n.overscroll;
      _tarikProgres.value = (_tarikJarak / _tarikAmbang).clamp(0.0, 1.0);
      if (_tarikJarak >= _tarikAmbang) _tarikSiap.value = true;
    }
    return false;
  }

  // ---------- Pembaruan dalam aplikasi ----------

  /// Rilis lebih baru yang ditemukan di server (null = belum
  /// ada / belum diperiksa). Ditampilkan sebagai banner di
  /// Beranda.
  InfoUpdate? _infoUpdate;

  /// Kode tertinggi yang sudah pernah DITAWARKAN OTOMATIS
  /// lewat dialog (v0.10.12) + penanda dialog sedang tampil +
  /// cap waktu cek terakhir (untuk cek saat aplikasi kembali
  /// ke depan).
  int _kodeTawaranTerakhir = 0;

  /// Kunci pemberitahuan yang episodenya sedang berjalan
  /// (v0.14.3) — lihat LocalStore.loadKunciNotif.
  Set<String> _kunciNotifAktif = {};
  bool _tawaranSedangTampil = false;
  DateTime? _cekUpdateTerakhir;
  Timer? _timerTawaran;

  /// v0.10.8: kata cari Stok Bahan yang dipasang dari ketukan
  /// pemberitahuan stok (+ nomor urut pemicunya).
  String? _stokQueryAwal;
  int _stokFokusKode = 0;

  /// Cek diam-diam saat aplikasi dibuka + saat kembali ke
  /// depan. Ada versi lebih baru → dialog tawaran otomatis
  /// (sekali per versi) + banner Beranda + pemberitahuan
  /// tersimpan (kunci per versi, tidak banjir). Gagal cek =
  /// diam saja.
  Future<void> _cekUpdateOtomatis() async {
    _cekUpdateTerakhir = DateTime.now();
    final info = await ambilInfoUpdate();
    if (info == null) return;
    // Episode pembaruan lama berakhir: sudah versi terbaru,
    // atau versi yang ditawarkan sudah berganti.
    for (final k in _kunciNotifAktif.where((k) => k.startsWith('update-')).toList()) {
      if (info.kode <= appBuild || k != 'update-${info.kode}') _akhiriEpisodeNotif(k);
    }
    if (info.kode <= appBuild || !mounted) return;
    setState(() => _infoUpdate = info);
    _tambahNotifikasi(
      jenis: 'info',
      judul: 'Pembaruan tersedia',
      isi: 'Avorea POS v${info.nama} siap dipasang. Ketuk pemberitahuan ini untuk memasangnya.',
      kunci: 'update-${info.kode}',
    );
    _tawarkanUpdate();
  }

  /// Tawarkan pembaruan lewat DIALOG YANG MUNCUL SENDIRI
  /// (permintaan Adnan 2026-11-16 00:43: "harusnya muncul
  /// otomatis kalau ada pembaruan, ga harus masuk ke
  /// pengaturan dulu"). Syaratnya dijaga ketat supaya tidak
  /// mengganggu: splash sudah lewat, pengguna sedang di
  /// Beranda, wizard awal sudah selesai, tidak ada dialog
  /// tawaran lain, dan versi ini belum pernah ditawarkan.
  /// Mengetuk 'Nanti' tidak menawarkannya lagi untuk versi
  /// yang sama — banner tetap tinggal sebagai pengingat.
  void _tawarkanUpdate() {
    final info = _infoUpdate;
    if (!mounted || info == null || _tawaranSedangTampil) return;
    if (!_splashSelesai || !_ready || _index != 0 || !_settings.onboarded) return;
    if (!perluTawaranUpdate(kodeTersedia: info.kode, buildSaatIni: appBuild, kodeTawaranTerakhir: _kodeTawaranTerakhir)) return;
    _kodeTawaranTerakhir = info.kode;
    LocalStore.saveUpdateMeta({'tawaranKode': info.kode});
    _tawaranSedangTampil = true;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Ada versi baru — v${info.nama}'),
        content: Text(info.catatan.isNotEmpty ? info.catatan : 'Versi terbaru Avorea POS sudah tersedia.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Nanti')),
          FilledButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _mulaiUpdate(info);
            },
            child: const Text('Perbarui'),
          ),
        ],
      ),
    ).whenComplete(() => _tawaranSedangTampil = false);
  }

  /// Cek atas permintaan dari Pengaturan → umpan balik selalu
  /// tampil (toast / dialog tawar), tidak diam seperti cek
  /// otomatis.
  Future<void> _cekUpdateManual() async {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const AlertDialog(
        content: Row(
          children: [
            CircularProgressIndicator(),
            SizedBox(width: AppSpacing.lg),
            Text('Memeriksa pembaruan…'),
          ],
        ),
      ),
    );
    final info = await ambilInfoUpdate();
    if (!mounted) return;
    Navigator.of(context).pop();
    if (info == null) {
      tampilToast(context, 'Tidak bisa memeriksa pembaruan. Periksa koneksi internet.', icon: Ikon.wifi_off_outlined);
      return;
    }
    if (info.kode <= appBuild) {
      tampilToast(context, 'Sudah versi terbaru (v$appVersion).', icon: Ikon.check_circle_outline);
      return;
    }
    setState(() => _infoUpdate = info);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Ada versi baru — v${info.nama}'),
        content: Text(info.catatan.isNotEmpty ? info.catatan : 'Versi terbaru Avorea POS sudah tersedia.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Nanti')),
          FilledButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _mulaiUpdate(info);
            },
            child: const Text('Perbarui'),
          ),
        ],
      ),
    );
  }

  /// Buka dialog unduh + pasang untuk rilis ini.
  void _mulaiUpdate(InfoUpdate info) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => DialogUnduhUpdate(info: info),
    );
  }

  /// Ketuk ikon awan di Beranda: belum diatur → buka Pengaturan;
  /// sudah diatur → sinkron sekarang.
  void _syncTap() {
    // Sinkron manual khusus Owner (v0.52.0): ketukan kasir
    // pada ikon awan tidak melakukan apa-apa (indikatornya
    // tetap tampil sebagai info status).
    if (_kasirBiasa) return;
    if (!_syncSiap) {
      setState(() => _index = 6);
    } else if (!_settings.cloudSyncEnabled) {
      _openSyncStatus();
    } else {
      _syncNow();
    }
  }

  // ---------- Meta sinkron (menunggu & laporan) ----------
  void _tandaiKotor(String kunci) {
    _kotor[kunci] = (_kotor[kunci] ?? 0) + 1;
    _generasiData++;
    _penandaSinkron.value++;
    _simpanMetaSinkron();
  }

  void _simpanMetaSinkron() {
    LocalStore.saveSyncMeta({
      'kotor': _kotor,
      'laporan': _laporanSinkron.map((r) => r.toJson()).toList(),
      'dikenal': {for (final e in _dikenal.entries) e.key: e.value.toList()},
      'strukKotor': _strukKotor,
      'draftKotor': _draftKotor,
      if (_ekstraSnapshot != null) 'ekstraSnapshot': _ekstraSnapshot!.toJson(),
    });
  }

  /// Antrekan penghapusan objek foto di awan (v0.58.0): foto
  /// dihapus / menu dihapus. Diproses sebelum sinkron;
  /// offline = tetap antre, objek yatim tidak tampil lagi
  /// karena fotoUrl-nya sudah dikosongkan.
  void _antreHapusFoto(String path) {
    if (path.isEmpty) return;
    LocalStore.loadFotoHapusAntre().then((antre) {
      if (!antre.contains(path)) {
        antre.add(path);
        LocalStore.saveFotoHapusAntre(antre);
      }
    });
  }

  /// Proses antrean foto (v0.58.0) SEBELUM sinkron mengunggah
  /// data: unggah foto menu/logo yang menunggu (termasuk
  /// migrasi foto lama) supaya fotoUrl ikut terkirim pada
  /// sinkron yang sama, dan hapus objek yang diantrekan.
  /// Kegagalan diam-diam — penanda kotor tetap menyala dan
  /// dicoba lagi sinkron berikutnya; jualan tidak terblokir.
  Future<void> _prosesFotoSebelumSinkron() async {
    if (!fotoAwanSiap(_settings)) return;
    try {
      final kode = _settings.businessKey.trim();
      // Kode usaha diganti manual: foto usaha lama TIDAK
      // boleh terunggah ke folder usaha baru — penanda
      // antre dibersihkan, foto lokal tetap tampil lokal.
      final kodeLama = await LocalStore.loadFotoKode();
      if (kodeLama.isNotEmpty && kodeLama != kode) {
        for (final m in _menus) {
          m.fotoKotor = false;
        }
        _settings.businessPhotoKotor = false;
        await LocalStore.saveFotoHapusAntre([]);
      }
      if (kodeLama != kode) await LocalStore.saveFotoKode(kode);
      final antreHapus = await LocalStore.loadFotoHapusAntre();
      if (antreHapus.isNotEmpty) {
        final sisa = <String>[];
        for (final path in antreHapus) {
          if (!await hapusFotoAwan(_settings, path)) sisa.add(path);
        }
        await LocalStore.saveFotoHapusAntre(sisa);
      }
      final hasil = await prosesAntreanFoto(settings: _settings, menus: _menus);
      if (hasil.berubah) {
        LocalStore.saveMenus(_menus);
        LocalStore.saveSettings(_settings);
        _tandaiKotor('menus');
        if (mounted) setState(() {});
      }
    } catch (_) {
      // Antrean foto tidak boleh menggagalkan sinkron data.
    }
  }

  /// Penanda data ekstra berubah (v0.22.0): hitungan menunggu
  /// naik + sinkron dijadwalkan, sama seperti tabel utama.
  void _extraBerubah() {
    _tandaiKotor('extras');
    _jadwalkanSinkron();
  }

  /// Ringkasan satu baris untuk baris Status Sinkronisasi di
  /// Pengaturan.
  String get _ringkasanStatusSinkron {
    if (!_syncSiap) return 'Belum diatur';
    if (!_settings.cloudSyncEnabled) return 'Cloud Sync mati';
    final gagal = _laporanSinkron.where((r) => !r.berhasil).length;
    if (gagal > 0) return '$gagal bagian gagal';
    final tunggu = _kotor.values.fold(0, (a, b) => a + b);
    if (tunggu > 0) return '$tunggu menunggu';
    return _settings.lastSyncLabel.isEmpty ? 'Siap sinkron' : 'Tersinkron';
  }

  void _openSyncStatus() {
    if (_kasirBiasa) return; // khusus Owner (v0.52.0)
    Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => StatusSinkronScreen(
            penanda: _penandaSinkron,
            ambilLaporan: () => _laporanSinkron,
            ambilKotor: () => Map<String, int>.of(_kotor),
            ambilSedang: () => _syncing,
            ambilRingkasan: () {
              if (!_syncSiap) return 'Isi pengaturan Supabase di bawah untuk mulai menyinkron.';
              if (!_settings.cloudSyncEnabled) return 'Nyalakan Cloud Sync di Pengaturan untuk menyinkron.';
              return _settings.lastSyncLabel.isEmpty ? 'Belum pernah sinkron.' : 'Terakhir sinkron: ${_settings.lastSyncLabel}';
            },
            cloudSyncEnabled: _settings.cloudSyncEnabled,
            siap: _syncSiap,
            supabaseUrl: _settings.supabaseUrl,
            supabaseAnonKey: _settings.supabaseAnonKey,
            businessKey: _settings.businessKey,
            onSupabaseChanged: (u, k, b) => _settingChanged(() {
              var url = u.trim();
              while (url.endsWith('/')) {
                url = url.substring(0, url.length - 1);
              }
              _settings.supabaseUrl = url;
              _settings.supabaseAnonKey = k.trim();
              _settings.businessKey = b.trim();
            }),
            onSinkron: () => _syncNow(),
            onPerbaruiSemua: () => _syncNow(perbaruiSemua: true),
          ),
        ),
      );
  }

  // ---------- CRUD: Menu ----------
  void _addMenu(MenuItem m) {
    // Cap ubah (v0.62.1) + menu yang ditambah lagi sesudah
    // dihapus: penanda hapusnya dicabut lokal.
    m.diubahPada = DateTime.now();
    _settings.menuTerhapus.remove(m.id);
    setState(() => _menus.add(m));
    LocalStore.saveMenus(_menus);
    _daftarkanKategoriMenu();
    _tandaiKotor('menus');
    _jadwalkanSinkron();
  }

  /// [hasil] = menu hasil editor (v0.60.0): diganti ke
  /// daftar HIDUP berdasarkan id. Editor bisa terbuka
  /// melewati sinkron berkala yang mengganti _menus dengan
  /// objek segar — mengubah objek lama yang dipegang editor
  /// saja membuat simpan hilang diam-diam (laporan klien
  /// 20 Des: tambah bahan per varian tidak tersimpan).
  void _menuChanged([MenuItem? hasil]) {
    // Cap ubah menu (v0.62.1): penentu pemenang gabungan
    // antar perangkat — edit di sini tidak boleh kalah
    // dari salinan basi perangkat lain.
    hasil?.diubahPada = DateTime.now();
    setState(() {
      if (hasil != null) {
        final i = _menus.indexWhere((m) => m.id == hasil.id);
        if (i >= 0) {
          _menus[i] = hasil;
        } else {
          _menus.add(hasil);
        }
      }
    });
    LocalStore.saveMenus(_menus);
    _daftarkanKategoriMenu();
    _tandaiKotor('menus');
    _jadwalkanSinkron();
  }

  /// Hapus SEMUA menu saja (v0.37.0, permintaan klien yang
  /// mau mengisi ulang menu lengkap dengan resep): transaksi,
  /// bahan, dan laporan TIDAK ikut terhapus — beda dengan
  /// Reset Total. Ikut sinkron, jadi menu di perangkat lain
  /// ikut hilang.
  void _hapusSemuaMenu() {
    // Objek foto menu ikut dihapus dari awan (v0.58.0).
    for (final m in _menus) {
      if (m.fotoUrl != null) _antreHapusFoto(pathFotoMenu(_settings.businessKey.trim(), m.id));
      // Penanda hapus (v0.62.1): penghapusan menyebar dan
      // tidak bangkit dari salinan perangkat lain.
      if (!_settings.menuTerhapus.contains(m.id)) _settings.menuTerhapus.add(m.id);
    }
    LocalStore.saveSettings(_settings);
    setState(() {
      _menus = [];
      _cart.clear();
    });
    _simpanDraft();
    LocalStore.saveMenus(_menus);
    _tandaiKotor('menus');
    _jadwalkanSinkron();
    if (mounted) tampilToast(context, 'Semua menu dihapus. Transaksi dan laporan tetap aman.', icon: Ikon.delete_outline);
  }

  /// Pintu Reset Penjualan (v0.61.0, permintaan klien 21
  /// Des 2026) dari Zona Berbahaya Pengaturan penuh —
  /// kasir biasa tidak pernah sampai sini (Pengaturan
  /// terbatasnya terpisah), pagar di sini jaring kedua.
  Future<void> _openResetPenjualan() async {
    if (_kasirBiasa) return;
    final terhapus = await Navigator.of(context).push<int>(
      MaterialPageRoute(
        builder: (_) => ResetPenjualanScreen(transactions: _transactions, onReset: _resetPenjualan),
      ),
    );
    if (!mounted || terhapus == null || terhapus == 0) return;
    tampilToast(
      context,
      '$terhapus transaksi terhapus. Stok bahan penjualan itu sudah dikembalikan.',
      icon: Ikon.restart_alt_outlined,
      durasi: const Duration(seconds: 5),
    );
  }

  /// Reset Penjualan (v0.61.0): hapus transaksi rentang
  /// inklusif [dari]–[sampai] (semua cabang) dari perangkat
  /// ini, pasang penanda hapusnya supaya penghapusan
  /// menyebar ke perangkat lain + awan dan tidak bangkit
  /// lagi, dan kembalikan stok bahan penjualan Lunas yang
  /// terhapus (mutasi 'reset'). Menu, bahan, sesi,
  /// pengeluaran/pemasukan, akun, pengaturan tidak disentuh.
  /// Mengembalikan jumlah transaksi yang terhapus.
  int _resetPenjualan(DateTime dari, DateTime sampai) {
    if (_kasirBiasa) return 0;
    final target = ringkasResetPenjualan(_transactions, dari, sampai).daftar;
    if (target.isEmpty) return 0;
    final kunciTarget = {for (final t in target) kunciTx(t)};
    final kembali = kebutuhanKembaliReset(target, _menus, _ingredients);
    setState(() {
      _transactions = [for (final t in _transactions) if (!kunciTarget.contains(kunciTx(t))) t];
      _settings.txTerhapus = {..._settings.txTerhapus, ...kunciTarget}.toList();
      for (final ing in _ingredients) {
        final qty = kembali[ing.id];
        if (qty != null && qty > 0) {
          ing.stock += qty;
          _catatMutasi(ing, 'reset', qty, catatan: 'Stok kembali — reset penjualan');
        }
      }
    });
    LocalStore.saveTransactions(_transactions);
    LocalStore.saveIngredients(_ingredients);
    LocalStore.saveSettings(_settings);
    _tandaiKotor('transactions');
    _tandaiKotor('ingredients');
    _tandaiKotor('settings');
    _jadwalkanSinkron();
    _periksaStokNotifikasi();
    return target.length;
  }

  /// Pintu Reset Stok (v0.62.2, permintaan klien 23 Des
  /// 2026) dari Zona Berbahaya Pengaturan penuh — kasir
  /// biasa tidak pernah sampai sini, pagar jaring kedua.
  Future<void> _openResetStok() async {
    if (_kasirBiasa) return;
    final dinolkan = await Navigator.of(context).push<int>(
      MaterialPageRoute(
        builder: (_) => ResetStokScreen(ingredients: _ingredients, mutasi: _mutasi, onReset: _resetStok),
      ),
    );
    if (!mounted || dinolkan == null || dinolkan == 0) return;
    tampilToast(
      context,
      'Stok $dinolkan bahan dinolkan. Nama bahan tetap, silakan input dari awal.',
      icon: Ikon.restart_alt_outlined,
      durasi: const Duration(seconds: 5),
    );
  }

  /// Reset Stok (v0.62.2): nolkan stok semua bahan untuk
  /// input dari awal. Nama, satuan, harga, batas minimum
  /// TIDAK disentuh; riwayat mutasi lama tetap ada.
  /// Penolnya tercatat mutasi 'reset-stok' per bahan —
  /// gabungan delta mutasi membuat perangkat lain ikut
  /// nol dan tidak menghidupkan stok lama. Mengembalikan
  /// jumlah bahan yang dinolkan.
  int _resetStok() {
    if (_kasirBiasa) return 0;
    final mutasiBaru = mutasiResetStok(_ingredients);
    if (mutasiBaru.isEmpty) return 0;
    final perId = {for (final i in _ingredients) i.id: i};
    setState(() {
      for (final m in mutasiBaru) {
        final ing = perId[m.ingredientId];
        if (ing == null) continue;
        ing.stock = 0;
        _mutasi.insert(0, m);
        ing.tandaiMutasi(m.id);
        _stokDikenal[ing.id] = 0;
      }
      if (_mutasi.length > 800) _mutasi.removeRange(800, _mutasi.length);
    });
    LocalStore.saveMutasi(_mutasi);
    _extraBerubah();
    LocalStore.saveIngredients(_ingredients);
    _tandaiKotor('ingredients');
    _jadwalkanSinkron();
    _periksaStokNotifikasi();
    return mutasiBaru.length;
  }

  void _deleteMenu(MenuItem m) {
    if (m.fotoUrl != null) _antreHapusFoto(pathFotoMenu(_settings.businessKey.trim(), m.id));
    // Penanda hapus menu (v0.62.1): menyebar ke perangkat
    // lain + awan, tidak bangkit dari salinan basi.
    if (!_settings.menuTerhapus.contains(m.id)) _settings.menuTerhapus.add(m.id);
    LocalStore.saveSettings(_settings);
    _tandaiKotor('settings');
    setState(() {
      _menus.removeWhere((x) => x.id == m.id);
      _cart.removeWhere((c) => c.menu.id == m.id);
    });
    _simpanDraft();
    LocalStore.saveMenus(_menus);
    _tandaiKotor('menus');
    _jadwalkanSinkron();
    // Tindakan seperti hapus harus ada toast penegas (permintaan
    // Adnan 2026-11-15).
    if (mounted) tampilToast(context, 'Produk "${m.name}" dihapus.', icon: Ikon.delete_outline);
  }

  // ---------- Gudang: mutasi stok ----------
  /// Catat satu pergerakan stok. [ing.stock] harus SUDAH berubah
  /// sebelum dipanggil (stokSesudah dibaca darinya, kecuali diberi
  /// [stokSesudah] eksplisit — mis. bahan yang dihapus).
  void _catatMutasi(Ingredient ing, String jenis, double jumlah, {String catatan = '', double? stokSesudah, int? hargaTotal, int? hargaSatuan}) {
    final mutasi = MutasiStok(
      ingredientId: ing.id,
      namaBahan: ing.name,
      jenis: jenis,
      jumlah: jumlah,
      stokSesudah: stokSesudah ?? ing.stock,
      satuan: ing.unit,
      catatan: catatan,
      hargaTotal: hargaTotal,
      hargaSatuan: hargaSatuan,
    );
    _mutasi.insert(0, mutasi);
    // Mutasi ini sudah tercermin di stok bahan (v0.62.0):
    // perangkat lain menerapkannya sebagai delta, bukan
    // menimpa stok dengan nilai mutlak.
    ing.tandaiMutasi(mutasi.id);
    if (_mutasi.length > 800) _mutasi.removeRange(800, _mutasi.length);
    _stokDikenal[ing.id] = stokSesudah ?? ing.stock;
    LocalStore.saveMutasi(_mutasi);
    _extraBerubah();
  }

  void _barangMasuk(Ingredient ing, double qty, int hargaBeli, String catatan) {
    setState(() {
      ing.stock += qty;
      if (hargaBeli > 0 && hargaBeli != ing.costPerUnit) {
        ing.costPerUnit = hargaBeli;
        ing.diubahPada = DateTime.now();
      }
    });
    // Harga kloter tercatat di mutasi (v0.62.1): harga
    // yang diisi, atau harga beli bahan yang berlaku bila
    // kolom harga dikosongkan. Rata-rata kloter inilah
    // yang dipakai Arus Stok/HPP/Persediaan/Pembelian.
    final hargaKloter = hargaBeli > 0 ? hargaBeli : ing.costPerUnit;
    _catatMutasi(
      ing,
      'masuk',
      qty,
      catatan: catatan.isEmpty ? 'Barang masuk' : catatan,
      hargaTotal: hargaKloter > 0 ? (qty * hargaKloter).round() : null,
      hargaSatuan: hargaKloter > 0 ? hargaKloter : null,
    );
    LocalStore.saveIngredients(_ingredients);
    _tandaiKotor('ingredients');
    _jadwalkanSinkron();
    tampilToast(context, '${ing.name} bertambah ${stockText(qty)} ${ing.unit}.', icon: Ikon.add_box_outlined);
  }

  void _opname(Ingredient ing, double stokFisik, String catatan) {
    final selisih = stokFisik - ing.stock;
    setState(() => ing.stock = stokFisik);
    _catatMutasi(ing, 'opname', selisih, catatan: catatan.isEmpty ? 'Opname stok' : catatan);
    LocalStore.saveIngredients(_ingredients);
    _tandaiKotor('ingredients');
    _jadwalkanSinkron();
    tampilToast(context, 'Opname ${ing.name} tersimpan.', icon: Ikon.fact_check_outlined);
  }

  /// Buka halaman opname sekaligus (v0.32.0).
  void _openOpname() {
    if (_kasirBiasa) return; // khusus Owner (v0.52.0)
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => OpnameScreen(ingredients: _ingredients, onSimpan: _opnameBanyak)),
    );
  }

  /// Terapkan hasil opname sekaligus: tiap baris berubah
  /// stoknya disamakan + tercatat sebagai mutasi opname
  /// dengan catatan bersama.
  void _opnameBanyak(List<IsiOpname> isi, String catatan) {
    if (isi.isEmpty) return;
    // Selisih dihitung dari stok LAMA, sebelum disamakan.
    final baris = [for (final i in isi) (bahan: i.bahan, selisih: i.fisik - i.bahan.stock, fisik: i.fisik)];
    setState(() {
      for (final b in baris) {
        b.bahan.stock = b.fisik;
      }
    });
    for (final b in baris) {
      _catatMutasi(b.bahan, 'opname', b.selisih, catatan: catatan.isEmpty ? 'Opname sekaligus' : catatan);
    }
    LocalStore.saveIngredients(_ingredients);
    _tandaiKotor('ingredients');
    _jadwalkanSinkron();
    tampilToast(context, 'Opname tersimpan: ${isi.length} bahan disesuaikan.', icon: Ikon.fact_check_outlined);
  }

  // ---------- CRUD: Stok bahan ----------
  void _addIngredient(Ingredient i) {
    i.diubahPada = DateTime.now();
    // Bahan baru dengan id yang pernah dihapus: penanda
    // hapusnya dicabut lokal (baris penanda awan kalah oleh
    // baris bahan yang hidup lagi pada gabungan berikutnya
    // karena id-nya ada di lokal + dikenal).
    _settings.bahanTerhapus.remove(i.id);
    setState(() => _ingredients.add(i));
    if (i.stock > 0) {
      _catatMutasi(
        i,
        'masuk',
        i.stock,
        catatan: 'Stok awal bahan baru',
        hargaTotal: i.costPerUnit > 0 ? (i.stock * i.costPerUnit).round() : null,
        hargaSatuan: i.costPerUnit > 0 ? i.costPerUnit : null,
      );
    }
    _segarkanIngatanBahan();
    LocalStore.saveIngredients(_ingredients);
    _tandaiKotor('ingredients');
    _jadwalkanSinkron();
    _periksaStokNotifikasi();
  }

  void _ingredientChanged() {
    // Ubah jumlah stok lewat editor tercatat sebagai mutasi
    // 'edit' — selisih dihitung dari stok terakhir yang
    // dikenal (disegarkan tiap sinkron, v0.62.0; sebelumnya
    // ingatan ini basi sesudah sinkron dan delta editnya
    // salah). Kolom yang berubah diberi cap diubahPada.
    for (final ing in _ingredients) {
      final dikenal = _stokDikenal[ing.id];
      if (dikenal != null && dikenal != ing.stock) {
        _catatMutasi(ing, 'edit', ing.stock - dikenal, catatan: 'Ubah manual di editor');
      }
      if (_kolomBahanDikenal[ing.id] != null && _kolomBahanDikenal[ing.id] != _tandaKolomBahan(ing)) {
        ing.diubahPada = DateTime.now();
      }
    }
    _segarkanIngatanBahan();
    setState(() {});
    LocalStore.saveIngredients(_ingredients);
    _tandaiKotor('ingredients');
    _jadwalkanSinkron();
    _periksaStokNotifikasi();
  }

  void _deleteIngredient(Ingredient i) {
    setState(() => _ingredients.remove(i));
    if (i.stock > 0) _catatMutasi(i, 'edit', -i.stock, catatan: 'Bahan dihapus', stokSesudah: 0);
    // Penanda hapus bahan (v0.62.0): penghapusan menyebar
    // ke perangkat lain dan tidak bangkit dari unggahan
    // perangkat lama.
    if (!_settings.bahanTerhapus.contains(i.id)) _settings.bahanTerhapus.add(i.id);
    LocalStore.saveSettings(_settings);
    _segarkanIngatanBahan();
    LocalStore.saveIngredients(_ingredients);
    _tandaiKotor('ingredients');
    _tandaiKotor('settings');
    _jadwalkanSinkron();
    if (mounted) tampilToast(context, 'Bahan "${i.name}" dihapus.', icon: Ikon.delete_outline);
  }

  // ---------- Pengaturan ----------
  /// Sidik jari tiap bagian pengaturan untuk cap ubah
  /// per bagian (v0.62.1).
  Map<String, String> _sidikBagianPengaturan() => {
        'profil': '${_settings.businessName}|${_settings.businessAddress}|${_settings.businessPhone}|${_settings.businessPhotoUrl}',
        'kategori': _settings.menuCategories.join(','),
        'persen': '${_settings.servicePercent}|${_settings.taxPercent}',
        'margin': '${_settings.batasMarginTipis}|${_settings.batasMarginCukup}|${_settings.targetMargin}',
        'dapur': '${_settings.kitchenEnabled}',
        'pin': _settings.pinHash,
      };

  void _settingChanged(void Function() apply) {
    final sebelum = _sidikBagianPengaturan();
    setState(apply);
    // Bagian yang benar-benar berubah diberi cap sekarang
    // (v0.62.1): gabungan pengaturan antar perangkat
    // dimenangkan cap bagian terbaru, perangkat basi/
    // contoh tidak menimpa profil usaha asli.
    final sesudah = _sidikBagianPengaturan();
    final cap = DateTime.now().toUtc().toIso8601String();
    for (final bagian in sesudah.keys) {
      if (sebelum[bagian] != sesudah[bagian]) _settings.diubahPadaBagian[bagian] = cap;
    }
    LocalStore.saveSettings(_settings);
    _tandaiKotor('settings');
    _aturTimerSinkron();
    _jadwalkanSinkron();
  }

  // ---------- Buka layar kelola ----------
  void _openKelolaMenu() {
    if (_kasirBiasa) return; // khusus Owner (v0.52.0)
    Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => KelolaMenuScreen(menus: _menus, onAdd: _addMenu, onChanged: _menuChanged, onDelete: _deleteMenu, ingredients: _ingredients),
        ),
      );
  }

  void _openKelolaStok() {
    if (_kasirBiasa) return; // khusus Owner (v0.52.0)
    Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => KelolaStokScreen(ingredients: _ingredients, onAdd: _addIngredient, onChanged: _ingredientChanged, onDelete: _deleteIngredient, onSatuanResepBerubah: _satuanResepBerubah),
        ),
      );
  }

  // ---------- Laporan & pemberitahuan ----------
  void _openRiwayat() => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => RiwayatScreen(
            transactions: _transactions,
            branchId: _settings.activeBranchId,
            branchName: _settings.activeBranch.name,
            onLihatStruk: _openStruk,
            onUbahStatusTx: _ubahStatusTx,
            bolehEkspor: _aksesPenuh,
            mintaPinOwner: _mintaPinOwnerUntukBatal,
          ),
        ),
      );

  /// Gerbang PIN Owner untuk Batal/Refund (v0.52.0): Owner
  /// yang login (atau belum ada akun sama sekali) langsung
  /// jalan seperti sebelumnya. Kasir biasa wajib PIN akun
  /// Owner mana pun saat itu juga; PIN salah = ditolak,
  /// transaksi tidak berubah. Ada akun tapi tidak ada Owner
  /// (data lama sebelum role) = ditolak dengan pesan meminta
  /// Owner membuat akun Owner.
  Future<bool> _mintaPinOwnerUntukBatal() async {
    if (_aksesPenuh) return true;
    if (!adaOwnerAkun(_kasir)) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Belum Ada Akun Owner'),
          content: Text(
            'Batal atau refund transaksi khusus Owner, tapi belum ada akun Owner yang terdaftar. '
            'Minta pemilik membuat akun Owner di Pengaturan → Kelola Kasir, lalu coba lagi.',
            style: AppText.body,
          ),
          actions: [
            PrimaryButton(label: 'Mengerti', onPressed: () => Navigator.of(ctx).pop()),
          ],
        ),
      );
      return false;
    }
    return showPinOwnerDialog(context, cocok: (h) => pinOwnerCocok(_kasir, h));
  }

  /// Batal/Refund transaksi (v0.23.0, diminta Adnan): status
  /// diganti (transaksi tidak dihitung lagi di omzet/laporan
  /// mana pun — semua penghitung hanya membaca yang 'Lunas')
  /// dan stok bahan dari resep pesanan ini DIKEMBALIKAN,
  /// kebalikan dari potongan saat _checkout. Mutasi jenis
  /// 'batal' mencatat pengembaliannya. Transaksi lama tanpa
  /// rincian pesanan tidak bisa mengembalikan stok — dialog
  /// konfirmasinya sudah menyebut itu.
  void _ubahStatusTx(TxRecord tx, String statusBaru) {
    final kunci = tx.uuid.isNotEmpty ? tx.uuid : tx.id;
    final i = _transactions.indexWhere((t) => (t.uuid.isNotEmpty ? t.uuid : t.id) == kunci);
    if (i < 0) return;
    final lama = _transactions[i];
    if (lama.status != 'Lunas') return;
    setState(() {
      _transactions[i] = lama.denganStatus(statusBaru);
      if (lama.lines.isNotEmpty) {
        final kebutuhan = <String, double>{};
        for (final l in lama.lines) {
          final menu = _menus.where((m) => m.name == l.nama).firstOrNull;
          if (menu == null) continue;
          // Stok kembali memakai resep varian yang TERJUAL
          // (v0.40.0): nama varian dibaca dari keterangan
          // baris — teks lama/'Reguler' jatuh ke resep dasar.
          kebutuhanBahan(menu, _menus, ingredients: _ingredients, namaVarian: namaVarianDariTeks(l.keterangan)).forEach((idBahan, qty) {
            kebutuhan[idBahan] = (kebutuhan[idBahan] ?? 0) + qty * l.qty;
          });
        }
        for (final ing in _ingredients) {
          final kembali = kebutuhan[ing.id];
          if (kembali != null && kembali > 0) {
            ing.stock += kembali;
            _catatMutasi(ing, 'batal', kembali, catatan: 'Stok kembali — ${lama.id} ${statusBaru == 'Refund' ? 'direfund' : 'dibatalkan'}');
          }
        }
      }
    });
    LocalStore.saveTransactions(_transactions);
    LocalStore.saveIngredients(_ingredients);
    _tandaiKotor('transactions');
    _tandaiKotor('ingredients');
    _jadwalkanSinkron();
    _periksaStokNotifikasi();
    if (mounted) {
      tampilToast(
        context,
        statusBaru == 'Refund' ? 'Transaksi ${lama.id} sudah direfund.' : 'Transaksi ${lama.id} sudah dibatalkan.',
        icon: statusBaru == 'Refund' ? Ikon.undo : Ikon.block_outlined,
      );
    }
  }

  /// Transaksi terakhir yang dibuat _checkout — target
  /// tombol Cetak Struk di dialog sesudah bayar (v0.33.0).
  /// Referensi objek disimpan (bukan indeks daftar) supaya
  /// tetap benar walau daftar transaksi diganti sinkron.
  TxRecord? _txTerakhirCheckout;

  /// Cetak struk untuk transaksi yang baru saja dibayar.
  Future<String?> _cetakStrukTerakhir() {
    final tx = _txTerakhirCheckout;
    if (tx == null) return Future.value('Belum ada transaksi yang bisa dicetak.');
    return _cetakStruk(tx);
  }

  // ---------- Struk & printer (v0.15.0) ----------

  void _simpanDesainStruk(DesainStruk d) {
    setState(() => _desainStruk = d);
    LocalStore.saveStruk(d);
    _strukKotor = true;
    _extraBerubah();
  }

  void _openDesainStruk() {
    if (_kasirBiasa) return; // khusus Owner (v0.52.0)
    Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => DesainStrukScreen(
            awal: _desainStruk,
            namaUsaha: _settings.businessName,
            alamat: _settings.businessAddress,
            telepon: _settings.businessPhone,
            branchName: _settings.activeBranch.name,
            onSimpan: _simpanDesainStruk,
          ),
        ),
      );
  }

  /// Sambung/pilih printer untuk kasir biasa (v0.52.0):
  /// langsung ke pencarian printer, pilihan tersimpan ke
  /// desain struk yang sama — bagian desainnya sendiri
  /// khusus Owner dan tidak dibuka di sini.
  Future<void> _openPrinterKasir() async {
    final pilih = await Navigator.of(context).push<PrinterDipilih>(
      MaterialPageRoute(builder: (_) => const PrinterScreen()),
    );
    if (pilih == null || !mounted) return;
    final d = _desainStruk.salin()
      ..namaPrinter = pilih.nama
      ..idPrinter = pilih.id;
    _simpanDesainStruk(d);
    if (mounted) {
      tampilToast(context, 'Printer dipilih: ${pilih.nama.isEmpty ? pilih.id : pilih.nama}', icon: Ikon.print_outlined);
    }
  }

  Future<String?> _cetakStruk(TxRecord tx) {
    if (!_desainStruk.printerSiap) {
      return Future.value('Printer belum diatur. Buka Pengaturan → Struk & Printer untuk menghubungkan.');
    }
    final bytes = strukKeEscPos(
      susunStruk(
        tx: tx,
        desain: _desainStruk,
        namaUsaha: _settings.businessName,
        alamat: _settings.businessAddress,
        telepon: _settings.businessPhone,
        branchName: _settings.activeBranch.name,
      ),
      _desainStruk.lebarKarakter,
    );
    return PrinterTermal.cetak(_desainStruk.idPrinter, bytes);
  }

  /// Cetak LAPORAN TUTUP KASIR dari lembar sukses
  /// (v0.44.0): pipa yang sama dengan _cetakStruk —
  /// susun BarisStruk → ESC/POS → PrinterTermal, pesan
  /// jujur yang sama bila printer belum diatur.
  Future<String?> _cetakLaporanTutupKasir(SesiKasir sesi, RingkasanSesi ringkasan) {
    if (!_desainStruk.printerSiap) {
      return Future.value('Printer belum diatur. Buka Pengaturan → Struk & Printer untuk menghubungkan.');
    }
    final bytes = strukKeEscPos(
      susunLaporanTutupKasir(
        sesi: sesi,
        ringkasan: ringkasan,
        desain: _desainStruk,
        namaUsaha: _settings.businessName,
        alamat: _settings.businessAddress,
        telepon: _settings.businessPhone,
        branchName: _settings.activeBranch.name,
      ),
      _desainStruk.lebarKarakter,
    );
    return PrinterTermal.cetak(_desainStruk.idPrinter, bytes);
  }

  void _openStruk(TxRecord tx) => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => StrukScreen(
            tx: tx,
            desain: _desainStruk,
            namaUsaha: _settings.businessName,
            alamat: _settings.businessAddress,
            telepon: _settings.businessPhone,
            branchName: _settings.activeBranch.name,
            onCetak: () => _cetakStruk(tx),
            onEditDesain: _kasirBiasa ? null : _openDesainStruk,
          ),
        ),
      );

  void _openBulanan() {
    if (_kasirBiasa) return; // khusus Owner (v0.52.0)
    Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => LaporanBulananScreen(transactions: _transactions, branchId: _settings.activeBranchId)),
      );
  }

  void _openPajak() {
    if (_kasirBiasa) return; // khusus Owner (v0.52.0)
    Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => LaporanPajakScreen(transactions: _transactions, branchId: _settings.activeBranchId)),
      );
  }

  /// Laporan per kategori + per faktur (v0.62.0,
  /// permintaan klien): khusus Owner seperti laporan lain.
  void _openPerKategori() {
    if (_kasirBiasa) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LaporanPerKategoriScreen(
          transactions: _transactions,
          menus: _menus,
          branchId: _settings.activeBranchId,
          namaUsaha: _settings.businessName,
          alamatUsaha: _settings.businessAddress,
          teleponUsaha: _settings.businessPhone,
        ),
      ),
    );
  }

  void _openPerFaktur() {
    if (_kasirBiasa) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LaporanPerFakturScreen(
          transactions: _transactions,
          branchId: _settings.activeBranchId,
          namaUsaha: _settings.businessName,
          alamatUsaha: _settings.businessAddress,
          teleponUsaha: _settings.businessPhone,
        ),
      ),
    );
  }

  void _openLabaRugi() {
    if (_kasirBiasa) return; // khusus Owner (v0.52.0)
    Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => LabaRugiScreen(
            transactions: _transactions,
            menus: _menus,
            ingredients: _ingredients,
            expenses: _expenses,
            branchId: _settings.activeBranchId,
            branchName: _settings.activeBranch.name,
            onAddExpense: _addExpense,
            onEditExpense: _editExpense,
            onDeleteExpense: _deleteExpense,
            pemasukan: _pemasukan,
            mutasi: _mutasi,
          ),
        ),
      );
  }

  /// Halaman Pemasukan & Pengeluaran (v0.27.0): uang masuk
  /// (penjualan otomatis + pemasukan lain) dan uang keluar
  /// yang terbagi bahan baku (HPP) vs operasional.
  void _openKas() {
    if (_kasirBiasa) return; // khusus Owner (v0.52.0)
    Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => KasScreen(
            transactions: _transactions,
            expenses: _expenses,
            pemasukan: _pemasukan,
            mutasi: _mutasi,
            ingredients: _ingredients,
            branchId: _settings.activeBranchId,
            branchName: _settings.activeBranch.name,
            onAddExpense: _addExpense,
            onEditExpense: _editExpense,
            onDeleteExpense: _deleteExpense,
            onAddPemasukan: _addPemasukan,
            onEditPemasukan: _editPemasukan,
            onDeletePemasukan: _deletePemasukan,
          ),
        ),
      );
  }

  /// Halaman Pengeluaran (v0.57.0): kasir boleh mencatat
  /// pengeluaran sendiri tanpa membuka Kas penuh —
  /// pemasukan tetap khusus Owner lewat _openKas.
  void _openPengeluaran() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PengeluaranScreen(
          ambilExpenses: () => _expenses,
          branchId: _settings.activeBranchId,
          branchName: _settings.activeBranch.name,
          onAddExpense: _addExpense,
          onEditExpense: _editExpense,
          onDeleteExpense: _deleteExpense,
        ),
      ),
    );
  }

  // Daftar pemasukan/pengeluaran dimutasi DI TEMPAT (objek
  // daftarnya tidak diganti) supaya halaman Kas/Pengeluaran
  // yang sedang terbuka membaca isi terbaru sesudah
  // tambah/edit/hapus — kelas bug yang sama dengan daftar
  // kasir di v0.56.0.
  void _addPemasukan(Pemasukan p) {
    setState(() => _pemasukan.insert(0, p));
    LocalStore.savePemasukan(_pemasukan);
    _extraBerubah();
  }

  void _editPemasukan(Pemasukan p) {
    setState(() {
      final i = _pemasukan.indexWhere((x) => x.id == p.id);
      if (i >= 0) _pemasukan[i] = p;
    });
    LocalStore.savePemasukan(_pemasukan);
    _extraBerubah();
  }

  void _deletePemasukan(Pemasukan p) {
    setState(() => _pemasukan.removeWhere((x) => x.id == p.id));
    LocalStore.savePemasukan(_pemasukan);
    _extraBerubah();
  }

  void _addExpense(Pengeluaran e) {
    // Ditambah lagi sesudah pernah dihapus: penanda
    // hapusnya dicabut lokal (v0.62.2).
    if (_settings.pengeluaranTerhapus.remove(e.id)) LocalStore.saveSettings(_settings);
    // Cap pencatat dari akun yang sedang login (v0.57.0).
    final tercatat = e.dicatatOleh.isEmpty ? e.salin(dicatatOleh: _kasirLogin?.nama ?? '') : e;
    setState(() => _expenses.insert(0, tercatat));
    LocalStore.saveExpenses(_expenses);
    _extraBerubah();
  }

  void _editExpense(Pengeluaran e) {
    if (_settings.pengeluaranTerhapus.remove(e.id)) LocalStore.saveSettings(_settings);
    setState(() {
      final i = _expenses.indexWhere((x) => x.id == e.id);
      // Pencatat asal tidak diganti edit (v0.57.0) — diambil
      // dari daftar terbaru, bukan dari lembar yang mungkin basi.
      if (i >= 0) _expenses[i] = e.salin(dicatatOleh: _expenses[i].dicatatOleh);
    });
    LocalStore.saveExpenses(_expenses);
    _extraBerubah();
  }

  void _deleteExpense(Pengeluaran e) {
    setState(() => _expenses.removeWhere((x) => x.id == e.id));
    // Penanda hapus dua lapis (v0.62.2): penghapusan
    // menyebar dan tidak bangkit dari salinan perangkat
    // lama/basi — Grab Barang klien "ada terus".
    if (!_settings.pengeluaranTerhapus.contains(e.id)) _settings.pengeluaranTerhapus.add(e.id);
    LocalStore.saveSettings(_settings);
    _tandaiKotor('settings');
    LocalStore.saveExpenses(_expenses);
    _extraBerubah();
    if (mounted) tampilToast(context, 'Pengeluaran ${e.kategori} ${rupiah(e.jumlah)} dihapus.', icon: Ikon.delete_outline);
  }

  // ---------- Hutang & Promo: simpan lokal ----------

  void _addHutang(Hutang h) {
    setState(() => _hutang = [h, ..._hutang]);
    LocalStore.saveHutang(_hutang);
    _extraBerubah();
  }

  void _editHutang(Hutang h) {
    setState(() => _hutang = [for (final x in _hutang) x.id == h.id ? h : x]);
    LocalStore.saveHutang(_hutang);
    _extraBerubah();
  }

  void _deleteHutang(Hutang h) {
    setState(() => _hutang = _hutang.where((x) => x.id != h.id).toList());
    LocalStore.saveHutang(_hutang);
    _extraBerubah();
  }

  void _addPromo(Promo p) {
    setState(() => _promos = [p, ..._promos]);
    LocalStore.savePromos(_promos);
    _extraBerubah();
  }

  void _editPromo(Promo p) {
    setState(() => _promos = [for (final x in _promos) x.id == p.id ? p : x]);
    LocalStore.savePromos(_promos);
    _extraBerubah();
  }

  void _deletePromo(Promo p) {
    setState(() => _promos = _promos.where((x) => x.id != p.id).toList());
    LocalStore.savePromos(_promos);
    _extraBerubah();
  }

  // ---------- Pembuka laporan baru (v0.11.0) ----------

  void _openNeraca() {
    if (_kasirBiasa) return; // khusus Owner (v0.52.0)
    Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => NeracaScreen(
            transactions: _transactions,
            menus: _menus,
            ingredients: _ingredients,
            expenses: _expenses,
            hutang: _hutang,
            branchId: _settings.activeBranchId,
            branchName: _settings.activeBranch.name,
            mutasi: _mutasi,
          ),
        ),
      );
  }

  void _openArusKas() {
    if (_kasirBiasa) return; // khusus Owner (v0.52.0)
    Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ArusKasScreen(
            transactions: _transactions,
            expenses: _expenses,
            mutasi: _mutasi,
            ingredients: _ingredients,
            hutang: _hutang,
            branchId: _settings.activeBranchId,
            branchName: _settings.activeBranch.name,
            pemasukan: _pemasukan,
          ),
        ),
      );
  }

  void _openArusStok() {
    if (_kasirBiasa) return; // khusus Owner (v0.52.0)
    Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => ArusStokScreen(mutasi: _mutasi)),
      );
  }

  void _openPersediaan() {
    if (_kasirBiasa) return; // khusus Owner (v0.52.0)
    Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => PersediaanScreen(ingredients: _ingredients, mutasi: _mutasi)),
      );
  }

  void _openPembelian() {
    if (_kasirBiasa) return; // khusus Owner (v0.52.0)
    Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => PembelianScreen(mutasi: _mutasi, ingredients: _ingredients)),
      );
  }

  void _openHutang() {
    if (_kasirBiasa) return; // khusus Owner (v0.52.0)
    Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => HutangScreen(
            hutang: _hutang,
            branchId: _settings.activeBranchId,
            branchName: _settings.activeBranch.name,
            onAdd: _addHutang,
            onEdit: _editHutang,
            onDelete: _deleteHutang,
          ),
        ),
      );
  }

  void _openPromo() {
    if (_kasirBiasa) return; // khusus Owner (v0.52.0)
    Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PromoScreen(
            promos: _promos,
            transactions: _transactions,
            onAdd: _addPromo,
            onEdit: _editPromo,
            onDelete: _deletePromo,
          ),
        ),
      );
  }

  // ---------- Pembuka laporan v0.15.0 ----------

  void _openMarginTipis() {
    if (_kasirBiasa) return; // khusus Owner (v0.52.0)
    Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => MarginTipisScreen(
            menus: _menus,
            ingredients: _ingredients,
            transactions: _transactions,
            branchId: _settings.activeBranchId,
            branchName: _settings.activeBranch.name,
            batasTipis: _settings.batasMarginTipis,
            batasCukup: _settings.batasMarginCukup,
          ),
        ),
      );
  }

  void _openPengunjung() {
    if (_kasirBiasa) return; // khusus Owner (v0.52.0)
    Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PengunjungScreen(
            transactions: _transactions,
            branchId: _settings.activeBranchId,
            branchName: _settings.activeBranch.name,
          ),
        ),
      );
  }

  // ---------- Sesi Kasir (v0.15.0) ----------

  void _bukaSesi(String namaKasir, int modalAwal) {
    // Satu sesi terbuka per cabang (v0.46.0): membuka lagi
    // saat masih ada yang terbuka TIDAK membuat sesi baru —
    // cegah tumpukan sesi dari ketuk ganda / dua perangkat.
    if (_sesiTerbuka != null) return;
    // Login kasir aktif (v0.50.0): nama + id sesi terkunci
    // ke kasir yang login, apa pun yang dikirim halaman
    // Buka Kasir.
    final s = SesiKasir(
      branchId: _settings.activeBranchId,
      dibukaPada: DateTime.now(),
      modalAwal: modalAwal,
      namaKasir: _kasirLogin?.nama ?? namaKasir,
      kasirId: _kasirLogin?.id,
      perangkatBuka: _namaPerangkat,
    );
    setState(() => _sesi = [s, ..._sesi]);
    LocalStore.saveSesi(_sesi);
    _extraBerubah();
  }

  /// Tutup sesi (v0.55.0): dicari ULANG berdasarkan id di
  /// daftar terbaru, bukan objek yang dipegang lembar
  /// Tutup Kasir. Kejadian video 19 Des: sinkron mengganti
  /// daftar sesi selagi lembar terbuka, penutupan mengubah
  /// objek yatim, lembar sukses muncul tapi sesi tetap
  /// terbuka. Mengembalikan true hanya bila sesi di
  /// daftar benar-benar tertutup oleh panggilan ini;
  /// false = sudah tertutup (mis. dari perangkat lain),
  /// tidak ada yang diubah.
  bool _tutupSesi(SesiKasir s, int tunaiFisik, int pengeluaranLaci, int potonganQris, String catatan) {
    final target = _sesi.where((x) => x.id == s.id).firstOrNull;
    if (target == null || !target.terbuka) return false;
    setState(() {
      target.ditutupPada = DateTime.now();
      target.tunaiFisik = tunaiFisik;
      target.pengeluaranLaci = pengeluaranLaci;
      target.potonganQris = potonganQris;
      target.catatan = catatan;
      // Siapa yang menutup (v0.50.0): kasir yang sedang
      // login — boleh beda orang dari yang membuka.
      target.ditutupOleh = _kasirLogin?.nama;
      // Dari perangkat mana ditutup (v0.55.0).
      target.perangkatTutup = _namaPerangkat;
    });
    LocalStore.saveSesi(_sesi);
    _extraBerubah();
    return true;
  }

  /// Satu cabang hanya boleh punya SATU sesi terbuka
  /// (v0.46.0). Sesi ganda lahir dari dua perangkat yang
  /// membuka kasir hampir bersamaan sebelum sempat sinkron
  /// (kejadian nyata 8 Des 2026: dua sesi beda 9 detik, plus
  /// satu sesi 17 Nov yang tidak pernah tertutup) — dan
  /// membuat Tutup Kasir terasa "tidak bisa": yang tertutup
  /// selalu sesi yang satu, sesi berikutnya langsung naik
  /// jadi terbuka. Yang dibuka PALING DULU bertahan; sisanya
  /// ditutup otomatis dengan jendela kosong (ditutup pada
  /// jam bukanya sendiri) supaya penjualan tidak terhitung
  /// dobel — semua penjualan tetap masuk sesi yang bertahan.
  /// Mengembalikan true bila ada yang dirapikan.
  bool _rapikanSesiGanda() {
    var berubah = false;
    final sudahAda = <String>{};
    final urut = [..._sesi]..sort((a, b) => a.dibukaPada.compareTo(b.dibukaPada));
    for (final s in urut) {
      if (!s.terbuka) continue;
      if (sudahAda.contains(s.branchId)) {
        s.ditutupPada = s.dibukaPada;
        if (s.catatan.isEmpty) s.catatan = 'Ditutup otomatis — sesi ganda';
        berubah = true;
      } else {
        sudahAda.add(s.branchId);
      }
    }
    return berubah;
  }

  /// Tombol Tutup Kasir langsung dari halaman Kasir
  /// (v0.42.0): lembar yang sama dengan di halaman Sesi
  /// Kasir, tanpa kasir harus pindah halaman dulu.
  void _tutupKasirDariKasir() {
    final s = _sesiTerbuka;
    if (s == null) return;
    showTutupKasirSheet(
      context,
      sesi: s,
      ringkasan: ringkasSesi(sesi: s, transactions: _transactions, expenses: _expenses),
      onTutup: (f, l, p, c) => _tutupSesi(s, f, l, p, c),
      onCetakLaporan: _cetakLaporanTutupKasir,
    );
  }

  /// Tombol "Buka" di pita halaman Kasir (v0.43.0): dialog
  /// Buka Kasir yang sama dengan di halaman Sesi Kasir,
  /// langsung di tempat — tautan di dalam dialog membuka
  /// halaman Sesi Kasir.
  void _bukaKasirDariKasir() {
    showBukaKasirDialog(
      context,
      onBuka: _bukaSesi,
      onLihatSesi: _openSesiKasir,
      namaTerkunci: _kasirLogin?.nama,
    );
  }

  void _openSesiKasir() => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => SesiKasirScreen(
            sesi: _sesi,
            transactions: _transactions,
            expenses: _expenses,
            branchId: _settings.activeBranchId,
            branchName: _settings.activeBranch.name,
            onBuka: _bukaSesi,
            onTutup: _tutupSesi,
            onCetakLaporan: _cetakLaporanTutupKasir,
            namaKasirLogin: _kasirLogin?.nama,
          ),
        ),
      );

  // ---------- Login kasir PIN (v0.50.0) ----------

  /// Login berhasil dari layar login: kasir dipegang shell
  /// selama aplikasi jalan, lalu pengingat tutup kasir
  /// diperiksa (sesi kemarin yang menggantung dimunculkan
  /// ke kasir yang baru masuk shift).
  void _kasirMasuk(AkunKasir k) {
    setState(() {
      _kasirLogin = k;
      // Ganti akun Owner→Kasir saat sedang di halaman khusus
      // Owner (v0.52.0): langsung pulang ke Beranda, hak
      // mengikuti akun yang baru login tanpa restart.
      if (!k.isOwner && _halamanKhususOwner.contains(_index)) _index = 0;
    });
    _jadwalkanPengingatTutupKasir();
  }

  /// Pengaman tanpa Owner (v0.53.0): ada akun tapi tidak
  /// ada yang peran Owner (kejadian nyata 2026-12-18: dua
  /// akun dibuat sebelum role ada, dua-duanya terbaca
  /// Kasir, aplikasi terkunci dari pengaturan). Dari layar
  /// login satu akun bisa ditetapkan jadi Owner sesudah
  /// membuktikan PIN akun itu / PIN pemilik lama — di sini
  /// perannya dinaikkan, disimpan, disinkronkan, lalu
  /// langsung masuk sebagai akun itu.
  void _jadikanOwner(AkunKasir k) {
    setState(() => k.peran = AkunKasir.peranOwner);
    LocalStore.saveKasir(_kasir);
    _extraBerubah();
    // Jalan darurat tanpa Owner: tetap dicatat masuk
    // (v0.55.0), tanpa penolakan SSO.
    _catatMasuk(k);
    _kasirMasuk(k);
  }

  /// Masuk Superadmin (v0.56.0): PIN tersembunyi sudah
  /// terbukti di layar login. Akun sintetis di luar daftar
  /// kasir, hak di atas Owner, bebas aturan satu perangkat
  /// (tidak diperiksa SSO dan tidak menghalangi akun
  /// biasa), tapi tetap tercatat di catatan login
  /// perangkat supaya jejaknya jujur di halaman log.
  void _superadminMasuk() {
    final s = akunSuperadmin();
    _catatMasuk(s);
    _kasirMasuk(s);
  }

  // ---------- SSO satu akun satu perangkat (v0.55.0) ----------

  /// Buat catatan login aktif untuk [k] di perangkat ini
  /// + jadwalkan sinkron. Catatan aktif lama akun yang
  /// sama di perangkat ini ditutup dulu (masuk lagi
  /// sesudah aplikasi ditutup paksa tidak menumpuk).
  void _catatMasuk(AkunKasir k) {
    final sekarang = DateTime.now();
    for (final c in _loginPerangkat) {
      if (c.aktif && c.akunId == k.id && c.deviceId == _deviceId) {
        c.keluarPada = sekarang;
        c.caraKeluar = 'sendiri';
      }
      // Catatan aktif kedaluwarsa (>24 jam tanpa detak)
      // akun ini di perangkat lain ditandai selesai supaya
      // log-nya jujur dan tidak menghalangi lagi.
      if (c.aktif && c.akunId == k.id && c.deviceId != _deviceId && sekarang.difference(c.terakhirAktif) > batasKedaluwarsaLogin) {
        c.keluarPada = c.terakhirAktif;
        c.caraKeluar = 'kedaluwarsa';
      }
    }
    final catatan = CatatanLogin(
      akunId: k.id,
      namaAkun: k.nama,
      deviceId: _deviceId,
      namaPerangkat: _namaPerangkat,
      masukPada: sekarang,
    );
    _loginPerangkat = [catatan, ..._loginPerangkat];
    _catatanSayaId = catatan.id;
    LocalStore.saveLoginPerangkat(_loginPerangkat);
    _extraBerubah();
  }

  /// Tutup catatan login jalan aplikasi ini (keluar akun /
  /// Ganti Kasir / keluar usaha): akun bebas dipakai
  /// perangkat lain begitu catatan ini tersinkron.
  void _tutupCatatanSaya(String cara) {
    final sekarang = DateTime.now();
    var berubah = false;
    for (final c in _loginPerangkat) {
      if (c.aktif && (c.id == _catatanSayaId || (c.deviceId == _deviceId && c.akunId == _kasirLogin?.id))) {
        c.keluarPada = sekarang;
        c.caraKeluar = cara;
        berubah = true;
      }
    }
    _catatanSayaId = null;
    if (berubah) {
      LocalStore.saveLoginPerangkat(_loginPerangkat);
      _extraBerubah();
    }
  }

  /// Pemeriksaan SSO sebelum masuk (v0.55.0): tarik
  /// catatan segar dari awan (batas singkat di sync.dart);
  /// awan tak terjangkau → pakai catatan terakhir yang
  /// diketahui perangkat ini. Akun dipegang perangkat
  /// lain = ditolak dengan pesan jelas; bebas / dipegang
  /// perangkat ini / kedaluwarsa = catatan dibuat, boleh
  /// masuk. Penjualan perangkat yang sudah login tidak
  /// pernah terblokir pemeriksaan ini.
  Future<String?> _periksaMasukKasir(AkunKasir k) async {
    if (_cloudAktif) {
      final segar = await tarikCatatanLoginSegar(_settings);
      if (segar != null && mounted) {
        setState(() => _loginPerangkat = gabungCatatanLogin(_loginPerangkat, segar));
        LocalStore.saveLoginPerangkat(_loginPerangkat);
        // Salinan segar ikut masuk potret supaya tidak
        // terlihat "kotor" dan ter-upsert ulang menimpa
        // perubahan yang lebih baru (mis. keluar paksa
        // Owner yang terjadi sesudah tarikan ini).
        final snap = _ekstraSnapshot;
        if (snap != null) {
          _ekstraSnapshot = DataEkstra(
            promos: snap.promos,
            expenses: snap.expenses,
            hutang: snap.hutang,
            mutasi: snap.mutasi,
            sesi: snap.sesi,
            dapur: snap.dapur,
            pemasukan: snap.pemasukan,
            kasir: snap.kasir,
            loginPerangkat: gabungCatatanLogin(snap.loginPerangkat, segar),
            struk: snap.struk,
            draft: snap.draft,
          );
          _simpanMetaSinkron();
        }
      }
    }
    final tolak = alasanTolakMasukAkun(_loginPerangkat, akun: k, deviceId: _deviceId, sekarang: DateTime.now());
    if (tolak != null) return tolak;
    _catatMasuk(k);
    return null;
  }

  /// Keluarkan paksa satu catatan aktif (khusus Owner,
  /// dari halaman log): akun bebas seketika; perangkat
  /// korban keluar sendiri saat sinkron berikutnya.
  void _keluarkanPaksa(CatatanLogin c) {
    if (_kasirBiasa) return;
    final target = _loginPerangkat.where((x) => x.id == c.id).firstOrNull;
    if (target == null || !target.aktif) return;
    // Catatan Superadmin hanya bisa dikeluarkan Superadmin
    // sendiri (v0.56.0) — Owner tidak mengeluarkan yang di
    // atasnya.
    if (target.akunId == idSuperadmin && !(_kasirLogin?.isSuperadmin ?? false)) return;
    setState(() {
      target.keluarPada = DateTime.now();
      target.caraKeluar = 'owner';
    });
    LocalStore.saveLoginPerangkat(_loginPerangkat);
    _extraBerubah();
  }

  /// Ganti nama perangkat ini (halaman log Owner): nama
  /// baru dipakai catatan login + sesi berikutnya, dan
  /// catatan aktif perangkat ini ikut diperbarui.
  void _gantiNamaPerangkat(String nama) {
    setState(() => _namaPerangkat = nama);
    LocalStore.saveNamaPerangkat(nama);
    var berubah = false;
    for (final c in _loginPerangkat) {
      if (c.aktif && c.deviceId == _deviceId && c.namaPerangkat != nama) {
        c.namaPerangkat = nama;
        berubah = true;
      }
    }
    if (berubah) {
      LocalStore.saveLoginPerangkat(_loginPerangkat);
      _extraBerubah();
    }
  }

  /// Detak jantung catatan login (v0.55.0): terakhirAktif
  /// diperbarui mengikuti sinkron, dihemat hanya bila
  /// sudah >5 menit supaya baris tidak dibanjiri upsert.
  /// Dipanggil di awal _syncNow sebelum potret diambil,
  /// jadi detak ikut terkirim pada sinkron yang sama.
  void _detakJantungLogin() {
    if (_kasirLogin == null || _catatanSayaId == null) return;
    final saya = _loginPerangkat.where((c) => c.id == _catatanSayaId).firstOrNull;
    if (saya == null || !saya.aktif) return;
    final sekarang = DateTime.now();
    if (sekarang.difference(saya.terakhirAktif) <= const Duration(minutes: 5)) return;
    saya.terakhirAktif = sekarang;
    saya.namaPerangkat = _namaPerangkat;
    LocalStore.saveLoginPerangkat(_loginPerangkat);
  }

  /// Buka Perangkat & Log Masuk (khusus Owner, v0.55.0).
  void _openPerangkatLog() {
    if (_kasirBiasa) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PerangkatLogScreen(
          catatan: _loginPerangkat,
          deviceId: _deviceId,
          namaPerangkat: _namaPerangkat,
          akunLoginId: _kasirLogin?.id,
          onKeluarkan: _keluarkanPaksa,
          onGantiNamaPerangkat: _gantiNamaPerangkat,
        ),
      ),
    );
  }

  /// Ganti Kasir (drawer/sidebar): kembali ke layar login
  /// TANPA menutup sesi yang sedang terbuka — sesi tetap
  /// jalan, kasir berikutnya yang memegangnya. Pengingat
  /// tutup kasir boleh tampil lagi untuk kasir yang baru.
  void _gantiKasir() {
    // Keluar akun membebaskan akun untuk perangkat lain
    // (v0.55.0): catatan ditutup + disinkronkan.
    _tutupCatatanSaya('sendiri');
    setState(() {
      _kasirLogin = null;
      _pengingatSudahTampil = false;
    });
  }

  /// Simpan daftar kasir sesudah tambah/ubah/hapus dari
  /// halaman Kelola Kasir: lokal + jadwal sinkron (sublist
  /// ekstra 'kasir' ikut dirty-ID merge).
  void _kasirBerubah() {
    setState(() {});
    LocalStore.saveKasir(_kasir);
    _extraBerubah();
  }

  void _tambahKasir(AkunKasir k) {
    // Akun pertama wajib Owner (v0.52.0) — pagar kedua di
    // shell, UI Kelola Kasir sudah memaksanya lebih dulu.
    if (_kasir.isEmpty) k.peran = AkunKasir.peranOwner;
    // Mutasi di tempat: halaman Kelola Kasir memegang
    // referensi daftar yang sama.
    _kasir.add(k);
    _kasirBerubah();
  }

  void _ubahKasir(AkunKasir k) {
    // Terapkan berdasarkan id ke daftar terbaru (v0.56.0):
    // formulir bisa memegang objek lama bila sinkron
    // mengganti isi daftar selagi formulir terbuka.
    final target = _kasir.where((x) => x.id == k.id).firstOrNull;
    if (target != null && !identical(target, k)) {
      target.nama = k.nama;
      target.peran = k.peran;
      target.pinHash = k.pinHash;
    }
    // Kasir yang sedang login ikut nama/peran barunya; bila
    // diturunkan jadi kasir saat di halaman khusus Owner,
    // pulang ke Beranda (v0.52.0).
    if (_kasirLogin?.id == k.id) {
      _kasirLogin = target ?? k;
      if (!k.isOwner && _halamanKhususOwner.contains(_index)) _index = 0;
    }
    _kasirBerubah();
  }

  void _hapusKasir(AkunKasir k) {
    // Pagar shell (v0.52.0): Owner terakhir & akun yang
    // sedang login tidak bisa dihapus — UI sudah menolak
    // lebih dulu dengan pesan, ini jaring pengamannya.
    if (alasanTolakHapusAkun(_kasir, k, loginId: _kasirLogin?.id, olehSuperadmin: _kasirLogin?.isSuperadmin ?? false) != null) return;
    _kasir.removeWhere((x) => x.id == k.id);
    // Yang dihapus sedang login di perangkat ini → keluar
    // ke layar login (atau tanpa login bila daftar kosong).
    if (_kasirLogin?.id == k.id) {
      _tutupCatatanSaya('sendiri');
      _kasirLogin = null;
    }
    _kasirBerubah();
  }

  /// Buka Kelola Kasir dari Pengaturan. Bila PIN pemilik
  /// terpasang, minta PIN pemilik dulu (gerbang yang sama
  /// dengan gerbang kasir) — daftar kasir + PIN-nya urusan
  /// pemilik, bukan kasir yang sedang bertugas.
  void _openWarnaTema() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => WarnaTemaScreen(
          warnaTema: _settings.warnaTema,
          gelapEfektif: AppColors.gelap,
          onChanged: (peta) {
            _settingChanged(() => _settings.warnaTema = peta);
            widget.onWarnaTema(peta);
          },
        ),
      ),
    );
  }

  void _openKelolaKasir() {
    if (_kasirBiasa) return; // kelola akun khusus Owner (v0.52.0)
    void buka() => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => KelolaKasirScreen(
              kasir: _kasir,
              onTambah: _tambahKasir,
              onUbah: _ubahKasir,
              onHapus: _hapusKasir,
              akunLoginId: _kasirLogin?.id,
              olehSuperadmin: _kasirLogin?.isSuperadmin ?? false,
            ),
          ),
        );
    // Sudah ada akun: login Owner yang menentukan hak
    // (v0.52.0), gerbang PIN pemilik lama tidak ditanya lagi.
    // Tanpa akun: perilaku lama persis (PIN pemilik bila ada).
    if (_settings.pinHash.isEmpty || (_kasirLogin?.isOwner ?? false)) {
      buka();
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (ctx) => Scaffold(
          appBar: AppBar(title: const Text('Kelola Kasir')),
          body: PinGateScreen(
            pinHash: _settings.pinHash,
            businessName: _settings.businessName,
            judul: 'Khusus Pemilik',
            petunjuk: 'Masukkan PIN pemilik untuk mengelola kasir',
            onUnlock: () {
              Navigator.of(ctx).pop();
              buka();
            },
          ),
        ),
      ),
    );
  }

  /// Jadwalkan pemeriksaan pengingat tutup kasir sesudah
  /// frame ini (dipanggil sesudah muat, sesudah splash,
  /// sesudah login, dan sesudah sinkron diterapkan — sesi
  /// menggantung bisa baru tiba dari awan).
  void _jadwalkanPengingatTutupKasir() {
    WidgetsBinding.instance.addPostFrameCallback((_) => _tampilkanPengingatTutupKasir());
  }

  /// Pengingat tutup kasir (v0.50.0): sesi terbuka di cabang
  /// aktif yang dibuka pada hari kalender SEBELUMNYA
  /// dimunculkan menonjol sekali per jalan aplikasi (atau
  /// per login). Sesi yang dibuka hari ini tidak memicu.
  /// Penjualan tidak pernah diblokir pengingat ini.
  void _tampilkanPengingatTutupKasir() {
    if (!mounted || _pengingatSudahTampil) return;
    if (!_ready || !_splashSelesai || !_settings.onboarded) return;
    // Masih di layar login → tunggu kasir masuk dulu;
    // _kasirMasuk menjadwalkan pemeriksaan lagi.
    if (_kasir.isNotEmpty && _kasirLogin == null) return;
    // Ada halaman/lembar lain di atas shell → jangan
    // menumpuk; pemeriksaan berikutnya (sinkron/login/
    // aplikasi dibuka lagi) akan memunculkannya.
    if (ModalRoute.of(context)?.isCurrent != true) return;
    final s = _sesiTerbuka;
    if (s == null) return;
    final sekarang = DateTime.now();
    final hariIni = DateTime(sekarang.year, sekarang.month, sekarang.day);
    final hariBuka = DateTime(s.dibukaPada.year, s.dibukaPada.month, s.dibukaPada.day);
    if (!hariBuka.isBefore(hariIni)) return;
    _pengingatSudahTampil = true;
    showPengingatTutupKasirSheet(
      context,
      sesi: s,
      ringkasan: ringkasSesi(sesi: s, transactions: _transactions, expenses: _expenses),
      onTutupSekarang: () => showTutupKasirSheet(
        context,
        sesi: s,
        ringkasan: ringkasSesi(sesi: s, transactions: _transactions, expenses: _expenses),
        onTutup: (f, l, p, c) => _tutupSesi(s, f, l, p, c),
        onCetakLaporan: _cetakLaporanTutupKasir,
      ),
      onNanti: () {},
    );
  }

  /// Akhiri episode pemberitahuan: kunci dicabut dari daftar
  /// aktif, sehingga keadaan yang sama BOLEH memberitahu lagi
  /// bila benar-benar terjadi lagi dari awal (stok pulih lalu
  /// habis lagi; sinkron berhasil lalu gagal lagi).
  void _akhiriEpisodeNotif(String kunci) {
    if (_kunciNotifAktif.remove(kunci)) {
      LocalStore.saveKunciNotif(_kunciNotifAktif);
    }
  }

  /// Tambah pemberitahuan tersimpan. Satu kunci = satu
  /// pemberitahuan per EPISODE keadaan — dibaca atau belum.
  /// (Perbaikan v0.14.3, keluhan Adnan 2026-11-17: pemberitahuan
  /// yang sudah dibaca muncul lagi sebagai belum dibaca sesudah
  /// refresh. Sebabnya penjaga lama hanya menolak bila salinan
  /// BELUM dibaca masih ada; salinan yang sudah dibaca tidak
  /// menghalangi, jadi setiap pemeriksaan ulang — mis. sinkron
  /// sesudah tarik-refresh — melahirkan salinan baru.)
  void _tambahNotifikasi({required String jenis, required String judul, required String isi, required String kunci}) {
    if (_kunciNotifAktif.contains(kunci)) return;
    if (_notifications.any((n) => n.kunci == kunci && !n.dibaca)) return;
    _notifications.insert(
      0,
      AppNotification(
        id: 'n${DateTime.now().millisecondsSinceEpoch}-$kunci',
        judul: judul,
        isi: isi,
        waktu: DateTime.now(),
        jenis: jenis,
        kunci: kunci,
      ),
    );
    if (_notifications.length > 60) _notifications.removeRange(60, _notifications.length);
    _kunciNotifAktif.add(kunci);
    LocalStore.saveKunciNotif(_kunciNotifAktif);
    LocalStore.saveNotifications(_notifications);
    if (mounted) setState(() {});
  }

  /// Periksa stok: bahan yang masuk keadaan kritis/habis
  /// melahirkan pemberitahuan (dijaga kunci per bahan+keadaan).
  void _periksaStokNotifikasi() {
    for (final i in _ingredients) {
      // Episode berakhir untuk keadaan yang sudah tidak
      // berlaku: bahan pulih → kunci habis & kritis bebas;
      // bahan kritis → kunci habis bebas (dan sebaliknya).
      if (i.status != StockStatus.habis) _akhiriEpisodeNotif('stok-${i.id}-habis');
      if (i.status != StockStatus.kritis) _akhiriEpisodeNotif('stok-${i.id}-kritis');
      if (i.status == StockStatus.habis) {
        _tambahNotifikasi(
          jenis: 'stok',
          judul: 'Stok habis: ${i.name}',
          isi: 'Sisa ${stockText(i.stock)} ${i.unit} — segera pesan lagi supaya menu tetap bisa dijual.',
          kunci: 'stok-${i.id}-habis',
        );
      } else if (i.status == StockStatus.kritis) {
        _tambahNotifikasi(
          jenis: 'stok',
          judul: 'Stok kritis: ${i.name}',
          isi: 'Sisa ${stockText(i.stock)} ${i.unit}, di bawah batas minimum ${stockText(i.minStock)} ${i.unit}. Siapkan pesanan pembelian.',
          kunci: 'stok-${i.id}-kritis',
        );
      }
    }
  }

  void _openNotices() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => NotifikasiScreen(notifications: _notifications, onTandaiSemuaDibaca: _tandaiSemuaDibaca, onTapNotification: _bukaDariNotifikasi),
      ),
    );
  }

  /// v0.10.8 (permintaan Adnan 2026-11-15 22:38): ketukan pada
  /// pemberitahuan MEMBUKA tujuannya — stok → halaman Stok
  /// Bahan tersaring ke bahan itu, sinkron → Status
  /// Sinkronisasi, info pembaruan → mulai memperbarui.
  /// Pemberitahuan yang diketuk ditandai terbaca.
  void _bukaDariNotifikasi(AppNotification n) {
    if (!n.dibaca) {
      n.dibaca = true;
      LocalStore.saveNotifications(_notifications);
      setState(() {});
    }
    if (n.jenis == 'stok') {
      var id = n.kunci;
      if (id.startsWith('stok-')) id = id.substring(5);
      if (id.endsWith('-habis')) id = id.substring(0, id.length - 6);
      if (id.endsWith('-kritis')) id = id.substring(0, id.length - 7);
      Ingredient? bahan;
      for (final i in _ingredients) {
        if (i.id == id) {
          bahan = i;
          break;
        }
      }
      Navigator.of(context).pop();
      setState(() {
        _index = 5;
        if (bahan != null) {
          _stokQueryAwal = bahan.name;
          _stokFokusKode++;
        }
      });
    } else if (n.jenis == 'sinkron') {
      Navigator.of(context).pop();
      // Status sinkronisasi khusus Owner (v0.52.0).
      if (_aksesPenuh) _openSyncStatus();
    } else if (n.jenis == 'info' && n.kunci.startsWith('update-')) {
      Navigator.of(context).pop();
      final info = _infoUpdate;
      if (info != null) _mulaiUpdate(info);
    }
  }

  /// v0.10.1: menandai dibaca kini eksplisit lewat tombol di
  /// halaman Pemberitahuan (dulu otomatis saat halaman dibuka).
  void _tandaiSemuaDibaca() {
    if (_belumDibaca == 0) return;
    setState(() {
      for (final n in _notifications) {
        n.dibaca = true;
      }
    });
    LocalStore.saveNotifications(_notifications);
  }

  void _switchBranch(Branch b) => _settingChanged(() => _settings.activeBranchId = b.id);

  // ---------- Layar masuk install pertama (v0.54.0) ----------

  /// Kosongkan seluruh data usaha lokal perangkat ini
  /// (memori + disk) sebelum gabung/buat usaha: data contoh
  /// install pertama tidak boleh ikut terunggah atau
  /// tercampur ke usaha yang dimasuki. Warna tema, mode
  /// tema, dan printer adalah milik perangkat — desain
  /// struk dari awan akan menggantikan bagian usahanya saat
  /// gabung, jadi di sini cukup dikosongkan.
  void _kosongkanDataLokal() {
    _menus = [];
    _ingredients = [];
    _transactions = [];
    _notifications = [];
    _mutasi = [];
    _expenses = [];
    _pemasukan = [];
    _hutang = [];
    _promos = [];
    _sesi = [];
    _kasir = [];
    _kasirLogin = null;
    _loginPerangkat = [];
    _catatanSayaId = null;
    _kitchen = [];
    _cart.clear();
    _draftJenis = 'Dine-in';
    _draftPromoId = null;
    _orderCounter = 0;
    _desainStruk = DesainStruk();
    _stokDikenal.clear();
    _kolomBahanDikenal.clear();
    _kunciNotifAktif = {};
    _laporanSinkron = [];
    _strukKotor = false;
    _draftKotor = false;
    _ekstraSnapshot = null;
    _pengingatSudahTampil = false;
    _kasirUnlocked = false;
    _index = 0;
    for (final k in _kotor.keys) {
      _kotor[k] = 0;
    }
    for (final k in _dikenal.keys) {
      _dikenal[k] = {};
    }
    LocalStore.saveMenus(_menus);
    LocalStore.saveIngredients(_ingredients);
    LocalStore.saveTransactions(_transactions);
    LocalStore.saveNotifications(_notifications);
    LocalStore.saveMutasi(_mutasi);
    LocalStore.saveExpenses(_expenses);
    LocalStore.savePemasukan(_pemasukan);
    LocalStore.saveHutang(_hutang);
    LocalStore.savePromos(_promos);
    LocalStore.saveSesi(_sesi);
    LocalStore.saveKasir(_kasir);
    LocalStore.saveDapur(_kitchen);
    LocalStore.saveStruk(_desainStruk);
    LocalStore.saveDraftKasir(DraftKasir());
    LocalStore.saveSyncMeta({});
    LocalStore.saveKunciNotif(_kunciNotifAktif);
  }

  /// Pengaturan awal perangkat yang baru masuk usaha:
  /// kredensial awan dari backend bawaan, tema perangkat
  /// ini dipertahankan, sisanya menunggu data awan (gabung)
  /// atau isian pemilik (usaha baru).
  AppSettings _pengaturanMasukAwal({required String kode}) {
    return AppSettings(
      businessName: '',
      businessAddress: '',
      businessPhone: '',
      branches: [Branch(id: 'c1', name: 'Cabang Utama')],
      activeBranchId: 'c1',
      supabaseUrl: kSupabaseUrlBawaan,
      supabaseAnonKey: kSupabaseAnonKeyBawaan,
      businessKey: kode,
      backendBawaanDitanam: true,
      cloudSyncEnabled: true,
      modeTema: _settings.modeTema,
      warnaTema: _settings.warnaTema,
    );
  }

  Future<InfoKodeUsaha> _periksaKode(String kode) {
    final jahitan = jahitanPeriksaKodeUsaha;
    if (jahitan != null) return jahitan(kode);
    return periksaKodeUsaha(
      supabaseUrl: kSupabaseUrlBawaan,
      anonKey: kSupabaseAnonKeyBawaan,
      kode: kode,
    );
  }

  /// Sudah Punya Usaha (v0.54.0): periksa kode ke awan
  /// dulu — tidak ditemukan = berhenti di sini, nol
  /// unggahan, usaha tidak dibuat diam-diam. Kode benar =
  /// data lokal dikosongkan, lalu sinkron TARIK-DULU memuat
  /// semuanya; sesudah mendarat barulah onboard dan layar
  /// login nama+PIN tampil (daftar akun ikut termuat).
  Future<String?> _gabungUsaha(String kode) async {
    final InfoKodeUsaha info;
    try {
      info = await _periksaKode(kode);
    } catch (e) {
      return 'Tidak bisa menghubungi server (${ringkasErrorSinkron(e)}). Periksa internet, lalu coba lagi — belum ada data yang berubah.';
    }
    if (!info.ada) {
      return 'Kode Usaha "$kode" tidak ditemukan. Periksa lagi kodenya di perangkat lama (Pengaturan → Kode Usaha & Tambah Perangkat), atau pindai QR-nya.';
    }
    if (!mounted) return 'Aplikasi ditutup di tengah jalan — coba lagi.';
    setState(() {
      _kosongkanDataLokal();
      _settings = _pengaturanMasukAwal(kode: kode);
    });
    LocalStore.saveSettings(_settings);
    final berhasil = await _syncNow(diam: true, tarikDulu: true);
    if (!mounted) return null;
    if (!berhasil) {
      return 'Data usaha belum berhasil dimuat — periksa internet, lalu ketuk Masuk & Muat Data lagi. Data di awan tidak berubah.';
    }
    setState(() {
      _settings.onboarded = true;
      _celebrate = true;
    });
    LocalStore.saveSettings(_settings);
    _aturTimerSinkron();
    // Sinkron normal pertama: menulis cermin blob +
    // memigrasikan baris yang belum ada, sesudah data awan
    // benar-benar mendarat di perangkat ini.
    _jadwalkanSinkron();
    return null;
  }

  /// Usaha Baru (v0.54.0): Kode Usaha dibuatkan otomatis
  /// (slug nama + akhiran acak, diperiksa tabrakannya ke
  /// awan), cabang utama + akun Owner pertama dibuat lokal,
  /// sinkron pertama mengunggahnya, langsung masuk sebagai
  /// Owner itu. Menu/bahan mulai kosong — siap diisi,
  /// bukan data contoh.
  Future<String?> _buatUsahaBaru({
    required String namaUsaha,
    required String namaOwner,
    required String pin,
  }) async {
    String? kode;
    for (var coba = 0; coba < 8 && kode == null; coba++) {
      final calon = buatKodeUsaha(namaUsaha);
      try {
        final info = await _periksaKode(calon);
        if (!info.ada) kode = calon;
      } catch (e) {
        return 'Tidak bisa menghubungi server (${ringkasErrorSinkron(e)}). Periksa internet, lalu coba lagi — usaha belum dibuat.';
      }
    }
    if (kode == null) {
      return 'Kode Usaha belum ketemu yang bebas — coba lagi sebentar lagi.';
    }
    if (!mounted) return 'Aplikasi ditutup di tengah jalan — coba lagi.';
    final cabang = Branch(id: 'c${DateTime.now().millisecondsSinceEpoch}', name: 'Cabang Utama');
    final owner = AkunKasir(nama: namaOwner, pinHash: hashPin(pin), peran: AkunKasir.peranOwner);
    setState(() {
      _kosongkanDataLokal();
      _settings = _pengaturanMasukAwal(kode: kode!)
        ..businessName = namaUsaha
        ..branches = [cabang]
        ..activeBranchId = cabang.id
        ..pinHash = hashPin(pin)
        ..onboarded = true;
      _kasir = [owner];
      _kasirLogin = owner;
      _celebrate = true;
    });
    LocalStore.saveSettings(_settings);
    LocalStore.saveKasir(_kasir);
    _aturTimerSinkron();
    // Owner pertama langsung tercatat masuk di perangkat
    // ini (v0.55.0) — ikut unggahan pertama di bawah.
    _catatMasuk(owner);
    // Unggah pertama: pengaturan + cabang + akun Owner.
    // Gagal pun tidak mengunci — data aman lokal dan sinkron
    // berikutnya mencoba lagi.
    unawaited(_syncNow(diam: true));
    return null;
  }

  /// Keluar dari Usaha (v0.54.0, khusus Owner): hapus data
  /// lokal perangkat ini saja dan kembali ke layar pilihan.
  /// Data di awan TIDAK disentuh — usaha tetap jalan di
  /// perangkat lain, dan perangkat ini bisa masuk lagi
  /// kapan saja pakai Kode Usaha/QR. Warna tema + mode tema
  /// perangkat ini dipertahankan.
  Future<String?> _keluarUsaha() async {
    if (_kasirBiasa) return 'Keluar dari Usaha khusus Owner.';
    if (_resetBerlangsung) return 'Proses lain sedang berjalan.';
    _resetBerlangsung = true;
    try {
      _syncDebounce?.cancel();
      var tunggu = 0;
      while (_syncing && tunggu < 300) {
        await Future.delayed(const Duration(milliseconds: 100));
        tunggu++;
      }
      // Bebaskan akun dari perangkat ini dulu (v0.55.0)
      // supaya tidak nyangkut aktif di log sesudah keluar.
      _tutupCatatanSaya('sendiri');
      if (_cloudAktif) await _syncNow(diam: true);
      final modeTema = _settings.modeTema;
      final warnaTema = _settings.warnaTema;
      // Cache foto lokal ikut dibersihkan (v0.58.0); objek
      // foto di awan TIDAK disentuh — usaha tetap jalan di
      // perangkat lain.
      await bersihkanCacheFotoLokal();
      await LocalStore.hapusSemuaData();
      if (!mounted) return null;
      setState(() {
        _kosongkanDataLokal();
        _celebrate = false;
        _settings = AppSettings(
          modeTema: modeTema,
          warnaTema: warnaTema,
          // Jangan tanam ulang Kode Usaha pilot: pengguna
          // memilih sendiri usaha berikutnya di layar awal.
          backendBawaanDitanam: true,
        );
      });
      LocalStore.saveSettings(_settings);
      _syncPeriodik?.cancel();
      _syncPeriodik = null;
      await _loadData();
      if (mounted) {
        tampilToast(
          context,
          'Sudah keluar dari usaha di perangkat ini. Data di awan tetap aman.',
          icon: Ikon.logout,
          durasi: const Duration(seconds: 4),
        );
      }
      return null;
    } finally {
      _resetBerlangsung = false;
    }
  }

  /// Kode Usaha & Tambah Perangkat (v0.54.0, khusus Owner):
  /// QR + kode teks untuk perangkat baru.
  void _openTambahPerangkat() {
    if (_kasirBiasa) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TambahPerangkatScreen(
          kodeUsaha: _settings.businessKey,
          namaUsaha: _settings.businessName,
        ),
      ),
    );
  }

  // ---------- Halaman pengaturan lanjutan ----------
  void _openProfile() {
    if (_kasirBiasa) return; // khusus Owner (v0.52.0)
    Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ProfilUsahaScreen(
            nama: _settings.businessName,
            alamat: _settings.businessAddress,
            telepon: _settings.businessPhone,
            fotoPath: _settings.businessPhotoPath,
            fotoUrl: _settings.businessPhotoUrl,
            onSaveFoto: (p) => _settingChanged(() {
              _settings.businessPhotoPath = p;
              if (p == null) {
                // Logo dihapus: URL dikosongkan supaya
                // tampilan langsung ikon; objek awannya
                // dihapus antrean foto sebelum sinkron.
                _settings.businessPhotoUrl = null;
                _settings.businessPhotoKotor = true;
              } else {
                _settings.businessPhotoKotor = true;
              }
            }),
            onSave: (n, a, t) => _settingChanged(() {
              _settings.businessName = n;
              _settings.businessAddress = a;
              _settings.businessPhone = t;
            }),
          ),
        ),
      );
  }

  void _openPinSettings() {
    if (_kasirBiasa) return; // khusus Owner (v0.52.0)
    Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PinSettingsScreen(
            currentHash: _settings.pinHash,
            onSaveHash: (h) => _settingChanged(() => _settings.pinHash = h),
          ),
        ),
      );
  }

  Future<void> _openBranchWizard() {
    if (_kasirBiasa) return Future.value(); // tambah cabang khusus Owner (v0.52.0)
    return Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => BranchWizardScreen(
            onCreate: (b, aktif) {
              b.diubahPada = DateTime.now();
              _tandaiKotor('branches');
              _settingChanged(() {
                _settings.branches = [..._settings.branches, b];
                if (aktif) _settings.activeBranchId = b.id;
              });
            },
          ),
        ),
      );
  }

  /// Ubah nama/alamat/telepon cabang (v0.19.0): id tetap, jadi
  /// transaksi lama tidak berubah; nama baru ikut sinkron karena
  /// daftar cabang diunggah utuh pada setiap sinkron.
  Future<void> _bukaUbahCabang(Branch b) => showUbahCabangSheet(
        context,
        awal: b,
        onSimpan: (hasil) {
          hasil.diubahPada = DateTime.now();
          _tandaiKotor('branches');
          _settingChanged(() {
            _settings.branches = [
              for (final lama in _settings.branches) lama.id == hasil.id ? hasil : lama,
            ];
          });
        },
      );

  /// Simpan ambang margin dari menu HPP & Margin (v0.26.0).
  void _simpanPengaturanMargin(int batasTipis, int batasCukup, int targetMargin) {
    _tandaiKotor('settings');
    _settingChanged(() {
      _settings.batasMarginTipis = batasTipis;
      _settings.batasMarginCukup = batasCukup;
      _settings.targetMargin = targetMargin;
    });
  }

  /// Buka editor menu langsung (termasuk bagian resepnya) —
  /// editor yang sama dengan yang dibuka dari Produk.
  /// Dipakai tombol Atur Resep di menu HPP & Margin
  /// (v0.26.1) dan halaman Resep Menu.
  Future<void> _bukaEditorMenuLangsung(MenuItem m) async {
    await showMenuEditor(
      context,
      initial: m,
      onAdd: _addMenu,
      onChanged: _menuChanged,
      onDelete: _deleteMenu,
      ingredients: _ingredients,
      allMenus: _menus,
      kategoriList: _kategoriEfektif,
    );
  }

  /// Buka editor menu LANGSUNG ke editor satu varian
  /// (v0.40.0) — tombol Ubah Resep di lembar rincian varian
  /// pada HPP & Margin harus mengedit resep varian itu,
  /// bukan resep tingkat menu.
  Future<void> _bukaEditorMenuVarian(MenuItem m, VarianMenu v) async {
    await showMenuEditor(
      context,
      initial: m,
      onAdd: _addMenu,
      onChanged: _menuChanged,
      onDelete: _deleteMenu,
      ingredients: _ingredients,
      allMenus: _menus,
      kategoriList: _kategoriEfektif,
      fokusVarianId: v.id,
    );
  }

  /// Ganti harga satu varian dari lembar rincian HPP &
  /// Margin (v0.40.0): kolom varian biasa — disimpan &
  /// disinkronkan lewat jalur perubahan menu yang sama.
  void _ubahHargaVarianDariMargin(MenuItem menu, VarianMenu varian, int hargaBaru) {
    final m = _menus.where((x) => x.id == menu.id).firstOrNull;
    final v = m?.varian.where((x) => x.id == varian.id).firstOrNull;
    if (m == null || v == null || hargaBaru <= 0 || v.harga == hargaBaru) return;
    v.harga = hargaBaru;
    _menuChanged(m);
    if (mounted) {
      tampilToast(context, 'Harga ${m.name} · ${v.nama} diganti jadi ${rupiah(hargaBaru)}.', icon: Ikon.sell_outlined);
    }
  }

  /// Simpan kemasan + penyusutan satu varian dari lembar
  /// rincian HPP & Margin (v0.40.0).
  void _simpanBiayaVarian(MenuItem menu, VarianMenu varian, int kemasanDineIn, int kemasanTakeAway, double persenWaste) {
    final m = _menus.where((x) => x.id == menu.id).firstOrNull;
    final v = m?.varian.where((x) => x.id == varian.id).firstOrNull;
    if (m == null || v == null) return;
    v.biayaKemasanDineIn = kemasanDineIn;
    v.biayaKemasanTakeAway = kemasanTakeAway;
    v.persenWaste = persenWaste;
    _menuChanged(m);
    if (mounted) {
      tampilToast(context, 'Kemasan & penyusutan ${m.name} · ${v.nama} disimpan.', icon: Ikon.check_circle_outline);
    }
  }

  /// Terapkan harga ojol hasil simulasi ke satu varian
  /// dari lembar rincian HPP & Margin (v0.40.0).
  void _ubahHargaOjolVarianDariMargin(MenuItem menu, VarianMenu varian, int hargaOjol) {
    final m = _menus.where((x) => x.id == menu.id).firstOrNull;
    final v = m?.varian.where((x) => x.id == varian.id).firstOrNull;
    if (m == null || v == null || hargaOjol <= 0) return;
    v.hargaOjol = hargaOjol;
    _menuChanged(m);
    if (mounted) {
      tampilToast(context, 'Harga ojol ${m.name} · ${v.nama} disimpan ${rupiah(hargaOjol)}.', icon: Ikon.sell_outlined);
    }
  }

  /// Halaman Resep Menu: daftar semua menu + status
  /// resepnya — halaman yang sama dengan yang dibuka dari
  /// Produk → Resep & HPP, kini juga dari HPP & Margin.
  void _bukaHalamanResep() {
    if (_kasirBiasa) return; // khusus Owner (v0.52.0)
    Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ResepScreen(menus: _menus, ingredients: _ingredients, onEditMenu: _bukaEditorMenuLangsung),
        ),
      );
  }

  /// Ganti harga jual menu dari lembar rincian HPP & Margin
  /// (v0.26.0): harga adalah kolom menu biasa — disimpan &
  /// disinkronkan lewat jalur perubahan menu yang sama
  /// seperti editor Produk.
  void _ubahHargaDariMargin(MenuItem menu, int hargaBaru) {
    final m = _menus.where((x) => x.id == menu.id).firstOrNull;
    if (m == null || hargaBaru <= 0 || m.price == hargaBaru) return;
    m.price = hargaBaru;
    _menuChanged(m);
    if (mounted) {
      tampilToast(context, 'Harga ${m.name} diganti jadi ${rupiah(hargaBaru)}.', icon: Ikon.sell_outlined);
    }
  }

  /// Simpan biaya kemasan + penyusutan sebuah menu dari
  /// lembar rincian HPP & Margin (v0.30.0): kolom menu biasa
  /// — tersimpan & tersinkron lewat jalur menu yang sama.
  void _simpanBiayaMenu(MenuItem menu, int kemasanDineIn, int kemasanTakeAway, double persenWaste) {
    final m = _menus.where((x) => x.id == menu.id).firstOrNull;
    if (m == null) return;
    m.biayaKemasanDineIn = kemasanDineIn;
    m.biayaKemasanTakeAway = kemasanTakeAway;
    m.persenWaste = persenWaste;
    _menuChanged(m);
    if (mounted) {
      tampilToast(context, 'Kemasan & penyusutan ${m.name} disimpan.', icon: Ikon.check_circle_outline);
    }
  }

  /// Terapkan harga ojol hasil simulasi di lembar rincian
  /// HPP & Margin (v0.30.0).
  void _ubahHargaOjolDariMargin(MenuItem menu, int hargaOjol) {
    final m = _menus.where((x) => x.id == menu.id).firstOrNull;
    if (m == null || hargaOjol <= 0) return;
    m.priceOjol = hargaOjol;
    _menuChanged(m);
    if (mounted) {
      tampilToast(context, 'Harga ojol ${m.name} disimpan ${rupiah(hargaOjol)}.', icon: Ikon.sell_outlined);
    }
  }

  /// Isi harga beli bahan dari lembar rincian HPP & Margin
  /// (v0.28.2): harga adalah kolom bahan biasa — disimpan &
  /// disinkronkan lewat jalur perubahan bahan yang sama
  /// seperti Stok Bahan.
  void _isiHargaBahan(Ingredient bahan, int hargaBaru) {
    final b = _ingredients.where((x) => x.id == bahan.id).firstOrNull;
    if (b == null || hargaBaru <= 0) return;
    b.costPerUnit = hargaBaru;
    b.diubahPada = DateTime.now();
    _ingredientChanged();
    if (mounted) {
      tampilToast(context, 'Harga beli ${b.name} diisi ${rupiah(hargaBaru)} per ${b.unit}.', icon: Ikon.sell_outlined);
    }
  }

  /// Buka halaman Cabang (v0.29.0, diminta Adnan): daftar
  /// cabang + Tarik Semua Data. Sesudah halaman ditutup,
  /// segarkan tampilan — cabang aktif bisa saja berpindah
  /// atau daftarnya berubah selama halaman terbuka.
  Future<void> _openCabang() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CabangScreen(
          ambilBranches: () => _settings.branches,
          ambilActiveBranchId: () => _settings.activeBranchId,
          transactions: _transactions,
          ambilCloudAktif: () => _cloudAktif,
          ambilLabelSinkron: () => _settings.lastSyncLabel,
          onSwitchBranch: _switchBranch,
          onEditBranch: _bukaUbahCabang,
          onDeleteBranch: _hapusCabang,
          onOpenBranchWizard: _openBranchWizard,
          onTarikSemuaData: () => _syncNow(perbaruiSemua: true),
          bolehKelola: _aksesPenuh,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  /// Satuan resep sebuah bahan berubah (v0.29.0): takaran
  /// resep semua menu yang memakai bahan ini dikonversi
  /// supaya besarnya tetap sama — 0,1 kg menjadi 100 gram,
  /// bukan 0,1 gram.
  void _satuanResepBerubah(Ingredient bahan, String satuanLama) {
    bahan.diubahPada = DateTime.now();
    final fLama = faktorSatuanKeStok(satuanLama, bahan.unit);
    final fBaru = faktorResepKeStok(bahan);
    if (fLama == fBaru || fBaru == 0) return;
    var diubah = 0;
    for (final m in _menus) {
      // Resep menu DAN resep tiap varian (v0.62.0: varian
      // sebelumnya terlewat, takarannya jadi salah besar
      // sesudah ganti satuan resep).
      for (final r in [...m.recipe, for (final v in m.varian) ...v.resep]) {
        if (r.ingredientId == bahan.id && r.qty > 0) {
          r.qty = r.qty * fLama / fBaru;
          m.diubahPada = DateTime.now();
          diubah++;
        }
      }
    }
    if (diubah > 0) {
      _menuChanged();
      if (mounted) {
        tampilToast(context, 'Satuan resep ${bahan.name} jadi ${bahan.satuanResep} — takaran di $diubah resep sudah disesuaikan.', icon: Ikon.swap_horiz_outlined);
      }
    }
  }

  /// Hapus cabang (v0.24.0, diminta Adnan): cabang dibuang
  /// dari daftar + id-nya dicatat di penanda hapus
  /// (cabangTerhapus) yang ikut sinkron — perangkat lain
  /// menyaringnya keluar dan baris awannya dibersihkan.
  /// Transaksinya TIDAK dihapus. Cabang aktif dan cabang
  /// terakhir tidak bisa dihapus (jaga di sini juga, bukan
  /// hanya di tampilan).
  void _hapusCabang(Branch b) {
    if (_settings.branches.length <= 1 || b.id == _settings.activeBranchId) return;
    if (!_settings.branches.any((c) => c.id == b.id)) return;
    _tandaiKotor('branches');
    _tandaiKotor('settings');
    _settingChanged(() {
      _settings.branches = [for (final c in _settings.branches) if (c.id != b.id) c];
      if (!_settings.cabangTerhapus.contains(b.id)) {
        _settings.cabangTerhapus = [..._settings.cabangTerhapus, b.id];
      }
    });
    if (mounted) {
      tampilToast(context, 'Cabang ${b.name} dihapus.', icon: Ikon.delete_outline);
    }
  }

  // ---------- Reset Total (v0.20.0) ----------
  /// Hapus SEMUA data — awan dulu, lalu HP ini — dan muat
  /// ulang dari nol seperti pemasangan baru. Mengembalikan
  /// null bila berhasil, atau pesan galat bila penghapusan
  /// awan gagal (dalam hal itu data HP TIDAK diubah sama
  /// sekali, supaya tidak hilang setengah).
  Future<String?> _resetTotal() async {
    if (_resetBerlangsung) return 'Reset sedang berjalan.';
    _resetBerlangsung = true;
    try {
      // Bekukan jadwal sinkron, lalu tunggu sinkron yang
      // sedang terbang selesai — unggahannya harus tuntas
      // SEBELUM baris awan dihapus, kalau tidak data lama
      // naik lagi sesudah penghapusan.
      _syncDebounce?.cancel();
      var tunggu = 0;
      while (_syncing && tunggu < 300) {
        await Future.delayed(const Duration(milliseconds: 100));
        tunggu++;
      }
      if (_syncSiap) {
        try {
          await (jahitanHapusCloud ?? hapusSemuaDataCloud)(_settings);
        } catch (e) {
          return 'Data di awan gagal dihapus (${ringkasErrorSinkron(e)}). Data di HP ini TIDAK diubah — periksa internet, lalu coba lagi.';
        }
      }
      // Berkas foto lokal ikut dibuang (v0.58.0); objek
      // awannya sudah dihapus best-effort di
      // hapusSemuaDataCloud.
      await bersihkanCacheFotoLokal();
      await LocalStore.hapusSemuaData();
      if (!mounted) return null;
      setState(() {
        _index = 0;
        _kasirUnlocked = false;
        _kasirLogin = null;
        _pengingatSudahTampil = false;
        _celebrate = false;
        _laporanSinkron = [];
        _strukKotor = false;
        _draftKotor = false;
        _ekstraSnapshot = null;
        for (final k in _kotor.keys) {
          _kotor[k] = 0;
        }
        for (final k in _dikenal.keys) {
          _dikenal[k] = {};
        }
      });
      await _loadData();
      // _loadData menjalankan sinkron awal dalam keadaan
      // beku, jadi jalankan sekali lagi di sini — persis
      // seperti pemasangan baru: data awal naik ke awan yang
      // sudah kosong.
      _resetBerlangsung = false;
      if (_cloudAktif) _syncNow(diam: true);
      if (mounted) {
        tampilToast(
          context,
          'Semua data sudah direset — aplikasi seperti baru dipasang.',
          icon: Ikon.delete_outline,
          durasi: const Duration(seconds: 4),
        );
      }
      return null;
    } finally {
      _resetBerlangsung = false;
    }
  }

  // ---------- Sinkronisasi Supabase ----------

  /// Sinkron dengan batas 25 detik: koneksi menggantung tidak
  /// boleh membuat status 'menyinkron' selamanya — gagalkan saja,
  /// ikon jadi merah dan sinkron berikutnya mencoba lagi. Timer
  /// batasnya milik shell ini (dibatalkan di dispose), BUKAN
  /// Future.timeout yang timernya menggantung tanpa pemilik.
  Future<HasilSinkron> _sinkronDenganBatasWaktu({bool perbaruiSemua = false, bool tarikDulu = false}) {
    final jahitan = tarikDulu ? jahitanSinkronTarikDulu : jahitanSinkron;
    if (jahitan != null) return jahitan();
    final selesai = Completer<HasilSinkron>();
    _syncTimeoutTimer?.cancel();
    _syncTimeoutTimer = Timer(const Duration(seconds: 25), () {
      if (!selesai.isCompleted) {
        selesai.completeError(TimeoutException('Sinkron melewati batas 25 detik'));
      }
    });
    final ekstraLokal = DataEkstra(
      promos: _promos,
      expenses: _expenses,
      hutang: _hutang,
      mutasi: _mutasi,
      sesi: _sesi,
      dapur: _kitchen,
      pemasukan: _pemasukan,
      kasir: _kasir,
      loginPerangkat: _loginPerangkat,
      struk: _desainStruk,
      draft: _draftSekarang,
    );
    sinkronkanSupabase(
      settings: _settings,
      menus: _menus,
      ingredients: _ingredients,
      branches: _settings.branches,
      transactions: _transactions,
      perbaruiSemua: perbaruiSemua,
      tarikDulu: tarikDulu,
      dikenal: _dikenal,
      extras: ekstraLokal,
      strukKotor: _strukKotor,
      draftKotor: _draftKotor,
      ekstraKotor: ekstraKotorDariSnapshot(lokal: ekstraLokal, snapshot: _ekstraSnapshot ?? DataEkstra()),
      ekstraSnapshot: _ekstraSnapshot,
    ).then((h) {
      _syncTimeoutTimer?.cancel();
      if (!selesai.isCompleted) selesai.complete(h);
    }, onError: (Object e) {
      _syncTimeoutTimer?.cancel();
      if (!selesai.isCompleted) selesai.completeError(e);
    });
    return selesai.future;
  }

  /// Mengembalikan true bila hasil sinkron diterapkan tanpa
  /// ada bagian yang gagal (dipakai layar masuk awal untuk
  /// memutuskan gabung usaha berhasil atau tidak).
  Future<bool> _syncNow({bool diam = false, bool perbaruiSemua = false, bool tarikDulu = false}) async {
    if (_syncing || !_syncSiap || _resetBerlangsung) return false;
    if (!_settings.cloudSyncEnabled) {
      if (!diam && mounted) {
        tampilToast(context, 'Cloud Sync sedang mati — nyalakan di Pengaturan.', icon: Ikon.cloud_off_outlined, warna: AppColors.warning);
      }
      return false;
    }
    _syncing = true;
    _penandaSinkron.value++;
    // Ikon berputar hanya untuk sinkron MANUAL (ketuk awan /
    // tombol Sinkronkan). Sinkron otomatis berjalan diam-diam —
    // ikon cukup berubah ke hasil akhir (centang / merah), tidak
    // berputar terus setiap ada perubahan data.
    if (!diam && mounted) setState(() => _syncStatus = StatusSinkron.menyinkron);
    // TANPA toast 'Menyinkronkan…' (permintaan Adnan 2026-11-15):
    // penanda prosesnya sudah cukup dari putaran ikon awan /
    // indikator tarik-untuk-segar. Toast hanya untuk HASIL akhir.
    try {
      _detakJantungLogin();
      // Foto dulu (v0.58.0): fotoUrl hasil unggahan ikut
      // terkirim pada sinkron ini. Tarik-dulu tidak
      // mengunggah apa pun (anti-timpa perangkat baru).
      if (!tarikDulu) await _prosesFotoSebelumSinkron();
      if (!mounted) return false;
      final genAwal = _generasiData;
      final hasil = await _sinkronDenganBatasWaktu(perbaruiSemua: perbaruiSemua, tarikDulu: tarikDulu);
      if (!mounted) return false;
      // Reset Total mulai saat sinkron ini terbang: hasil
      // gabungan lama TIDAK diterapkan dan TIDAK disimpan —
      // datanya sedang dihapus. Unggahannya sendiri sudah
      // selesai di dalam sinkron, jadi penghapusan awan oleh
      // reset tetap berjalan sesudahnya dengan urutan benar.
      if (_resetBerlangsung) {
        _syncing = false;
        _penandaSinkron.value++;
        return false;
      }
      // Data berubah SELAGI sinkron ini terbang (v0.45.0):
      // hasil gabungannya dihitung dari potret SEBELUM
      // perubahan itu. Menerapkannya akan membatalkan
      // perubahan yang lebih baru — inilah akar "Tutup Kasir
      // tidak bisa" yang tersisa sesudah v0.41.0: sesi ditutup
      // saat sinkron berkala (tiap 45 detik) sedang berjalan,
      // lalu hasil basi menimpa sesi jadi terbuka lagi, dan
      // sinkron pengganti yang dijadwalkan dari penutupan itu
      // gugur karena sinkron lama masih ditandai berjalan.
      // Obat: hasil basi JANGAN diterapkan — jadwalkan
      // sinkron ulang yang memotret data segar.
      if (_generasiData != genAwal) {
        _laporanSinkron = hasil.rincian;
        _syncing = false;
        _penandaSinkron.value++;
        if (mounted) setState(() => _syncStatus = StatusSinkron.menyinkron);
        _jadwalkanSinkron();
        return false;
      }
      setState(() {
        // Daftar diganti ISINYA, bukan objek daftarnya
        // (v0.62.0, kelas bug daftar kasir v0.56.0): halaman
        // yang sedang terbuka memegang referensi daftar ini
        // — mengganti daftar membuat halaman membaca daftar
        // yatim. Itulah sebab pengeluaran "Grab Barang"
        // terlihat tidak bisa terhapus di Pemasukan &
        // Pengeluaran sesudah sinkron mendarat: hapusnya
        // berhasil di shell, halamannya membaca salinan lama.
        _menus
          ..clear()
          ..addAll(hasil.menus);
        _ingredients
          ..clear()
          ..addAll(hasil.ingredients);
        _transactions
          ..clear()
          ..addAll(hasil.transactions);
        _segarkanIngatanBahan();
        // Penanda hapus transaksi (Reset Penjualan v0.61.0):
        // gabungan dari semua perangkat, hanya bertambah.
        if (hasil.txTerhapus.isNotEmpty) {
          _settings.txTerhapus = {..._settings.txTerhapus, ...hasil.txTerhapus}.toList();
        }
        if (hasil.bahanTerhapus.isNotEmpty) {
          _settings.bahanTerhapus = {..._settings.bahanTerhapus, ...hasil.bahanTerhapus}.toList();
        }
        if (hasil.menuTerhapus.isNotEmpty) {
          _settings.menuTerhapus = {..._settings.menuTerhapus, ...hasil.menuTerhapus}.toList();
        }
        if (hasil.pengeluaranTerhapus.isNotEmpty) {
          _settings.pengeluaranTerhapus = {..._settings.pengeluaranTerhapus, ...hasil.pengeluaranTerhapus}.toList();
        }
        _settings.branches = hasil.branches;
        if (!_settings.branches.any((b) => b.id == _settings.activeBranchId)) {
          _settings.activeBranchId = _settings.branches.first.id;
        }
        // Pengaturan usaha dari server diterapkan hanya untuk
        // kolom usaha (bukan PIN/kredensial yang memang lokal).
        final srv = hasil.pengaturanServer;
        if (srv != null) {
          _settings.businessName = srv['businessName'] as String? ?? _settings.businessName;
          _settings.businessAddress = srv['businessAddress'] as String? ?? _settings.businessAddress;
          _settings.businessPhone = srv['businessPhone'] as String? ?? _settings.businessPhone;
          _settings.servicePercent = (srv['servicePercent'] as num?)?.toInt() ?? _settings.servicePercent;
          // Logo usaha di awan (v0.58.0): diterapkan hanya
          // bila baris server mengenal field-nya — salinan
          // dari perangkat lama yang belum update tidak
          // boleh mengosongkan logo. Null di dalam field =
          // logo memang dihapus dari perangkat lain.
          if (srv.containsKey('businessPhotoUrl') && !_settings.businessPhotoKotor) {
            _settings.businessPhotoUrl = srv['businessPhotoUrl'] as String?;
          }
          _settings.taxPercent = (srv['taxPercent'] as num?)?.toInt() ?? _settings.taxPercent;
          // Hash PIN usaha dari awan (v0.31.0) dipakai hanya
          // bila perangkat ini belum punya PIN — PIN yang
          // sudah diatur di perangkat ini tidak diganti diam-diam.
          final srvPin = srv['pinHash'] as String? ?? '';
          if (_settings.pinHash.isEmpty && srvPin.isNotEmpty) _settings.pinHash = srvPin;
          // Penanda cabang terhapus (v0.24.0): gabungan dari
          // semua perangkat — penanda hanya boleh bertambah.
          final srvTerhapus = (srv['cabangTerhapus'] as List?)?.map((e) => e.toString()) ?? const <String>[];
          _settings.cabangTerhapus = {..._settings.cabangTerhapus, ...srvTerhapus}.toList();
          final srvTxTerhapus = (srv['txTerhapus'] as List?)?.map((e) => e.toString()) ?? const <String>[];
          _settings.txTerhapus = {..._settings.txTerhapus, ...srvTxTerhapus}.toList();
          final srvBahanTerhapus = (srv['bahanTerhapus'] as List?)?.map((e) => e.toString()) ?? const <String>[];
          _settings.bahanTerhapus = {..._settings.bahanTerhapus, ...srvBahanTerhapus}.toList();
          final srvMenuTerhapus = (srv['menuTerhapus'] as List?)?.map((e) => e.toString()) ?? const <String>[];
          _settings.menuTerhapus = {..._settings.menuTerhapus, ...srvMenuTerhapus}.toList();
          final srvPengeluaranTerhapus = (srv['pengeluaranTerhapus'] as List?)?.map((e) => e.toString()) ?? const <String>[];
          _settings.pengeluaranTerhapus = {..._settings.pengeluaranTerhapus, ...srvPengeluaranTerhapus}.toList();
          // Cap bagian pengaturan hasil gabungan (v0.62.1)
          // diadopsi apa adanya — sudah yang terbaru dari
          // dua sisi.
          final srvCapBagian = (srv['diubahPadaBagian'] as Map?)?.map((k, v) => MapEntry(k.toString(), v.toString()));
          if (srvCapBagian != null) _settings.diubahPadaBagian = srvCapBagian;
          // Bagian kategori/margin/dapur dari hasil gabungan
          // diterapkan juga pada sinkron normal (v0.62.1):
          // pemenangnya sudah diputuskan gabungan per
          // bagian, bukan lagi server-mentah.
          _settings.kitchenEnabled = srv['kitchenEnabled'] as bool? ?? _settings.kitchenEnabled;
          _settings.batasMarginTipis = (srv['batasMarginTipis'] as num?)?.toInt() ?? _settings.batasMarginTipis;
          _settings.batasMarginCukup = (srv['batasMarginCukup'] as num?)?.toInt() ?? _settings.batasMarginCukup;
          _settings.targetMargin = (srv['targetMargin'] as num?)?.toInt() ?? _settings.targetMargin;
          _settings.versiAmbangMargin = (srv['versiAmbangMargin'] as num?)?.toInt() ?? _settings.versiAmbangMargin;
          final kategoriGabung = (srv['menuCategories'] as List?)?.map((e) => e.toString()).toList();
          if (kategoriGabung != null) _settings.menuCategories = kategoriGabung;
          if (tarikDulu) {
            // Gabung usaha dari perangkat baru (v0.54.0):
            // pengaturan usaha diambil utuh dari awan —
            // perangkat ini belum punya pengaturan sendiri
            // yang perlu dipertahankan. Warna tema, mode
            // tema, dan printer tetap milik perangkat ini.
            _settings.kitchenEnabled = srv['kitchenEnabled'] as bool? ?? _settings.kitchenEnabled;
            _settings.batasMarginTipis = (srv['batasMarginTipis'] as num?)?.toInt() ?? _settings.batasMarginTipis;
            _settings.batasMarginCukup = (srv['batasMarginCukup'] as num?)?.toInt() ?? _settings.batasMarginCukup;
            _settings.targetMargin = (srv['targetMargin'] as num?)?.toInt() ?? _settings.targetMargin;
            _settings.versiAmbangMargin = (srv['versiAmbangMargin'] as num?)?.toInt() ?? _settings.versiAmbangMargin;
            final kategori = (srv['menuCategories'] as List?)?.map((e) => e.toString()).toList();
            if (kategori != null) _settings.menuCategories = kategori;
          }
        }
        // Saringan pengaman: cabang berpenanda hapus tidak
        // boleh tampil lagi di perangkat ini.
        if (_settings.cabangTerhapus.isNotEmpty) {
          final saring = [for (final b in _settings.branches) if (!_settings.cabangTerhapus.contains(b.id)) b];
          if (saring.isNotEmpty && saring.length != _settings.branches.length) {
            _settings.branches = saring;
            if (!_settings.branches.any((b) => b.id == _settings.activeBranchId)) {
              _settings.activeBranchId = _settings.branches.first.id;
            }
          }
        }
        // Data ekstra hasil gabungan (v0.22.0): daftar diganti
        // dengan hasil gabungan awan+lokal.
        final ex = hasil.extras;
        if (ex != null) {
          // Isi diganti di tempat (v0.62.0) — lihat catatan
          // daftar yatim di atas.
          _promos
            ..clear()
            ..addAll(ex.promos);
          _expenses
            ..clear()
            ..addAll(ex.expenses);
          _hutang
            ..clear()
            ..addAll(ex.hutang);
          _mutasi
            ..clear()
            ..addAll(ex.mutasi);
          _sesi
            ..clear()
            ..addAll(ex.sesi);
          _kitchen
            ..clear()
            ..addAll(ex.dapur);
          _pemasukan
            ..clear()
            ..addAll(ex.pemasukan);
          // Daftar kasir diganti isinya, bukan objek
          // daftarnya (v0.56.0): halaman Kelola Kasir yang
          // sedang terbuka memegang referensi daftar ini —
          // mengganti daftar membuat editnya mengubah
          // daftar yatim dan tidak pernah tersimpan.
          _kasir
            ..clear()
            ..addAll(ex.kasir);
          _loginPerangkat
            ..clear()
            ..addAll(ex.loginPerangkat);
          // Akun yang sedang login bisa saja dihapus atau
          // diturunkan perannya dari perangkat lain lalu
          // sinkron masuk (v0.52.0): segarkan dari daftar
          // baru — hilang berarti keluar ke layar login (atau
          // terbuka penuh bila daftar jadi kosong), turun jadi
          // kasir saat di halaman khusus Owner berarti pulang
          // ke Beranda. Aplikasi tidak boleh nyangkut di
          // halaman terlarang.
          // Superadmin (v0.56.0) akun sintetis di luar
          // daftar: sinkron tidak boleh mengeluarkannya.
          if (_kasirLogin != null && !_kasirLogin!.isSuperadmin) {
            final segar = _kasir.where((k) => k.id == _kasirLogin!.id).firstOrNull;
            _kasirLogin = segar;
            if (segar != null && !segar.isOwner && _halamanKhususOwner.contains(_index)) {
              _index = 0;
            }
          }
          if (ex.struk != null) _desainStruk = ex.struk!;
          // Draf dari perangkat lain hanya diterapkan bila
          // keranjang di sini SEDANG KOSONG — pesanan yang
          // sedang diketik kasir tidak boleh ditimpa draf dari
          // HP lain.
          final d = ex.draft;
          if (d != null && _cart.isEmpty) {
            _draftJenis = d.jenis;
            _draftPromoId = d.promoId;
            _orderCounter = d.counter;
            _cart
              ..clear()
              ..addAll([
                for (final b in d.items)
                  if (_menus.any((m) => m.id == b.menuId))
                    CartItem(menu: _menus.firstWhere((m) => m.id == b.menuId), variant: b.variant, note: b.note, qty: b.qty, unitPrice: b.unitPrice),
              ]);
          }
        }
        final n = DateTime.now();
        _settings.lastSyncLabel =
            '${n.day}/${n.month}/${n.year} ${n.hour.toString().padLeft(2, '0')}:${n.minute.toString().padLeft(2, '0')}';
        // Laporan per tabel + bersihkan penanda menunggu untuk
        // tabel yang berhasil terkirim.
        _laporanSinkron = hasil.rincian;
        for (final r in hasil.rincian) {
          if (r.berhasil) _kotor[r.kunci] = 0;
        }
        // Ingatan id perangkat diperbarui dari hasil gabungan —
        // dasar keputusan hapus-di-server pada sinkron berikut.
        hasil.dikenalBaru.forEach((kunci, ids) {
          if (_dikenal.containsKey(kunci)) _dikenal[kunci] = ids;
        });
      });
      LocalStore.saveMenus(_menus);
      LocalStore.saveIngredients(_ingredients);
      LocalStore.saveTransactions(_transactions);
      LocalStore.saveSettings(_settings);
      if (hasil.extras != null) {
        LocalStore.savePromos(_promos);
        LocalStore.saveExpenses(_expenses);
        LocalStore.saveHutang(_hutang);
        LocalStore.saveMutasi(_mutasi);
        LocalStore.saveSesi(_sesi);
        LocalStore.savePemasukan(_pemasukan);
        LocalStore.saveKasir(_kasir);
        LocalStore.saveLoginPerangkat(_loginPerangkat);
        LocalStore.saveStruk(_desainStruk);
        _tulisDraft();
        // Bagian ekstra terkirim utuh → perubahan lokal untuk
        // benda tunggalnya sudah tersimpan di awan.
        if (hasil.rincian.any((r) => r.kunci == 'extras' && r.berhasil)) {
          _strukKotor = false;
          _draftKotor = false;
          // Potret baru (v0.41.0): hasil gabungan yang baru
          // diterapkan = dasar kotor sinkron berikutnya.
          // Salinan dalam (v0.50.1) — lihat potretEkstra:
          // potret tidak boleh berbagi objek dengan data
          // hidup di atas, atau mutasi lokal berikutnya
          // (tutup kasir, edit pengeluaran) tidak terdeteksi
          // kotor dan ditimpa salinan lama server.
          _ekstraSnapshot = potretEkstra(hasil.extras!);
        }
      }
      // Dikeluarkan paksa Owner / kedaluwarsa lalu akun
      // dipakai perangkat lain (v0.55.0): perangkat ini
      // keluar akun sendiri dengan pesan jelas. Keranjang
      // TIDAK dibersihkan — penjualan yang sedang berjalan
      // tidak dibatalkan, kasir berikutnya tinggal login.
      // Superadmin tidak dikeluarkan paksa oleh siapa pun
      // (v0.56.0): bebas satu perangkat, keluar hanya
      // lewat Ganti Kasir sendiri.
      if (_kasirLogin != null && !_kasirLogin!.isSuperadmin && _catatanSayaId != null) {
        final saya = _loginPerangkat.where((c) => c.id == _catatanSayaId).firstOrNull;
        if (saya != null && !saya.aktif && (saya.caraKeluar == 'owner' || saya.caraKeluar == 'kedaluwarsa')) {
          final nama = _kasirLogin!.nama;
          setState(() {
            _kasirLogin = null;
            _catatanSayaId = null;
            _pengingatSudahTampil = false;
          });
          if (mounted) {
            tampilToast(
              context,
              saya.caraKeluar == 'owner'
                  ? 'Akun $nama dikeluarkan oleh Owner dari perangkat lain. Silakan login lagi bila masih bertugas.'
                  : 'Akun $nama sudah dipakai di perangkat lain. Silakan login lagi bila masih bertugas.',
              icon: Ikon.logout,
              warna: AppColors.warning,
              durasi: const Duration(seconds: 6),
            );
          }
        }
      }
      // Rapikan sesi ganda hasil gabungan (v0.46.0): dua
      // perangkat bisa sama-sama membuka kasir sebelum
      // sempat sinkron. Penutupan otomatis ini beda dari
      // potret yang baru diterapkan → sesi gandanya jadi
      // "kotor" dan menang gabungan berikutnya, lalu terkirim.
      if (_rapikanSesiGanda()) {
        LocalStore.saveSesi(_sesi);
        _extraBerubah();
      }
      _simpanMetaSinkron();
      _syncing = false;
      _penandaSinkron.value++;
      if (mounted) setState(() => _syncStatus = hasil.adaGagal ? StatusSinkron.gagal : StatusSinkron.tersinkron);
      _periksaStokNotifikasi();
      // Sesi menggantung bisa baru tiba dari awan (v0.50.0).
      _jadwalkanPengingatTutupKasir();
      if (hasil.adaGagal) {
        final pertama = hasil.rincian.firstWhere((r) => !r.berhasil);
        _tambahNotifikasi(
          jenis: 'sinkron',
          judul: 'Sinkron belum tuntas',
          isi: '${pertama.label} gagal terkirim: ${pertama.galat ?? 'sebab tidak diketahui'} — rincian di Status Sinkronisasi.',
          kunci: 'sinkron-gagal',
        );
        if (!diam && mounted) {
          tampilToast(context, hasil.ringkasan, icon: Ikon.cloud_off_outlined, warna: AppColors.danger, durasi: const Duration(seconds: 5));
        }
      } else {
        // Sinkron tuntas: episode gagal berakhir — kegagalan
        // berikutnya adalah kejadian baru yang boleh
        // memberitahu lagi.
        _akhiriEpisodeNotif('sinkron-gagal');
        if (!diam && mounted) {
          tampilToast(context, hasil.ringkasan, icon: Ikon.cloud_done_outlined);
        }
      }
      return !hasil.adaGagal;
    } catch (e) {
      debugPrint('Sinkron gagal: $e');
      _syncing = false;
      final ringkas = ringkasErrorSinkron(e);
      _laporanSinkron = [
        for (final (kunci, label) in [
          ('branches', 'Cabang'),
          ('menus', 'Menu'),
          ('ingredients', 'Bahan'),
          ('transactions', 'Transaksi'),
          ('settings', 'Pengaturan'),
          ('extras', 'Data Lainnya'),
        ])
          StatusTabel(kunci: kunci, label: label, berhasil: false, jumlah: 0, galat: ringkas),
      ];
      _simpanMetaSinkron();
      _penandaSinkron.value++;
      if (mounted) setState(() => _syncStatus = StatusSinkron.gagal);
      _tambahNotifikasi(
        jenis: 'sinkron',
        judul: 'Sinkron gagal',
        isi: '$ringkas — data tetap aman di perangkat ini dan akan dicoba lagi otomatis.',
        kunci: 'sinkron-gagal',
      );
      if (!diam && mounted) {
        tampilToast(context, 'Sinkron gagal: $ringkas', icon: Ikon.cloud_off_outlined, warna: AppColors.danger, durasi: const Duration(seconds: 6));
      }
      return false;
    }
  }

  // ---------- Harga massal & impor produk ----------
  void _applyBulkPrice(int percent) {
    setState(() {
      for (final m in _menus) {
        final mentah = (m.price * (100 + percent) / 100).round();
        m.price = (((mentah + 50) ~/ 100) * 100).clamp(100, 100000000);
      }
    });
    LocalStore.saveMenus(_menus);
    _jadwalkanSinkron();
  }

  void _importMenus(List<MenuItem> items) {
    setState(() => _menus.addAll(items));
    LocalStore.saveMenus(_menus);
    _daftarkanKategoriMenu();
    _jadwalkanSinkron();
  }

  // ---------- Kategori menu (v0.17.0) ----------

  /// Daftar kategori efektif saat ini (daftar tersimpan +
  /// kategori apa pun yang sedang dipakai menu).
  List<String> get _kategoriEfektif => kategoriEfektif(_settings, _menus);

  /// Daftarkan kategori yang dipakai menu tapi belum ada di
  /// daftar tersimpan (dibuat dari editor menu / hasil impor).
  /// Dipanggil sesudah menu disimpan.
  void _daftarkanKategoriMenu() {
    final eff = _kategoriEfektif;
    if (eff.length != _settings.menuCategories.length) {
      _settings.menuCategories = eff;
      LocalStore.saveSettings(_settings);
      _tandaiKotor('settings');
    }
  }

  void _tambahKategori(String nama) {
    setState(() => _settings.menuCategories = [..._kategoriEfektif, nama]);
    LocalStore.saveSettings(_settings);
    _tandaiKotor('settings');
    _jadwalkanSinkron();
  }

  void _ubahNamaKategori(String lama, String baru) {
    setState(() {
      _settings.menuCategories = [for (final k in _kategoriEfektif) k == lama ? baru : k];
      for (final m in _menus) {
        if (m.category == lama) m.category = baru;
      }
    });
    LocalStore.saveSettings(_settings);
    LocalStore.saveMenus(_menus);
    _tandaiKotor('settings');
    _tandaiKotor('menus');
    _jadwalkanSinkron();
  }

  void _hapusKategori(String nama) {
    setState(() {
      final sisa = _kategoriEfektif.where((k) => k != nama).toList();
      // Menu di kategori terhapus pindah ke 'Lainnya' (dibuat
      // bila belum ada); menghapus 'Lainnya' sendiri → pindah
      // ke kategori pertama yang tersisa.
      final tujuan = nama == 'Lainnya' ? (sisa.isNotEmpty ? sisa.first : 'Lainnya') : 'Lainnya';
      if (!sisa.contains(tujuan)) sisa.add(tujuan);
      _settings.menuCategories = sisa;
      for (final m in _menus) {
        if (m.category == nama) m.category = tujuan;
      }
    });
    LocalStore.saveSettings(_settings);
    LocalStore.saveMenus(_menus);
    _tandaiKotor('settings');
    _tandaiKotor('menus');
    _jadwalkanSinkron();
  }

  // ---------- Draf kasir & dapur (v0.16.0) ----------

  /// Simpan keadaan kasir yang sedang berjalan ke disk:
  /// isi keranjang, nomor urut, jenis, promo, dan
  /// seluruh antrean dapur. Dipanggil sesudah SETIAP perubahan
  /// supaya tidak ada pesanan yang hilang bila aplikasi
  /// tertutup paksa atau HP mati di tengah pesanan.
  /// Potret draf kasir saat ini (untuk disimpan & disinkronkan).
  DraftKasir get _draftSekarang => DraftKasir(
        items: [for (final c in _cart) BarisKeranjang(menuId: c.menu.id, variant: c.variant, note: c.note, qty: c.qty, unitPrice: c.unitPrice)],
        counter: _orderCounter,
        jenis: _draftJenis,
        promoId: _draftPromoId,
      );

  /// Tulis dapur + draf ke disk TANPA menandai perubahan
  /// (dipakai jalur penerapan hasil sinkron).
  void _tulisDraft() {
    LocalStore.saveDapur(_kitchen);
    LocalStore.saveDraftKasir(_draftSekarang);
  }

  void _simpanDraft() {
    _tulisDraft();
    _draftKotor = true;
    _extraBerubah();
  }

  void _jenisBerubah(String jenis) {
    _draftJenis = jenis;
    _simpanDraft();
  }

  void _promoBerubah(String? promoId) {
    _draftPromoId = promoId;
    _simpanDraft();
  }

  // ---------- Cart actions ----------
  void _addToCart(MenuItem menu, String variant, int unitPrice, String note) {
    setState(() {
      final key = '${menu.id}|$variant';
      final idx = _cart.indexWhere((c) => c.key == key && c.note == note);
      if (idx >= 0) {
        _cart[idx].qty++;
      } else {
        _cart.add(CartItem(menu: menu, variant: variant, unitPrice: unitPrice, note: note));
      }
    });
    _simpanDraft();
  }

  void _inc(CartItem c) {
    setState(() => c.qty++);
    _simpanDraft();
  }

  void _dec(CartItem c) {
    setState(() {
      if (c.qty > 1) {
        c.qty--;
      } else {
        _cart.remove(c);
      }
    });
    _simpanDraft();
  }

  void _remove(CartItem c) {
    setState(() => _cart.remove(c));
    _simpanDraft();
  }

  void _checkout(String paymentMethod, String orderType, Promo? promo, {int tamu = 0, String namaPelanggan = '', List<BagianBayar> bagian = const []}) {
    final subtotal = _cart.fold(0, (a, c) => a + c.total);
    final serviceAmt = (subtotal * _settings.servicePercent / 100).round();
    final taxAmt = (subtotal * _settings.taxPercent / 100).round();
    // Diskon promo dihitung dari fungsi yang sama dengan yang
    // dipakai tampilan kasir (hitungDiskonPromo) — tidak boleh
    // ada dua hitungan yang bisa berbeda.
    final diskonAmt = hitungDiskonPromo(promo, subtotal);
    final grandTotal = subtotal + serviceAmt + taxAmt - diskonAmt;
    final orderId = 'A-${_orderCounter++}';
    final itemCount = _cart.fold(0, (a, c) => a + c.qty);
    setState(() {
      // Tiket dapur hanya dibuat bila fitur dapur menyala.
      if (_settings.kitchenEnabled) {
        final lines = _cart
            .map((c) => KitchenOrderLine(c.menu.name, c.qty, [c.variant, c.note].where((s) => s.isNotEmpty).join(' · ')))
            .toList();
        _kitchen.insert(
          0,
          KitchenOrder(
            id: orderId,
            // Nama pelanggan 'Atas nama' jadi label tiket
            // dapur supaya dapur bisa memanggil nama saat
            // pesanan siap; kosong → labelnya jenis pesanan.
            label: namaPelanggan.isNotEmpty ? namaPelanggan : (orderType == 'Takeaway' ? 'Bungkus' : 'Dine-in'),
            orderType: orderType,
            lines: lines,
            status: KitchenStatus.baru,
            time: 'Baru saja',
          ),
        );
      }
      // Catat transaksi ASLI untuk Beranda & laporan (penjualan
      // hari ini, pajak terkumpul, per cabang).
      _transactions.add(TxRecord(
        id: orderId,
        total: grandTotal,
        method: paymentMethod,
        at: DateTime.now(),
        items: itemCount,
        subtotal: subtotal,
        service: serviceAmt,
        tax: taxAmt,
        diskon: diskonAmt,
        promoNama: diskonAmt > 0 ? (promo?.nama ?? '') : '',
        tamu: tamu,
        namaPelanggan: namaPelanggan,
        bagianBayar: bagian,
        // Jenis untuk struk & riwayat (v0.37.0): orderType
        // dapur memakai 'Takeaway', tampilan memakai
        // 'Bungkus'.
        jenis: orderType == 'Takeaway' ? 'Bungkus' : 'Dine-in',
        // Cap kasir (v0.50.0): kasir yang login; login tidak
        // aktif → nama sesi yang terbuka; tidak ada keduanya
        // → kosong seperti transaksi lama.
        namaKasir: _kasirLogin?.nama ?? _sesiTerbuka?.namaKasir ?? '',
        branchId: _settings.activeBranchId,
        uuid: 'u${DateTime.now().millisecondsSinceEpoch}-$_orderCounter',
        // Rincian item disimpan sejak v0.10.6 supaya halaman
        // Detail Transaksi bisa menampilkan pesanan aslinya
        // (dulu hanya jumlah item yang tercatat).
        lines: [
          for (final c in _cart)
            TxLine(
              nama: c.menu.name,
              keterangan: [
                if (c.variant.isNotEmpty && c.variant != 'Reguler') c.variant,
                if (c.note.isNotEmpty) c.note,
              ].join(' · '),
              qty: c.qty,
              total: c.total,
            ),
        ],
      ));
      // Potong stok bahan dari resep (permintaan Adnan
      // 2026-11-15): menu beresep mengurangi bahan per porsi;
      // bundle mengurangi lewat resep komponennya. Stok tidak
      // pernah minus — berhenti di 0.
      final kebutuhan = <String, double>{};
      for (final c in _cart) {
        // Potongan stok mengikuti resep varian yang dipilih
        // kasir (v0.40.0): nama varian dari teks varian
        // keranjang ('<varian> · <gula>' → nama variannya).
        kebutuhanBahan(c.menu, _menus, ingredients: _ingredients, namaVarian: namaVarianDariTeks(c.variant)).forEach((idBahan, qty) {
          kebutuhan[idBahan] = (kebutuhan[idBahan] ?? 0) + qty * c.qty;
        });
      }
      if (kebutuhan.isNotEmpty) {
        for (final ing in _ingredients) {
          final pakai = kebutuhan[ing.id];
          if (pakai != null && pakai > 0) {
            final sebelum = ing.stock;
            ing.stock = ing.stock - pakai < 0 ? 0 : ing.stock - pakai;
            if (ing.stock != sebelum) {
              _catatMutasi(ing, 'jual', ing.stock - sebelum, catatan: 'Terpotong penjualan');
            }
          }
        }
      }
      _cart.clear();
    });
    // Transaksi yang baru ditambahkan _checkout selalu yang
    // terakhir di daftar pada titik ini (sinkron belum
    // berjalan di sela ini) — simpan untuk tombol Cetak
    // Struk di dialog sesudah bayar.
    if (_transactions.isNotEmpty) _txTerakhirCheckout = _transactions.last;
    _simpanDraft();
    _extraBerubah();
    LocalStore.saveTransactions(_transactions);
    LocalStore.saveIngredients(_ingredients);
    _tandaiKotor('transactions');
    _tandaiKotor('ingredients');
    _jadwalkanSinkron();
    _periksaStokNotifikasi();
  }

  // ---------- Kitchen ----------
  void _advanceKitchen(KitchenOrder order) {
    setState(() {
      switch (order.status) {
        case KitchenStatus.baru:
          order.status = KitchenStatus.dimasak;
        case KitchenStatus.dimasak:
          order.status = KitchenStatus.selesai;
        case KitchenStatus.selesai:
          _kitchen.remove(order);
      }
    });
    _simpanDraft();
  }

  /// Tumpukan layar utama dengan pudar singkat saat pindah tab
  /// (permintaan Adnan 2026-11-14): perpindahan menu terasa halus
  /// ±200 mdtk, BUKAN dorongan halaman. Keadaan tiap layar tetap
  /// utuh karena IndexedStack-nya sendiri tidak berubah.
  Widget _tumpukanLayar(List<Widget> screens, int index) {
    return Stack(
      children: [
        TweenAnimationBuilder<double>(
          key: ValueKey(index),
          tween: Tween(begin: 0.45, end: 1),
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          builder: (_, v, child) => Opacity(opacity: v, child: child),
          // Tarik jauh ke bawah di halaman mana pun = sinkron
          // Supabase lewat detektor _padaNotifikasiGulir (bukan
          // RefreshIndicator bawaan yang terlalu mudah terpicu).
          child: NotificationListener<ScrollNotification>(
            onNotification: _padaNotifikasiGulir,
            child: IndexedStack(index: index, children: screens),
          ),
        ),
        // Indikator tarikan: lingkaran panah segar meluncur
        // turun & berputar mengikuti jauhnya tarikan.
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: ValueListenableBuilder<double>(
            valueListenable: _tarikProgres,
            builder: (_, p, _) {
              if (p <= 0) return const SizedBox.shrink();
              return IgnorePointer(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: Transform.translate(
                    offset: Offset(0, -40 + 54 * p),
                    child: Opacity(
                      opacity: p.clamp(0.15, 1.0),
                      child: ValueListenableBuilder<bool>(
                        valueListenable: _tarikSiap,
                        builder: (_, siap, _) => Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            // Siap (ambang tercapai): lingkaran
                            // hijau penuh = "lepas sekarang,
                            // aplikasi akan menyegar".
                            color: siap ? AppColors.accent : AppColors.card,
                            shape: BoxShape.circle,
                            border: Border.all(color: siap ? AppColors.accent : AppColors.border),
                            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.10), blurRadius: 8, offset: const Offset(0, 2))],
                          ),
                          child: Transform.rotate(
                            angle: p * 3.5,
                            child: Icon(Ikon.refresh, size: 20, color: siap ? Colors.white : AppColors.accent),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        // Lapisan shimmer selama penyegaran tarik-ke-bawah.
        if (_menyegarkan) const Positioned.fill(child: ShimmerSkeleton()),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_splashSelesai) {
      return const SplashScreen();
    }
    // Data lokal belum siap sesudah layar pembuka selesai:
    // rangka shimmer. Shimmer HANYA tampil saat muat awal dan
    // saat tarik jauh untuk menyegarkan (keputusan Adnan
    // 2026-11-15 12:04) — tidak pernah dari sinkron otomatis
    // atau tarikan kecil saat menggulir biasa.
    if (!_ready) {
      return const Scaffold(body: ShimmerSkeleton());
    }
    // Pemasangan pertama (v0.54.0): satu layar pilihan —
    // Sudah Punya Usaha (Kode Usaha/QR, semua data termuat,
    // lalu login) atau Usaha Baru (akun Owner pertama, kode
    // dibuatkan). Perangkat yang sudah onboard tidak pernah
    // melihat layar ini.
    if (!_settings.onboarded) {
      return LayarMasukAwal(
        onGabung: _gabungUsaha,
        onUsahaBaru: _buatUsahaBaru,
        kodeAwal: _settings.businessKey,
      );
    }
    // Login kasir PIN (v0.50.0): HANYA bila daftar kasir
    // tidak kosong. Instalasi lama tanpa kasir tidak pernah
    // melihat layar ini — aplikasi jalan persis seperti
    // sebelumnya sampai pemilik menambahkan kasir pertama.
    if (_kasir.isNotEmpty && _kasirLogin == null) {
      return LoginKasirScreen(
        kasir: _kasir,
        businessName: _settings.businessName,
        onLogin: _kasirMasuk,
        pinPemilikHash: _settings.pinHash,
        onJadikanOwner: _jadikanOwner,
        periksaMasuk: _periksaMasukKasir,
        onLoginSuperadmin: _superadminMasuk,
        penjagaSuperadmin: _penjagaSuperadmin,
        onPenjagaSuperadminBerubah: (p) {
          _penjagaSuperadmin = p;
          LocalStore.savePenjagaSuperadmin(p);
        },
      );
    }
    final screens = <Widget>[
      BerandaScreen(
        businessName: _settings.businessName,
        branch: _settings.activeBranch,
        branches: _settings.branches,
        transactions: _transactions,
        syncStatus: _syncStatus,
        onSyncTap: _syncTap,
        kitchenActive: _kitchen.length,
        kitchenEnabled: _settings.kitchenEnabled,
        menuCount: _menus.length,
        noticeCount: _belumDibaca,
        onOpenKasir: () => setState(() => _index = 1),
        onNavigate: (i) => setState(() => _index = i),
        onManageIngredients: _openKelolaStok,
        onSwitchBranch: _switchBranch,
        onOpenNotices: _openNotices,
        onOpenRiwayat: _openRiwayat,
        onOpenPengeluaran: _openPengeluaran,
        aksesPenuh: _aksesPenuh,
        infoUpdate: _infoUpdate,
        onTapUpdate: _infoUpdate == null ? null : () => _mulaiUpdate(_infoUpdate!),
      ),
      // Gerbang PIN pemilik lama: kasir terkunci sampai PIN
      // benar dimasukkan (hanya bila pemilik mengatur PIN;
      // sekali per sesi). Begitu ada akun (v0.52.0), login
      // akun yang menentukan hak — gerbang ini tidak lagi
      // menghalangi kasir yang sudah login.
      if (_kasir.isEmpty && _settings.pinHash.isNotEmpty && !_kasirUnlocked)
        PinGateScreen(
          pinHash: _settings.pinHash,
          businessName: _settings.businessName,
          onUnlock: () => setState(() => _kasirUnlocked = true),
        )
      else
        KasirScreen(
          cart: _cart,
          menus: _menus,
        servicePercent: _settings.servicePercent,
        taxPercent: _settings.taxPercent,
        kitchenEnabled: _settings.kitchenEnabled,
        onAdd: _addToCart,
        onInc: _inc,
        onDec: _dec,
        onRemove: _remove,
        onCheckout: _checkout,
        onCetakStrukTerakhir: _cetakStrukTerakhir,
        sesiTerbuka: _sesiTerbuka != null,
        onBukaKasir: _bukaKasirDariKasir,
        onTutupKasir: _tutupKasirDariKasir,
        promos: _promos,
        // Draf kasir (v0.16.0): nilai awal hanya dikirim
        // sesudah data selesai dimuat (_ready) supaya layar
        // Kasir tidak menerapkan draf kosong lebih dulu.
        jenisAwal: _ready ? _draftJenis : null,
        promoIdAwal: _ready ? _draftPromoId : null,
        onJenisBerubah: _jenisBerubah,
        onPromoBerubah: _promoBerubah,
        kategoriList: _ready ? _kategoriEfektif : null,
      ),
      ProdukScreen(
        menus: _menus,
        onAdd: _addMenu,
        onChanged: _menuChanged,
        onDelete: _deleteMenu,
        branchName: _settings.activeBranch.name,
        ingredients: _ingredients,
        onBulkPrice: _applyBulkPrice,
        onImport: _importMenus,
        businessName: _settings.businessName,
        kategoriList: _ready ? _kategoriEfektif : null,
        onTambahKategori: _tambahKategori,
        onUbahNamaKategori: _ubahNamaKategori,
        onHapusKategori: _hapusKategori,
        bolehKelola: _aksesPenuh,
      ),
      DapurScreen(orders: _kitchen, onAdvance: _advanceKitchen),
      LaporanScreen(
        transactions: _transactions,
        branchId: _settings.activeBranchId,
        onOpenRiwayat: _openRiwayat,
        onOpenBulanan: _openBulanan,
        onOpenPajak: _openPajak,
        onOpenLabaRugi: _openLabaRugi,
        onOpenNeraca: _openNeraca,
        onOpenArusKas: _openArusKas,
        onOpenArusStok: _openArusStok,
        onOpenPersediaan: _openPersediaan,
        onOpenPembelian: _openPembelian,
        onOpenHutang: _openHutang,
        onOpenPromo: _openPromo,
        onOpenMarginTipis: _openMarginTipis,
        onOpenPengunjung: _openPengunjung,
        onOpenKas: _openKas,
        onOpenPerKategori: _openPerKategori,
        onOpenPerFaktur: _openPerFaktur,
      ),
      StokScreen(
        ingredients: _ingredients,
        onAdd: _addIngredient,
        onChanged: _ingredientChanged,
        onDelete: _deleteIngredient,
        queryAwal: _stokQueryAwal,
        queryAwalKode: _stokFokusKode,
        onBarangMasuk: _barangMasuk,
        onOpname: _opname,
        onOpnameBanyak: _openOpname,
        onSatuanResepBerubah: _satuanResepBerubah,
        onBukaRiwayat: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => RiwayatMutasiScreen(mutasi: _mutasi, ingredients: _ingredients)),
        ),
        bolehKelola: _aksesPenuh,
      ),
      if (_kasirBiasa)
        PengaturanKasirScreen(
          namaKasir: _kasirLogin?.nama ?? '',
          namaTemaWarna: namaPresetWarnaTema(_settings.warnaTema),
          onOpenWarnaTema: _openWarnaTema,
          statusPrinter: _desainStruk.printerSiap ? (_desainStruk.namaPrinter.isEmpty ? 'Terhubung' : _desainStruk.namaPrinter) : 'Belum diatur',
          onOpenPrinter: _openPrinterKasir,
          statusSesiKasir: _sesiTerbuka == null ? 'Belum dibuka' : 'Buka sejak ${SesiKasirScreen.teksTglSingkat(_sesiTerbuka!.dibukaPada)} ${SesiKasirScreen.teksJam(_sesiTerbuka!.dibukaPada)}',
          onOpenSesiKasir: _openSesiKasir,
          onOpenCabang: _openCabang,
          onGantiKasir: _gantiKasir,
        )
      else
        PengaturanScreen(
        businessName: _settings.businessName,
        businessAddress: _settings.businessAddress,
        businessPhone: _settings.businessPhone,
        servicePercent: _settings.servicePercent,
        taxPercent: _settings.taxPercent,
        menuCount: _menus.length,
        ingredientCount: _ingredients.length,
        onServicePercentChanged: (v) => _settingChanged(() => _settings.servicePercent = v),
        onTaxPercentChanged: (v) => _settingChanged(() => _settings.taxPercent = v),
        kitchenEnabled: _settings.kitchenEnabled,
        onKitchenEnabledChanged: (v) => _settingChanged(() {
          _settings.kitchenEnabled = v;
          if (!v && _index == 3) _index = 0;
        }),
        onManageMenus: _openKelolaMenu,
        onManageIngredients: _openKelolaStok,
        branches: _settings.branches,
        activeBranchId: _settings.activeBranchId,
        pinSet: _settings.pinHash.isNotEmpty,
        onSwitchBranch: _switchBranch,
        onOpenProfile: _openProfile,
        onOpenPinSettings: _openPinSettings,
        onOpenBranchWizard: _openBranchWizard,
        onEditBranch: _bukaUbahCabang,
        onDeleteBranch: _hapusCabang,
        onOpenCabang: _openCabang,
        businessPhotoPath: _settings.businessPhotoPath,
        businessPhotoUrl: _settings.businessPhotoUrl,
        cloudSyncEnabled: _settings.cloudSyncEnabled,
        onCloudSyncChanged: (v) => _settingChanged(() => _settings.cloudSyncEnabled = v),
        statusSinkronRingkasan: _ringkasanStatusSinkron,
        onOpenSyncStatus: _openSyncStatus,
        modeTema: _settings.modeTema,
        onModeTemaChanged: (v) {
          _settingChanged(() => _settings.modeTema = v);
          widget.onModeTema(v, true);
        },
        namaTemaWarna: namaPresetWarnaTema(_settings.warnaTema),
        onOpenWarnaTema: _openWarnaTema,
        onCekUpdate: _cekUpdateManual,
        statusSesiKasir: _sesiTerbuka == null ? 'Belum dibuka' : 'Buka sejak ${SesiKasirScreen.teksTglSingkat(_sesiTerbuka!.dibukaPada)} ${SesiKasirScreen.teksJam(_sesiTerbuka!.dibukaPada)}',
        onOpenSesiKasir: _openSesiKasir,
        statusPrinter: _desainStruk.printerSiap ? (_desainStruk.namaPrinter.isEmpty ? 'Terhubung' : _desainStruk.namaPrinter) : 'Belum diatur',
        onOpenStruk: _openDesainStruk,
        onResetTotal: _resetTotal,
        onHapusSemuaMenu: _hapusSemuaMenu,
        onOpenResetPenjualan: _openResetPenjualan,
        onOpenResetStok: _openResetStok,
        jumlahKasir: _kasir.length,
        onOpenKelolaKasir: _openKelolaKasir,
        jumlahPerangkatAktif: _loginPerangkat.where((c) => c.aktif).length,
        onOpenPerangkatLog: _openPerangkatLog,
        kodeUsaha: _settings.businessKey,
        onOpenTambahPerangkat: _settings.businessKey.isEmpty ? null : _openTambahPerangkat,
        onKeluarUsaha: _keluarUsaha,
      ),
      // Menu khusus HPP & Margin (v0.26.0): halaman utama
      // kedelapan — masuk sidebar tablet & drawer HP lewat
      // daftar navigasi, bukan bar bawah.
      HppMarginScreen(
        menus: _menus,
        ingredients: _ingredients,
        transactions: _transactions,
        branchId: _settings.activeBranchId,
        batasTipis: _settings.batasMarginTipis,
        batasCukup: _settings.batasMarginCukup,
        targetMargin: _settings.targetMargin,
        onSimpanPengaturan: _simpanPengaturanMargin,
        onUbahHarga: _ubahHargaDariMargin,
        onAturResep: _bukaEditorMenuLangsung,
        onBukaResep: _bukaHalamanResep,
        onIsiHargaBahan: _isiHargaBahan,
        onSimpanBiaya: _simpanBiayaMenu,
        onUbahHargaOjol: _ubahHargaOjolDariMargin,
        onAturResepVarian: _bukaEditorMenuVarian,
        onUbahHargaVarian: _ubahHargaVarianDariMargin,
        onSimpanBiayaVarian: _simpanBiayaVarian,
        onUbahHargaOjolVarian: _ubahHargaOjolVarianDariMargin,
      ),
    ];

    // Indeks layar yang tampil di navigasi. Dapur (indeks 3)
    // hilang dari SEMUA navigasi saat fiturnya dimatikan di
    // Pengaturan/wizard.
    final visible = <int>[
      for (var i = 0; i < _navItems.length; i++)
        if ((i != 3 || _settings.kitchenEnabled) && (_aksesPenuh || !_halamanKhususOwner.contains(i))) i,
    ];
    // Kasir biasa tidak pernah berdiri di halaman khusus
    // Owner (v0.52.0) — walau _index sempat menunjuk ke sana
    // (ganti akun / sinkron menurunkan peran), yang tampil
    // Beranda. _kasirMasuk & penerapan sinkron juga memulangkan
    // _index ke 0; ini jaring terakhirnya di tampilan.
    final indexEfektif = (_kasirBiasa && _halamanKhususOwner.contains(_index)) ? 0 : _index;
    // Bar bawah HP (urutan pilihan): Beranda, Kasir, Produk, Dapur —
    // Produk masuk bar atas permintaan Adnan (meniru Bisakasir);
    // sisanya di sidebar geser 'Lainnya'. Tablet: semua tampil.
    const barOrder = [0, 1, 2, 3];
    final mainNav = <int>[for (final i in barOrder) if (visible.contains(i)) i];
    final drawerNav = <int>[for (final i in visible) if (!mainNav.contains(i)) i];

    final shell = LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 900;
        if (wide) {
          return Scaffold(
            body: SafeArea(
              child: Row(
                children: [
                  _SideBar(
                    index: indexEfektif,
                    items: visible,
                    kitchenCount: _kitchen.where((o) => o.status == KitchenStatus.baru).length,
                    onChanged: (i) => setState(() => _index = i),
                    businessName: _settings.businessName,
                    branchName: _settings.activeBranch.name,
                    businessPhotoPath: _settings.businessPhotoPath,
                    businessPhotoUrl: _settings.businessPhotoUrl,
                    unreadCount: _belumDibaca,
                    onOpenProfile: _openProfile,
                    onOpenSyncStatus: _openSyncStatus,
                    onOpenPin: _openPinSettings,
                    onOpenNotices: _openNotices,
                    onOpenAbout: () => showAppInfoDialog(context),
                    onOpenPengeluaran: _openPengeluaran,
                    namaKasirLogin: _kasirLogin?.nama,
                    onGantiKasir: _kasir.isEmpty ? null : _gantiKasir,
                    aksesPenuh: _aksesPenuh,
                  ),
                  Expanded(child: _tumpukanLayar(screens, indexEfektif)),
                ],
              ),
            ),
          );
        }
        return Scaffold(
          key: _phoneScaffoldKey,
          // Atas dilindungi SafeArea supaya judul tidak tertutup status bar.
          // Bawah tidak perlu: NavigationBar sudah menjaga jarak dari
          // tombol navigasi Android.
          body: SafeArea(
            bottom: false,
            child: _tumpukanLayar(screens, indexEfektif),
          ),
          // Menu utama (Beranda, Kasir, Produk, Dapur) tinggal di
          // bar bawah; menu lain (Laporan, Stok, Pengaturan) pindah
          // ke sidebar geser yang dibuka dari tombol 'Lainnya' —
          // permintaan Adnan 2026-11-14: bar bawah lega, menu
          // harian gampang dijangkau.
          drawer: _PhoneDrawer(
            index: indexEfektif,
            items: drawerNav,
            businessName: _settings.businessName,
            businessPhotoPath: _settings.businessPhotoPath,
            businessPhotoUrl: _settings.businessPhotoUrl,
            unreadCount: _belumDibaca,
            onSelect: (i) => setState(() => _index = i),
            onOpenProfile: _openProfile,
            onOpenSyncStatus: _openSyncStatus,
            onOpenPin: _openPinSettings,
            onOpenNotices: _openNotices,
            onOpenAbout: () => showAppInfoDialog(context),
            onOpenPengeluaran: _openPengeluaran,
            namaKasirLogin: _kasirLogin?.nama,
            onGantiKasir: _kasir.isEmpty ? null : _gantiKasir,
            aksesPenuh: _aksesPenuh,
          ),
          bottomNavigationBar: Builder(
            builder: (barCtx) => BarNavigasiBawah(
              // Sedang di menu drawer → sorot 'Lainnya'.
              selectedIndex: mainNav.contains(indexEfektif) ? mainNav.indexOf(indexEfektif) : mainNav.length,
              onTap: (pos) {
                if (pos == mainNav.length) {
                  Scaffold.of(barCtx).openDrawer();
                } else {
                  setState(() => _index = mainNav[pos]);
                }
              },
              items: [
                for (final i in mainNav)
                  TujuanBar(
                    icon: _navItems[i].icon,
                    selectedIcon: _navItems[i].selectedIcon,
                    label: _navItems[i].label,
                    badge: i == 3 ? _kitchen.where((o) => o.status == KitchenStatus.baru).length : 0,
                  ),
                const TujuanBar(icon: Ikon.menu, selectedIcon: Ikon.menu, label: 'Lainnya'),
              ],
            ),
          ),
        );
      },
    );

    // Perayaan sesudah wizard: bundaran melebar lalu menyusut
    // membuka Beranda di belakangnya.
    final denganPerayaan = _celebrate
        ? Stack(
            children: [
              shell,
              Positioned.fill(
                child: SetupCelebration(
                  judul: 'Toko Sudah Siap!',
                  subjudul: '${_settings.businessName} · ${_settings.activeBranch.name}',
                  onSelesai: () => setState(() => _celebrate = false),
                ),
              ),
            ],
          )
        : shell;

    // Tombol kembali Android (permintaan Adnan): di menu lain →
    // pulang ke Beranda; di Beranda → tekan DUA kali untuk keluar.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || _celebrate) return;
        if (_phoneScaffoldKey.currentState?.isDrawerOpen ?? false) {
          _phoneScaffoldKey.currentState?.closeDrawer();
          return;
        }
        if (_index != 0) {
          setState(() => _index = 0);
          return;
        }
        final kini = DateTime.now();
        if (_lastBackPress != null && kini.difference(_lastBackPress!) < const Duration(seconds: 2)) {
          SystemNavigator.pop();
          return;
        }
        _lastBackPress = kini;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tekan sekali lagi untuk keluar'), duration: Duration(seconds: 2)),
        );
      },
      child: denganPerayaan,
    );
  }
}

/// Satu baris pintasan di drawer/sidebar (Profil, Status
/// Sinkronisasi, PIN, Pemberitahuan, Info) — isi sidebar ditambah
/// atas permintaan Adnan 2026-11-15 ('isinya masih sedikit').
class _BarisPintasan extends StatelessWidget {
  const _BarisPintasan({required this.icon, required this.label, required this.onTap, this.badge = 0});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: ListTile(
          dense: true,
          minTileHeight: 48,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.sm)),
          leading: Icon(icon, color: AppColors.muted, size: 24),
          title: Text(label, style: AppText.body.copyWith(fontWeight: FontWeight.w500)),
          trailing: badge > 0 ? StatusChip(label: '$badge', color: AppColors.danger) : null,
          onTap: onTap,
        ),
      ),
    );
  }
}

/// Avatar usaha 40px: foto profil usaha bila ada, selain itu
/// kotak aksen + ikon kafe seperti sebelumnya.
class _AvatarUsaha extends StatelessWidget {
  const _AvatarUsaha({required this.path, this.url});
  final String? path;

  /// Alamat logo di awan (v0.58.0): perangkat yang belum
  /// punya berkas lokalnya mengunduh dari sini.
  final String? url;

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(AppRadius.sm)),
      child: Icon(Ikon.local_cafe, color: AppColors.card, size: 20),
    );
    return FotoAwanTampil(
      kunciCache: kunciCacheLogo(url),
      pathLokal: path,
      url: url,
      fallback: fallback,
      width: 40,
      height: 40,
      radius: AppRadius.sm,
    );
  }
}

/// Sidebar geser (drawer) khusus HP: menampung menu selain tiga menu
/// utama di bar bawah. Tampilannya meniru sidebar tablet supaya
/// rasanya satu keluarga.
class _PhoneDrawer extends StatelessWidget {
  const _PhoneDrawer({
    required this.index,
    required this.items,
    required this.businessName,
    required this.businessPhotoPath,
    this.businessPhotoUrl,
    required this.unreadCount,
    required this.onSelect,
    required this.onOpenProfile,
    required this.onOpenSyncStatus,
    required this.onOpenPin,
    required this.onOpenNotices,
    required this.onOpenAbout,
    required this.onOpenPengeluaran,
    this.namaKasirLogin,
    this.onGantiKasir,
    this.aksesPenuh = true,
  });
  final int index;

  /// Indeks layar yang masuk drawer (menu selain bar bawah).
  final List<int> items;
  final String businessName;
  final String? businessPhotoPath;
  final String? businessPhotoUrl;
  final int unreadCount;
  final ValueChanged<int> onSelect;
  final VoidCallback onOpenProfile;
  final VoidCallback onOpenSyncStatus;
  final VoidCallback onOpenPin;
  final VoidCallback onOpenNotices;
  final VoidCallback onOpenAbout;

  /// Pengeluaran (v0.57.0): boleh untuk kasir juga.
  final VoidCallback onOpenPengeluaran;

  /// Login kasir PIN (v0.50.0): nama kasir yang sedang login
  /// + jalan Ganti Kasir. Null = login tidak aktif, baris
  /// pintasannya tidak tampil.
  final String? namaKasirLogin;
  final VoidCallback? onGantiKasir;

  /// Role Owner/Kasir (v0.52.0): false = kasir biasa, pintasan
  /// khusus Owner (Profil Usaha, Status Sinkronisasi, PIN
  /// Kasir) disembunyikan.
  final bool aksesPenuh;

  @override
  Widget build(BuildContext context) {
    return Drawer(
      backgroundColor: AppColors.card,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.xl, AppSpacing.xl, AppSpacing.md),
              child: Row(
                children: [
                  _AvatarUsaha(path: businessPhotoPath, url: businessPhotoUrl),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(appName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.subtitle.copyWith(fontWeight: FontWeight.w800)),
                        Text(businessName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption.copyWith(color: AppColors.muted)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.lg, AppSpacing.xl, AppSpacing.sm),
              child: Text('MENU LAINNYA', style: AppText.caption.copyWith(color: AppColors.muted, fontWeight: FontWeight.w700)),
            ),
            for (final i in items)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
                child: Material(
                  color: index == i ? AppColors.accent : Colors.transparent,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  child: ListTile(
                    dense: true,
                    minTileHeight: 48,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.sm)),
                    leading: Icon(
                      index == i ? _navItems[i].selectedIcon : _navItems[i].icon,
                      color: index == i ? Colors.white : AppColors.muted,
                      size: 24,
                    ),
                    title: Text(
                      _navItems[i].label,
                      style: AppText.body.copyWith(
                        fontWeight: index == i ? FontWeight.w700 : FontWeight.w500,
                        color: index == i ? Colors.white : AppColors.ink,
                      ),
                    ),
                    onTap: () {
                      Navigator.of(context).pop();
                      onSelect(i);
                    },
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.lg, AppSpacing.xl, AppSpacing.sm),
              child: Text('PINTASAN', style: AppText.caption.copyWith(color: AppColors.muted, fontWeight: FontWeight.w700)),
            ),
            if (aksesPenuh) ...[
              _BarisPintasan(
                icon: Ikon.storefront_outlined,
                label: 'Profil Usaha',
                onTap: () {
                  Navigator.of(context).pop();
                  onOpenProfile();
                },
              ),
              _BarisPintasan(
                icon: Ikon.cloud_sync_outlined,
                label: 'Status Sinkronisasi',
                onTap: () {
                  Navigator.of(context).pop();
                  onOpenSyncStatus();
                },
              ),
              _BarisPintasan(
                icon: Ikon.pin_outlined,
                label: 'PIN Kasir',
                onTap: () {
                  Navigator.of(context).pop();
                  onOpenPin();
                },
              ),
            ],
            _BarisPintasan(
              icon: Ikon.account_balance_wallet_outlined,
              label: 'Pengeluaran',
              onTap: () {
                Navigator.of(context).pop();
                onOpenPengeluaran();
              },
            ),
            _BarisPintasan(
              icon: Ikon.notifications_outlined,
              label: 'Pemberitahuan',
              badge: unreadCount,
              onTap: () {
                Navigator.of(context).pop();
                onOpenNotices();
              },
            ),
            _BarisPintasan(
              icon: Ikon.info_outlined,
              label: 'Info Aplikasi',
              onTap: () {
                Navigator.of(context).pop();
                onOpenAbout();
              },
            ),
            if (onGantiKasir != null)
              _BarisPintasan(
                icon: Ikon.logout,
                label: namaKasirLogin == null ? 'Ganti Kasir' : 'Ganti Kasir · $namaKasirLogin',
                onTap: () {
                  Navigator.of(context).pop();
                  onGantiKasir!();
                },
              ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Text('$appName v$appVersion', style: AppText.caption.copyWith(color: AppColors.muted)),
            ),
          ],
        ),
      ),
    );
  }
}

class _SideBar extends StatelessWidget {
  const _SideBar({
    required this.index,
    required this.items,
    required this.onChanged,
    required this.kitchenCount,
    required this.businessName,
    required this.branchName,
    required this.businessPhotoPath,
    this.businessPhotoUrl,
    required this.unreadCount,
    required this.onOpenProfile,
    required this.onOpenSyncStatus,
    required this.onOpenPin,
    required this.onOpenNotices,
    required this.onOpenAbout,
    required this.onOpenPengeluaran,
    this.namaKasirLogin,
    this.onGantiKasir,
    this.aksesPenuh = true,
  });
  final int index;

  /// Indeks layar yang tampil (Dapur bisa hilang saat fiturnya mati).
  final List<int> items;
  final ValueChanged<int> onChanged;
  final int kitchenCount;
  final String businessName;
  final String branchName;
  final String? businessPhotoPath;
  final String? businessPhotoUrl;
  final int unreadCount;
  final VoidCallback onOpenProfile;
  final VoidCallback onOpenSyncStatus;
  final VoidCallback onOpenPin;
  final VoidCallback onOpenNotices;
  final VoidCallback onOpenAbout;

  /// Pengeluaran (v0.57.0): boleh untuk kasir juga.
  final VoidCallback onOpenPengeluaran;

  /// Login kasir PIN (v0.50.0): lihat _PhoneDrawer.
  final String? namaKasirLogin;
  final VoidCallback? onGantiKasir;

  /// Role Owner/Kasir (v0.52.0): lihat _PhoneDrawer.
  final bool aksesPenuh;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 218,
      decoration: BoxDecoration(
        color: AppColors.card,
        border: Border(right: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.xl, AppSpacing.xl, AppSpacing.sm),
            child: Row(
              children: [
                _AvatarUsaha(path: businessPhotoPath, url: businessPhotoUrl),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(businessName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.subtitle.copyWith(fontWeight: FontWeight.w800)),
                      Text(appName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption.copyWith(color: AppColors.muted)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
            child: Row(
              children: [
                Icon(Ikon.circle, size: 8, color: AppColors.accent),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text('Cabang aktif: $branchName', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption.copyWith(color: AppColors.muted)),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          // Daftar menu bisa digulir — 8 menu di layar pendek tidak
          // boleh meluber (tes tablet 800px menangkap luber 5px).
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  for (final i in items)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
                      child: Material(
                        color: index == i ? AppColors.accent : Colors.transparent,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        child: ListTile(
                          dense: true,
                          minTileHeight: 44,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.sm)),
                          leading: Icon(
                            index == i ? _navItems[i].selectedIcon : _navItems[i].icon,
                            color: index == i ? Colors.white : AppColors.muted,
                            size: 24,
                          ),
                          title: Text(
                            _navItems[i].label,
                            style: AppText.body.copyWith(
                              fontWeight: index == i ? FontWeight.w700 : FontWeight.w500,
                              color: index == i ? Colors.white : AppColors.ink,
                            ),
                          ),
                          trailing: (i == 3 && kitchenCount > 0) ? StatusChip(label: '$kitchenCount baru', color: AppColors.danger) : null,
                          onTap: () => onChanged(i),
                        ),
                      ),
                    ),
                  const Divider(height: AppSpacing.xl, indent: AppSpacing.xl, endIndent: AppSpacing.xl),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(AppSpacing.xl, 0, AppSpacing.xl, AppSpacing.sm),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text('PINTASAN', style: AppText.caption.copyWith(color: AppColors.muted, fontWeight: FontWeight.w700)),
                    ),
                  ),
                  if (aksesPenuh) ...[
                    _BarisPintasan(icon: Ikon.storefront_outlined, label: 'Profil Usaha', onTap: onOpenProfile),
                    _BarisPintasan(icon: Ikon.cloud_sync_outlined, label: 'Status Sinkronisasi', onTap: onOpenSyncStatus),
                    _BarisPintasan(icon: Ikon.pin_outlined, label: 'PIN Kasir', onTap: onOpenPin),
                  ],
                  _BarisPintasan(icon: Ikon.account_balance_wallet_outlined, label: 'Pengeluaran', onTap: onOpenPengeluaran),
                  _BarisPintasan(icon: Ikon.notifications_outlined, label: 'Pemberitahuan', badge: unreadCount, onTap: onOpenNotices),
                  _BarisPintasan(icon: Ikon.info_outlined, label: 'Info Aplikasi', onTap: onOpenAbout),
                  if (onGantiKasir != null)
                    _BarisPintasan(
                      icon: Ikon.logout,
                      label: namaKasirLogin == null ? 'Ganti Kasir' : 'Ganti Kasir · $namaKasirLogin',
                      onTap: onGantiKasir!,
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Text('Data tersimpan di perangkat ini.\n\n$appName v$appVersion', style: AppText.caption.copyWith(color: AppColors.muted)),
          ),
        ],
      ),
    );
  }
}
