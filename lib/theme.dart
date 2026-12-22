import 'package:flutter/material.dart';

// ============================================================
// Token desain Avorea POS — aturan lengkapnya di DESIGN.md.
// File layar TIDAK boleh menulis Color(0x...), fontSize, atau
// BorderRadius.circular sendiri; semua lewat token di sini
// atau komponen bersama di widgets.dart.
// ============================================================

/// Satu komponen warna yang bisa diatur pemilik di halaman
/// Warna Tema (v0.51.0). [kunci] = nama field AppColors-nya.
class KomponenWarnaTema {
  const KomponenWarnaTema(this.kunci, this.label, this.keterangan);
  final String kunci;
  final String label;
  final String keterangan;
}

/// Komponen yang bisa diatur, urutan tampil di halaman Warna Tema.
const komponenWarnaTema = <KomponenWarnaTema>[
  KomponenWarnaTema('accent', 'Warna Utama', 'Tombol utama, chip terpilih, penanda aktif'),
  KomponenWarnaTema('bg', 'Latar Belakang', 'Latar semua halaman'),
  KomponenWarnaTema('card', 'Kartu', 'Permukaan kartu dan lembar'),
  KomponenWarnaTema('ink', 'Teks', 'Tulisan utama'),
  KomponenWarnaTema('muted', 'Teks Redup', 'Tulisan pendukung dan keterangan'),
  KomponenWarnaTema('border', 'Garis', 'Garis tepi kartu dan pemisah'),
  KomponenWarnaTema('accentSoft', 'Aksen Lembut', 'Latar keadaan terpilih dan sorotan halus'),
  KomponenWarnaTema('warning', 'Peringatan', 'Tanda hati-hati dan stok menipis'),
  KomponenWarnaTema('danger', 'Bahaya', 'Hapus, batal, dan kesalahan'),
];

/// Warna bawaan persis sebelum v0.51.0 — tanpa override apa pun
/// tampilan WAJIB sama piksel dengan versi lama (kafe pilot
/// tidak boleh melihat perubahan sesudah update).
const _bawaanTerang = <String, int>{
  'accent': 0xFF059669,
  'bg': 0xFFF7F7F5,
  'card': 0xFFFFFFFF,
  'ink': 0xFF111827,
  'muted': 0xFF6B7280,
  'border': 0xFFE5E7EB,
  'accentSoft': 0xFFECFDF5,
  'warning': 0xFFD97706,
  'danger': 0xFFDC2626,
};
const _bawaanGelap = <String, int>{
  'accent': 0xFF059669,
  'bg': 0xFF121614,
  'card': 0xFF1C211E,
  'ink': 0xFFF3F5F4,
  'muted': 0xFF9BA6A0,
  'border': 0xFF2D3531,
  'accentSoft': 0xFF0C2B21,
  'warning': 0xFFD97706,
  'danger': 0xFFDC2626,
};

/// Warna efektif satu komponen untuk mode tertentu. [override]
/// bawaan = override yang sedang terpasang di [AppColors];
/// halaman Warna Tema mengoper petanya sendiri supaya pratinjau
/// mode yang sedang diedit benar walau aplikasi di mode lain.
Color warnaKomponenTema(String kunci, {required bool gelap, Map<String, Map<String, int>>? override}) {
  final ov = (override ?? AppColors.overrideSemua)[gelap ? 'gelap' : 'terang']?[kunci];
  if (ov != null) return Color(ov);
  return Color((gelap ? _bawaanGelap : _bawaanTerang)[kunci]!);
}

/// Tema siap pakai: pasangan set terang + gelap sekaligus.
/// Satu aksen hemat di dasar netral, tanpa gradasi — terasa
/// seperti tema aplikasi kasir beneran, bukan pelangi.
class PresetWarnaTema {
  const PresetWarnaTema(this.nama, this.terang, this.gelap);
  final String nama;
  final Map<String, int> terang;
  final Map<String, int> gelap;

  /// Salinan peta siap simpan (preset const tidak boleh ikut
  /// termutasi saat pemilik mengedit komponen sesudahnya).
  Map<String, Map<String, int>> get peta => {'terang': Map.of(terang), 'gelap': Map.of(gelap)};
}

const presetWarnaTema = <PresetWarnaTema>[
  // Bawaan = tanpa override sama sekali, persis warna lama.
  PresetWarnaTema('Bawaan', {}, {}),
  PresetWarnaTema(
    'Alpukat',
    {
      'accent': 0xFF1E3A2A, 'bg': 0xFFF7F5EC, 'card': 0xFFFFFFFF, 'ink': 0xFF1C2B22,
      'muted': 0xFF6B7A6E, 'border': 0xFFE3E0D2, 'accentSoft': 0xFFFBF0C8,
      'warning': 0xFFB45309, 'danger': 0xFFDC2626,
    },
    {
      'accent': 0xFF3E7C4F, 'bg': 0xFF101A13, 'card': 0xFF1A261D, 'ink': 0xFFEDF3EC,
      'muted': 0xFF9DB3A2, 'border': 0xFF2C3E30, 'accentSoft': 0xFF2A3520,
      'warning': 0xFFD97706, 'danger': 0xFFDC2626,
    },
  ),
  PresetWarnaTema(
    'Kopi',
    {
      'accent': 0xFF7C4A2D, 'bg': 0xFFF7F2EA, 'card': 0xFFFFFDF9, 'ink': 0xFF2B1D12,
      'muted': 0xFF8A7461, 'border': 0xFFE8DCCB, 'accentSoft': 0xFFF3E7D7,
      'warning': 0xFFB45309, 'danger': 0xFFB91C1C,
    },
    {
      'accent': 0xFFA9713F, 'bg': 0xFF16100B, 'card': 0xFF221910, 'ink': 0xFFF3E9DC,
      'muted': 0xFFB49B84, 'border': 0xFF3A2A1B, 'accentSoft': 0xFF33241A,
      'warning': 0xFFD97706, 'danger': 0xFFDC2626,
    },
  ),
  PresetWarnaTema(
    'Laut',
    {
      'accent': 0xFF0369A1, 'bg': 0xFFF4F8FA, 'card': 0xFFFFFFFF, 'ink': 0xFF0F2233,
      'muted': 0xFF64798A, 'border': 0xFFDCE7EE, 'accentSoft': 0xFFE0F2FE,
      'warning': 0xFFD97706, 'danger': 0xFFDC2626,
    },
    {
      'accent': 0xFF2E7FB8, 'bg': 0xFF0B141C, 'card': 0xFF12202C, 'ink': 0xFFEAF2F8,
      'muted': 0xFF93A9BA, 'border': 0xFF22384A, 'accentSoft': 0xFF12303F,
      'warning': 0xFFD97706, 'danger': 0xFFDC2626,
    },
  ),
  PresetWarnaTema(
    'Bara',
    {
      'accent': 0xFFB3402A, 'bg': 0xFFFAF5F1, 'card': 0xFFFFFFFF, 'ink': 0xFF2A1710,
      'muted': 0xFF8A6F63, 'border': 0xFFEDDDD3, 'accentSoft': 0xFFFBE9E2,
      'warning': 0xFFB45309, 'danger': 0xFF991B1B,
    },
    {
      'accent': 0xFFC85A3E, 'bg': 0xFF180E0B, 'card': 0xFF251611, 'ink': 0xFFF7ECE6,
      'muted': 0xFFB99A8D, 'border': 0xFF3D251C, 'accentSoft': 0xFF3A1F16,
      'warning': 0xFFD97706, 'danger': 0xFFDC2626,
    },
  ),
  PresetWarnaTema(
    'Netral',
    {
      'accent': 0xFF374151, 'bg': 0xFFF7F7F7, 'card': 0xFFFFFFFF, 'ink': 0xFF111111,
      'muted': 0xFF6B7280, 'border': 0xFFE5E5E5, 'accentSoft': 0xFFF0F0F0,
      'warning': 0xFFD97706, 'danger': 0xFFDC2626,
    },
    {
      'accent': 0xFF6B7280, 'bg': 0xFF121212, 'card': 0xFF1E1E1E, 'ink': 0xFFF5F5F5,
      'muted': 0xFFA3A3A3, 'border': 0xFF2E2E2E, 'accentSoft': 0xFF262626,
      'warning': 0xFFD97706, 'danger': 0xFFDC2626,
    },
  ),
];

bool _petaWarnaSama(Map<String, int> a, Map<String, int> b) =>
    a.length == b.length && a.entries.every((e) => b[e.key] == e.value);

/// Nama preset yang persis cocok dengan peta ini; 'Kustom'
/// bila pemilik sudah mengedit komponen sendiri.
String namaPresetWarnaTema(Map<String, Map<String, int>> peta) {
  for (final p in presetWarnaTema) {
    if (_petaWarnaSama(p.terang, peta['terang'] ?? const {}) && _petaWarnaSama(p.gelap, peta['gelap'] ?? const {})) {
      return p.nama;
    }
  }
  return 'Kustom';
}

/// Penanda sidik warna tema di ThemeData (v0.51.0): ThemeData
/// berubah identitas tiap override berubah — termasuk komponen
/// yang tidak masuk ThemeData (mis. warning) — sehingga semua
/// widget yang membaca Theme.of dibangun ulang saat warna
/// diganti, tanpa restart. Widget const yang membaca AppColors
/// statis tetap wajib membaca Theme.of (pelajaran lama).
class PenandaWarnaTema extends ThemeExtension<PenandaWarnaTema> {
  const PenandaWarnaTema(this.sidik);
  final int sidik;

  static int sidikDari(Map<String, Map<String, int>> peta) {
    final bagian = <Object?>[];
    for (final mode in const ['terang', 'gelap']) {
      final m = peta[mode] ?? const <String, int>{};
      final kunci = m.keys.toList()..sort();
      for (final k in kunci) {
        bagian.addAll([mode, k, m[k]]);
      }
    }
    return Object.hashAll(bagian);
  }

  @override
  PenandaWarnaTema copyWith({int? sidik}) => PenandaWarnaTema(sidik ?? this.sidik);

  @override
  PenandaWarnaTema lerp(PenandaWarnaTema? other, double t) => t < 0.5 ? this : (other ?? this);

  @override
  bool operator ==(Object other) => other is PenandaWarnaTema && other.sidik == sidik;

  @override
  int get hashCode => sidik.hashCode;
}

class AppColors {
  /// Mode gelap aktif? Diatur KasirFnbApp dari pilihan tema
  /// (Terang / Gelap / Ikuti Sistem). Warna permukaan & teks di
  /// bawah membaca nilai ini; warna aksen tetap sama di dua mode.
  static bool gelap = false;

  /// Override warna per komponen dari halaman Warna Tema
  /// (v0.51.0), terpisah per mode: kunci komponen → nilai ARGB.
  /// Kosong = warna bawaan lama persis. Dipasang KasirFnbApp
  /// dari pengaturan perangkat ini (tidak ikut sinkron).
  static Map<String, int> overrideTerang = {};
  static Map<String, int> overrideGelap = {};

  static Map<String, Map<String, int>> get overrideSemua => {'terang': overrideTerang, 'gelap': overrideGelap};

  static void terapkanOverride(Map<String, Map<String, int>> peta) {
    overrideTerang = Map.of(peta['terang'] ?? const {});
    overrideGelap = Map.of(peta['gelap'] ?? const {});
  }

  static bool _diatur(String kunci) => (gelap ? overrideGelap : overrideTerang).containsKey(kunci);
  static Color _komponen(String kunci) => warnaKomponenTema(kunci, gelap: gelap);

  static Color get accent => _komponen('accent'); // satu aksen hemat
  static Color get warning => _komponen('warning');
  static Color get danger => _komponen('danger');
  static Color get accentSoft => _komponen('accentSoft'); // latar keadaan terpilih
  static Color get ink => _komponen('ink');
  static Color get muted => _komponen('muted');
  static Color get bg => _komponen('bg');
  static Color get card => _komponen('card');
  static Color get border => _komponen('border');

  // Varian turunan: tanpa override warna dasarnya, nilai lama
  // persis; bila dasarnya diatur pemilik, diturunkan dari warna
  // baru supaya tetap menyatu.
  static Color get accentDark {
    if (!_diatur('accent')) return const Color(0xFF047857);
    final hsl = HSLColor.fromColor(accent);
    return hsl.withLightness((hsl.lightness * 0.8).clamp(0.0, 1.0)).toColor();
  }

  static Color get chartBarActive => accent; // batang grafik hari sorotan

  static Color get warningSoft => (_diatur('warning') || _diatur('card'))
      ? Color.alphaBlend(warning.withValues(alpha: gelap ? 0.18 : 0.10), card)
      : (gelap ? const Color(0xFF2E230B) : const Color(0xFFFFFBEB));

  static Color get warningBorder => (_diatur('warning') || _diatur('card'))
      ? Color.alphaBlend(warning.withValues(alpha: gelap ? 0.55 : 0.40), card)
      : (gelap ? const Color(0xFF6B5518) : const Color(0xFFFDE68A));

  static Color get track => (_diatur('border') || _diatur('card')) // rel bar stok
      ? Color.alphaBlend(border.withValues(alpha: 0.55), card)
      : (gelap ? const Color(0xFF242B27) : const Color(0xFFF3F4F6));

  static Color get fieldFill => (_diatur('border') || _diatur('card')) // isi kolom isian
      ? Color.alphaBlend(border.withValues(alpha: 0.35), card)
      : (gelap ? const Color(0xFF242B27) : const Color(0xFFEDF1EE));

  static Color get chartBar => (_diatur('accent') || _diatur('card')) // batang grafik tidak aktif
      ? Color.alphaBlend(accent.withValues(alpha: gelap ? 0.38 : 0.32), card)
      : (gelap ? const Color(0xFF134E3A) : const Color(0xFFA7F3D0));
}

/// Skala jarak — kelipatan 4. Lihat DESIGN.md.
class AppSpacing {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 20.0;
  static const xxl = 24.0;
  static const xxxl = 32.0;
}

/// Skala radius. Lihat DESIGN.md.
class AppRadius {
  static const xs = 6.0; // khusus elemen kecil (ujung batang grafik)
  static const sm = 10.0;
  static const md = 14.0;
  static const lg = 20.0;
  static const pill = 999.0;
}

/// Skala teks — satu-satunya tempat fontSize ditulis. Lihat DESIGN.md.
/// fontFamily dipatok di sini juga: gaya komponen (tombol, chip, segmented)
/// memakai AppText apa adanya, jadi tanpa ini font-nya jatuh ke bawaan
/// merek HP dan tampilan bisa bergeser antar perangkat.
class AppText {
  static const caption = TextStyle(fontFamily: 'Roboto', fontSize: 11);
  static const small = TextStyle(fontFamily: 'Roboto', fontSize: 12);
  static const body = TextStyle(fontFamily: 'Roboto', fontSize: 14);
  // Judul & angka memakai Plus Jakarta Sans (update identitas
  // v0.12.0) — huruf khas yang membedakan dari template Flutter;
  // isi teks tetap Roboto demi keterbacaan panjang.
  static const subtitle = TextStyle(fontFamily: 'Plus Jakarta Sans', fontSize: 15, fontWeight: FontWeight.w700);
  static const title = TextStyle(fontFamily: 'Plus Jakarta Sans', fontSize: 17, fontWeight: FontWeight.w700);
  static const pageTitle = TextStyle(fontFamily: 'Plus Jakarta Sans', fontSize: 20, fontWeight: FontWeight.w800);
  static const number = TextStyle(fontFamily: 'Plus Jakarta Sans', fontSize: 22, fontWeight: FontWeight.w800);
  static const hero = TextStyle(fontFamily: 'Plus Jakarta Sans', fontSize: 26, fontWeight: FontWeight.w800);
  // Khusus angka penjualan di Beranda: satu angka terpenting di
  // aplikasi, jadi satu-satunya yang berhak sebesar ini.
  static const display = TextStyle(fontFamily: 'Plus Jakarta Sans', fontSize: 32, fontWeight: FontWeight.w800);
}

/// Bayangan hanya untuk SATU elemen: kartu penjualan Beranda —
/// angka yang pertama dicek pemilik tiap membuka aplikasi.
/// Semua elemen lain duduk rata (antislop-ui R-12: bayangan adalah
/// penanda tingkat kepentingan, bukan dekorasi merata).
class AppShadows {
  static List<BoxShadow> get heroCard => <BoxShadow>[
    BoxShadow(color: AppColors.accentDark.withValues(alpha: 0.35), blurRadius: 24, offset: const Offset(0, 10)),
  ];
}

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    brightness: AppColors.gelap ? Brightness.dark : Brightness.light,
    scaffoldBackgroundColor: AppColors.bg,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.accent,
      primary: AppColors.accent,
      surface: AppColors.card,
      brightness: AppColors.gelap ? Brightness.dark : Brightness.light,
    ),
    // Roboto = font sistem Android (tetap aman offline), dipatok supaya
    // tampilan teks konsisten di semua merek HP/tablet — font bawaan
    // tiap merek berbeda dan bikin desain bergeser.
    fontFamily: 'Roboto',
    extensions: [PenandaWarnaTema(PenandaWarnaTema.sidikDari(AppColors.overrideSemua))],
  );

  final chipBorder = BorderSide(color: AppColors.border);
  // Kolom isian BERTEPI JELAS (update identitas v0.12.0):
  // permukaan kartu + garis 1px yang selalu terlihat; fokus =
  // garis aksen 1.5px. Isian abu lembut tanpa garis (Material 3
  // mentah) ditinggalkan — formulir keuangan harus terasa tegas.
  final inputBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(AppRadius.md),
    borderSide: BorderSide(color: AppColors.border),
  );

  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: AppColors.ink, displayColor: AppColors.ink),
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.bg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      foregroundColor: AppColors.ink,
      // Judul bar atas ikut huruf khas (v0.12.0); layar yang
      // memberi gaya sendiri lewat AppText tidak terpengaruh.
      titleTextStyle: TextStyle(fontFamily: 'Plus Jakarta Sans', fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.ink),
    ),
    dividerColor: AppColors.border,
    // Toast/pesan bawah didesain ulang (permintaan Adnan
    // 2026-11-15): melayang di atas bar bawah, sudut membulat,
    // gelap pekat dengan teks terang — terasa seperti notifikasi
    // aplikasi modern, bukan bilah hitam polos menempel di tepi.
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.gelap ? const Color(0xFF2A332E) : const Color(0xFF14201A),
      contentTextStyle: const TextStyle(color: Color(0xFFF3F5F4), fontSize: 14, fontWeight: FontWeight.w500),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      elevation: 8,
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
    ),
    // SATU pola transisi halaman untuk semua layar (permintaan
    // Adnan 2026-11-14): geser halus + memudar, durasi rute bawaan
    // ±300 mdtk. Dialog & lembar bawah tidak lewat sini.
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: AvoeraPageTransitionsBuilder(),
        TargetPlatform.iOS: AvoeraPageTransitionsBuilder(),
        TargetPlatform.linux: AvoeraPageTransitionsBuilder(),
        TargetPlatform.macOS: AvoeraPageTransitionsBuilder(),
        TargetPlatform.windows: AvoeraPageTransitionsBuilder(),
        TargetPlatform.fuchsia: AvoeraPageTransitionsBuilder(),
      },
    ),
    // Chip pilihan di semua layar: satu gaya terpilih / tak terpilih.
    // Tema chip Material SENGAJA tidak dipasang lagi (v0.12.0):
    // semua chip pilihan adalah AppChip jahitan sendiri di
    // widgets.dart — ChoiceChip bawaan tidak dipakai di mana pun.
    // Semua tombol utama: tinggi 52, radius md, teks subtitle tebal.
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.accent,
        foregroundColor: AppColors.card,
        minimumSize: const Size(64, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
        textStyle: AppText.subtitle,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
      ),
    ),
    // Tombol garis (pasangan tombol utama di dialog/wizard, aksi
    // sekunder di lembar): tinggi sama 52 dengan PrimaryButton
    // supaya pasangan tombol selalu sejajar rapi.
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.ink,
        minimumSize: const Size(48, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
        side: BorderSide(color: AppColors.border),
        textStyle: AppText.body.copyWith(fontWeight: FontWeight.w600),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.accentDark,
        textStyle: AppText.small.copyWith(fontWeight: FontWeight.w700),
        minimumSize: const Size(48, 44),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(0, 44)),
        textStyle: WidgetStatePropertyAll(AppText.small.copyWith(fontWeight: FontWeight.w600)),
        shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md))),
        side: WidgetStatePropertyAll(chipBorder),
        // Terpilih = aksen PEKAT + teks putih (v0.12.0) — bukan
        // lagi isian pastel, menyatu dengan bahasa AppChip baru.
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? AppColors.accent : AppColors.card,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Colors.white : AppColors.ink,
        ),
        iconColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Colors.white : AppColors.muted,
        ),
      ),
    ),
    // Bar navigasi bawah TIDAK lagi diatur dari tema: sejak
    // update identitas v0.12.0 bar itu jahitan sendiri
    // (BarNavigasiBawah di widgets.dart) — NavigationBar bawaan
    // Material terasa template. Riwayat permukaan kartu untuk
    // blok bawah tetap berlaku di widget itu.
    badgeTheme: BadgeThemeData(
      backgroundColor: AppColors.danger,
      textColor: AppColors.card,
      textStyle: AppText.caption.copyWith(fontWeight: FontWeight.w700),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
      titleTextStyle: AppText.title.copyWith(color: AppColors.ink),
      contentTextStyle: AppText.body.copyWith(color: AppColors.ink),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: AppColors.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
      ),
    ),
    // Dropdown/menu tempel (v0.14.1, permintaan Adnan: menu
    // bawaan Material tampak mentah — panel raksasa hijau pucat,
    // teks besar): samakan dengan bahasa kartu aplikasi —
    // permukaan kartu, garis tepi halus, sudut md, teks body.
    popupMenuTheme: PopupMenuThemeData(
      color: AppColors.card,
      surfaceTintColor: Colors.transparent,
      elevation: 6,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(color: AppColors.border),
      ),
      textStyle: AppText.body.copyWith(color: AppColors.ink),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.card,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
      hintStyle: AppText.small.copyWith(color: AppColors.muted),
      border: inputBorder,
      enabledBorder: inputBorder,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide(color: AppColors.accent, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide(color: AppColors.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide(color: AppColors.danger, width: 1.5),
      ),
    ),
  );
}

/// Pembangun transisi halaman bersama Avorea: halaman masuk
/// memudar sambil bergeser sedikit dari kanan (0,05 lebar layar),
/// kurva easeOutCubic; arah balik easeInCubic. Tenang, satu pola
/// untuk semua rute halaman (MaterialPageRoute membaca tema ini).
class AvoeraPageTransitionsBuilder extends PageTransitionsBuilder {
  const AvoeraPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final masuk = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: masuk,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0.05, 0), end: Offset.zero).animate(masuk),
        child: child,
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) {
    // Wajib membaca Theme di sini: SectionTitle sering dibuat const,
    // dan warna AppColors dibaca dari penanda statis — tanpa
    // ketergantungan Theme, judul tidak ikut berubah saat mode
    // terang/gelap diganti di tengah jalan (teks jadi tak terlihat).
    final _ = Theme.of(context);
    return Row(
      children: [
        Expanded(child: Text(text, style: AppText.title.copyWith(color: AppColors.ink))),
        ?trailing,
      ],
    );
  }
}

/// Label status pill — satu gaya di semua layar.
/// Latar = warna status dilembutkan, teks = warna status.
class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.label, required this.color});
  final String label;
  final Color color;
  @override
  Widget build(BuildContext context) {
    Theme.of(context); // daftar ulang saat warna tema berubah
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(label, style: AppText.caption.copyWith(color: color, fontWeight: FontWeight.w700)),
    );
  }
}

BoxDecoration cardDecoration({
  Color? color,
  Color? borderColor,
  double radius = AppRadius.md,
  double? shadowAlpha,
}) {
  return BoxDecoration(
    color: color ?? AppColors.card,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: borderColor ?? AppColors.border),
    // Bayangan TIPIS di semua kartu (permintaan Adnan 23:50):
    // cukup untuk mengangkat kartu dari latar, tidak dekoratif.
    // [shadowAlpha] menimpanya untuk layar yang diminta lebih
    // lembut (Riwayat v0.10.11).
    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(alpha: shadowAlpha ?? (AppColors.gelap ? 0.30 : 0.05)),
        blurRadius: 12,
        offset: const Offset(0, 2),
      ),
    ],
  );
}

/// Angka stok untuk tampilan (v0.62.0): maksimal 3 desimal,
/// nol ekor dibuang, koma desimal Indonesia. Tanpa ini sisa
/// float tampil apa adanya ("5,279999999999999 kg" di foto
/// klien 22 Des).
String stockText(double v) {
  final bulat = (v * 1000).round() / 1000;
  if (bulat == bulat.roundToDouble()) return bulat.toInt().toString();
  var t = bulat.toStringAsFixed(3);
  while (t.endsWith('0')) {
    t = t.substring(0, t.length - 1);
  }
  if (t.endsWith('.')) t = t.substring(0, t.length - 1);
  return t.replaceAll('.', ',');
}
