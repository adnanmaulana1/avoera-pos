
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data.dart';
import '../foto_sinkron.dart';
import '../theme.dart';
import '../widgets.dart';
import '../ikon.dart';

/// Layar Pengaturan: profil usaha, biaya transaksi (langsung berlaku
/// di kasir), dan Tentang aplikasi. Semua nilai tinggal di HomeShell —
/// layar ini hanya menampilkan & mengubah lewat callback.
class PengaturanScreen extends StatelessWidget {
  const PengaturanScreen({
    super.key,
    required this.businessName,
    required this.businessAddress,
    required this.businessPhone,
    required this.servicePercent,
    required this.taxPercent,
    required this.onServicePercentChanged,
    required this.onTaxPercentChanged,
    required this.kitchenEnabled,
    required this.onKitchenEnabledChanged,
    required this.menuCount,
    required this.ingredientCount,
    required this.onManageMenus,
    required this.onManageIngredients,
    required this.branches,
    required this.activeBranchId,
    required this.pinSet,
    required this.onSwitchBranch,
    required this.onOpenProfile,
    required this.onOpenPinSettings,
    required this.onOpenBranchWizard,
    this.onEditBranch,
    this.onDeleteBranch,
    this.onOpenCabang,
    required this.businessPhotoPath,
    this.businessPhotoUrl,
    required this.cloudSyncEnabled,
    required this.onCloudSyncChanged,
    required this.statusSinkronRingkasan,
    required this.onOpenSyncStatus,
    required this.modeTema,
    required this.onModeTemaChanged,
    this.namaTemaWarna = 'Bawaan',
    this.onOpenWarnaTema,
    this.onCekUpdate,
    this.statusSesiKasir = 'Belum dibuka',
    this.onOpenSesiKasir,
    this.statusPrinter = 'Belum diatur',
    this.onOpenStruk,
    this.onResetTotal,
    this.onHapusSemuaMenu,
    this.onOpenResetPenjualan,
    this.onOpenResetStok,
    this.jumlahKasir = 0,
    this.onOpenKelolaKasir,
    this.kodeUsaha = '',
    this.onOpenTambahPerangkat,
    this.onKeluarUsaha,
    this.jumlahPerangkatAktif = 0,
    this.onOpenPerangkatLog,
  });

  final String businessName;
  final String businessAddress;
  final String businessPhone;
  final int servicePercent;
  final int taxPercent;
  final ValueChanged<int> onServicePercentChanged;
  final ValueChanged<int> onTaxPercentChanged;

  /// Saklar fitur dapur (tidak wajib — bisa dimatikan total).
  final bool kitchenEnabled;
  final ValueChanged<bool> onKitchenEnabledChanged;

  /// Jumlah data saat ini + pintu ke layar kelola (CRUD).
  final int menuCount;
  final int ingredientCount;
  final VoidCallback onManageMenus;
  final VoidCallback onManageIngredients;

  /// Multi-cabang & PIN kasir (v0.7.0). Profil usaha, PIN, dan
  /// tambah cabang kini punya halaman/wizard sendiri (v0.8.0).
  final List<Branch> branches;
  final String activeBranchId;
  final bool pinSet;
  final ValueChanged<Branch> onSwitchBranch;
  final VoidCallback onOpenProfile;
  final VoidCallback onOpenPinSettings;
  final VoidCallback onOpenBranchWizard;

  /// Ubah nama/alamat/telepon cabang (v0.19.0); null = tombol
  /// ubah tidak ditampilkan.
  final ValueChanged<Branch>? onEditBranch;

  /// Hapus cabang (v0.24.0). Null = tombol hapus tidak
  /// tampil. Tombolnya sendiri hanya muncul untuk cabang
  /// yang tidak aktif dan bukan satu-satunya cabang.
  final ValueChanged<Branch>? onDeleteBranch;

  /// Buka halaman Cabang khusus (v0.29.0). Bila diisi,
  /// bagian Cabang di Pengaturan tampil ringkas (satu baris
  /// masuk ke halaman itu); bila null, daftar cabang penuh
  /// tampil di sini seperti sebelumnya.
  final VoidCallback? onOpenCabang;

  /// Foto usaha (berkas lokal) untuk kartu profil; null = ikon.
  final String? businessPhotoPath;

  /// Alamat logo di awan (v0.58.0) untuk perangkat yang
  /// belum punya berkas lokalnya.
  final String? businessPhotoUrl;

  /// Sinkronisasi Online versi ringkas (permintaan Adnan
  /// 2026-11-15): di Pengaturan hanya DUA baris — saklar Cloud
  /// Sync + pintu Status Sinkronisasi. Rincian (menunggu, gagal,
  /// tombol sinkron, pengaturan Supabase) pindah ke halaman
  /// Status Sinkronisasi sendiri.
  final bool cloudSyncEnabled;
  final ValueChanged<bool> onCloudSyncChanged;
  final String statusSinkronRingkasan;
  final VoidCallback onOpenSyncStatus;

  /// Pilihan tema tampilan: 'terang' | 'gelap' | 'sistem'.
  final String modeTema;
  final ValueChanged<String> onModeTemaChanged;

  /// Warna tema per komponen (v0.51.0): nama preset aktif
  /// ('Bawaan', 'Kopi', ..., 'Kustom') + pintu halamannya.
  /// Null = baris tidak tampil (konstruksi lama/tes).
  final String namaTemaWarna;
  final VoidCallback? onOpenWarnaTema;

  /// Cek pembaruan aplikasi ke server (baris "Pembaruan
  /// Aplikasi" di bagian Tentang). Null = baris tidak tampil.
  final VoidCallback? onCekUpdate;

  /// Sesi Kasir & Struk (v0.15.0): teks status singkat untuk
  /// baris di bagian Kasir + pintunya. Opsional supaya
  /// konstruksi lama (tes) tetap sah.
  final String statusSesiKasir;
  final VoidCallback? onOpenSesiKasir;
  final String statusPrinter;
  final VoidCallback? onOpenStruk;

  /// Reset Total (v0.20.0): hapus semua data di awan + HP ini,
  /// kembali seperti baru dipasang. Mengembalikan null bila
  /// berhasil, atau pesan galat bila gagal (data HP tidak
  /// diubah). Null (callback) = bagian Zona Berbahaya tidak
  /// ditampilkan.
  final Future<String?> Function()? onResetTotal;

  /// Hapus Semua Menu saja (v0.37.0): menu & resep hilang,
  /// transaksi/bahan/laporan utuh. Beda dengan Reset Total.
  final void Function()? onHapusSemuaMenu;

  /// Reset Penjualan (v0.61.0, permintaan klien 21 Des
  /// 2026): hapus transaksi dalam rentang tanggal pilihan.
  /// Pintu halamannya; null = baris tidak tampil. Hanya
  /// terpasang di Pengaturan penuh Owner/Superadmin —
  /// kasir memakai PengaturanKasirScreen terpisah.
  final VoidCallback? onOpenResetPenjualan;

  /// Reset Stok (v0.62.2, permintaan klien 23 Des 2026):
  /// nolkan semua stok, nama bahan tetap. Pintu halamannya;
  /// null = baris tidak tampil. Hanya terpasang di
  /// Pengaturan penuh Owner/Superadmin.
  final VoidCallback? onOpenResetStok;

  /// Kelola Kasir login PIN (v0.50.0): jumlah akun kasir +
  /// pintunya. Null = baris tidak tampil (konstruksi lama).
  final int jumlahKasir;
  final VoidCallback? onOpenKelolaKasir;

  /// Kode Usaha & Tambah Perangkat (v0.54.0, khusus Owner):
  /// kode usaha perangkat ini + pintu halaman QR-nya.
  /// Null = baris tidak tampil.
  final String kodeUsaha;
  final VoidCallback? onOpenTambahPerangkat;

  /// Keluar dari Usaha (v0.54.0, khusus Owner): hapus data
  /// lokal perangkat ini saja, data awan tidak disentuh.
  /// Mengembalikan null bila berhasil, atau pesan galat.
  /// Null = baris tidak tampil.
  final Future<String?> Function()? onKeluarUsaha;

  /// Perangkat & Log Masuk (v0.55.0, khusus Owner): jumlah
  /// akun yang sedang masuk + pintu halaman log-nya.
  /// Null callback = baris tidak tampil.
  final int jumlahPerangkatAktif;
  final VoidCallback? onOpenPerangkatLog;

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        const PageHeader(
          title: 'Pengaturan',
          subtitle: 'Profil usaha, biaya transaksi, dan info aplikasi.',
        ),
        const SizedBox(height: AppSpacing.lg),
        const SectionTitle('Usaha'),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          padding: EdgeInsets.zero,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.md),
            onTap: onOpenProfile,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Row(
                children: [
                  _FotoProfilMini(path: businessPhotoPath, url: businessPhotoUrl),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(businessName, style: AppText.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
                        if ([businessAddress, businessPhone].any((s) => s.isNotEmpty)) ...[
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            [businessAddress, businessPhone].where((s) => s.isNotEmpty).join(' · '),
                            style: AppText.caption.copyWith(color: AppColors.muted),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ],
                    ),
                  ),
                  Icon(Ikon.chevron_right, color: AppColors.muted, size: 20),
                ],
              ),
            ),
          ),
        ),
        if (onOpenTambahPerangkat != null) ...[
          const SizedBox(height: AppSpacing.sm),
          AppCard(
            padding: EdgeInsets.zero,
            child: _SettingRow(
              icon: Ikon.qr_code_2_outlined,
              label: 'Kode Usaha & Tambah Perangkat',
              value: kodeUsaha,
              onTap: onOpenTambahPerangkat!,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Buat masuk dari HP/tablet lain: pindai QR atau ketik Kode Usaha ini di perangkat baru. Jaga seperti kata sandi.',
            style: AppText.caption.copyWith(color: AppColors.muted),
          ),
        ],
        const SizedBox(height: AppSpacing.xl),
        const SectionTitle('Cabang'),
        const SizedBox(height: AppSpacing.sm),
        if (onOpenCabang != null)
          AppCard(
            padding: EdgeInsets.zero,
            child: Material(
              type: MaterialType.transparency,
              child: ListTile(
                leading: Icon(Ikon.storefront_outlined, color: AppColors.accentDark),
                title: Text('Daftar Cabang', style: AppText.body.copyWith(fontWeight: FontWeight.w600)),
                subtitle: Text(
                  '${branches.length} cabang · aktif: ${branches.where((b) => b.id == activeBranchId).map((b) => b.name).firstOrNull ?? '-'} · tarik data semua cabang',
                  style: AppText.small.copyWith(color: AppColors.muted),
                ),
                trailing: Icon(Ikon.chevron_right, color: AppColors.muted),
                onTap: onOpenCabang,
              ),
            ),
          )
        else
        AppCard(
          padding: EdgeInsets.zero,
          child: Material(
            type: MaterialType.transparency,
            child: Column(
            children: [
              for (final b in branches)
                ListTile(
                  leading: Icon(Ikon.storefront_outlined, color: AppColors.accentDark),
                  title: Text(b.name, style: AppText.body.copyWith(fontWeight: FontWeight.w600)),
                  subtitle: Text(b.id == activeBranchId ? 'Cabang aktif — penjualan tercatat di sini' : 'Ketuk untuk pindah ke cabang ini', style: AppText.small.copyWith(color: AppColors.muted)),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (b.id == activeBranchId) StatusChip(label: 'Aktif', color: AppColors.accent),
                      if (onEditBranch != null)
                        IconButton(
                          tooltip: 'Ubah cabang',
                          icon: Icon(Ikon.edit_outlined, size: 20),
                          color: AppColors.accentDark,
                          onPressed: () => onEditBranch!(b),
                        ),
                      if (onDeleteBranch != null && branches.length > 1 && b.id != activeBranchId)
                        IconButton(
                          tooltip: 'Hapus cabang',
                          icon: Icon(Ikon.delete_outline, size: 20),
                          color: AppColors.danger,
                          onPressed: () async {
                            if (await showHapusCabangDialog(context, cabang: b)) onDeleteBranch!(b);
                          },
                        ),
                    ],
                  ),
                  onTap: b.id == activeBranchId ? null : () => onSwitchBranch(b),
                ),
              const Divider(height: 1),
              _SettingRow(
                icon: Ikon.add_business_outlined,
                label: 'Tambah Cabang',
                value: 'Wizard',
                onTap: onOpenBranchWizard,
              ),
            ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        const SectionTitle('Keamanan'),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _SettingRow(
                icon: Ikon.pin_outlined,
                label: 'PIN Kasir',
                value: pinSet ? 'Sudah diatur' : 'Belum diatur',
                onTap: onOpenPinSettings,
              ),
              if (onOpenKelolaKasir != null) ...[
                const Divider(height: 1, indent: 68),
                _SettingRow(
                  icon: Ikon.group,
                  label: 'Kelola Kasir',
                  value: jumlahKasir == 0 ? 'Belum ada — login mati' : '$jumlahKasir kasir',
                  onTap: onOpenKelolaKasir!,
                ),
              ],
              if (onOpenPerangkatLog != null) ...[
                const Divider(height: 1, indent: 68),
                _SettingRow(
                  icon: Ikon.smartphone,
                  label: 'Perangkat & Log Masuk',
                  value: jumlahPerangkatAktif == 0 ? 'Tidak ada yang masuk' : '$jumlahPerangkatAktif akun masuk',
                  onTap: onOpenPerangkatLog!,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        const SectionTitle('Biaya Transaksi'),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _SettingRow(
                icon: Ikon.room_service_outlined,
                label: 'Biaya Layanan',
                value: '$servicePercent%',
                onTap: () => _editPercent(
                  context,
                  title: 'Biaya Layanan',
                  initial: servicePercent,
                  onSave: onServicePercentChanged,
                ),
              ),
              const Divider(height: 1, indent: 68),
              _SettingRow(
                icon: Ikon.receipt_long_outlined,
                label: 'Pajak',
                value: '$taxPercent%',
                onTap: () => _editPercent(
                  context,
                  title: 'Pajak',
                  initial: taxPercent,
                  onSave: onTaxPercentChanged,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Perubahan biaya langsung berlaku di kasir.',
          style: AppText.caption.copyWith(color: AppColors.muted),
        ),
        const SizedBox(height: AppSpacing.xl),
        const SectionTitle('Fitur'),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _SettingSwitchRow(
                icon: Ikon.soup_kitchen_outlined,
                label: 'Layar Dapur',
                subtitle: kitchenEnabled
                    ? 'Aktif — pembayaran membuat tiket antrean dapur.'
                    : 'Mati — menu Dapur disembunyikan, tanpa tiket dapur.',
                value: kitchenEnabled,
                onChanged: onKitchenEnabledChanged,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        const SectionTitle('Kelola Data'),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _SettingRow(
                icon: Ikon.restaurant_menu_outlined,
                label: 'Kelola Menu',
                value: '$menuCount menu',
                onTap: onManageMenus,
              ),
              const Divider(height: 1, indent: 68),
              _SettingRow(
                icon: Ikon.inventory_2_outlined,
                label: 'Kelola Stok Bahan',
                value: '$ingredientCount bahan',
                onTap: onManageIngredients,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Tambah, ubah, dan hapus data. Semua tersimpan permanen di perangkat ini.',
          style: AppText.caption.copyWith(color: AppColors.muted),
        ),
        const SizedBox(height: AppSpacing.xl),
        const SectionTitle('Kasir'),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _SettingRow(
                icon: Ikon.lock_outlined,
                label: 'Sesi Kasir',
                value: statusSesiKasir,
                onTap: onOpenSesiKasir ?? () {},
              ),
              const Divider(height: 1, indent: 68),
              _SettingRow(
                icon: Ikon.print_outlined,
                label: 'Struk & Printer',
                value: statusPrinter,
                onTap: onOpenStruk ?? () {},
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        const SectionTitle('Sinkronisasi Online'),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _SettingSwitchRow(
                icon: Ikon.cloud_outlined,
                label: 'Cloud Sync',
                subtitle: cloudSyncEnabled
                    ? 'Aktif — data tersinkron ke Supabase secara otomatis.'
                    : 'Mati — aplikasi berjalan murni lokal di perangkat ini.',
                value: cloudSyncEnabled,
                onChanged: onCloudSyncChanged,
              ),
              const Divider(height: 1, indent: 68),
              _SettingRow(
                icon: Ikon.cloud_sync_outlined,
                label: 'Status Sinkronisasi',
                value: statusSinkronRingkasan,
                onTap: onOpenSyncStatus,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        const SectionTitle('Tampilan'),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Ikon.brightness_6_outlined, color: AppColors.accentDark, size: 22),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text('Mode Terang / Gelap', style: AppText.body.copyWith(fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              // Listener mencatat titik ketukan terakhir: dari titik
              // chip inilah lingkaran iris animasi ganti tema membesar.
              Listener(
                onPointerDown: (e) => AnimasiIrisTema.pusatDariKetukan = e.position,
                child: FilterChipRow(
                  children: [
                    AppChip(label: 'Terang', selected: modeTema == 'terang', onSelected: (_) => onModeTemaChanged('terang')),
                    AppChip(label: 'Gelap', selected: modeTema == 'gelap', onSelected: (_) => onModeTemaChanged('gelap')),
                    AppChip(label: 'Ikuti Sistem', selected: modeTema == 'sistem', onSelected: (_) => onModeTemaChanged('sistem')),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Ikuti Sistem = ikut pengaturan gelap/terang HP. Ganti mode membuka seperti iris dari tombol yang diketuk.',
                style: AppText.caption.copyWith(color: AppColors.muted),
              ),
              if (onOpenWarnaTema != null) ...[
                const SizedBox(height: AppSpacing.md),
                const Divider(height: 1),
                _SettingRow(
                  icon: Ikon.palette_outlined,
                  label: 'Warna Tema',
                  value: namaTemaWarna,
                  onTap: onOpenWarnaTema!,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        const SectionTitle('Tentang'),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          padding: EdgeInsets.zero,
          child: _SettingRow(
            icon: Ikon.info_outlined,
            label: 'Info Aplikasi',
            value: 'Versi $appVersion',
            onTap: () => showAppInfoDialog(context),
          ),
        ),
        if (onCekUpdate != null) ...[
          const SizedBox(height: AppSpacing.sm),
          AppCard(
            padding: EdgeInsets.zero,
            child: _SettingRow(
              icon: Ikon.system_update_alt_outlined,
              label: 'Pembaruan Aplikasi',
              value: 'Periksa',
              onTap: () => onCekUpdate!(),
            ),
          ),
        ],
        if (onResetTotal != null || onHapusSemuaMenu != null || onKeluarUsaha != null || onOpenResetPenjualan != null || onOpenResetStok != null) ...[
          const SizedBox(height: AppSpacing.xl),
          const SectionTitle('Zona Berbahaya'),
          const SizedBox(height: AppSpacing.sm),
          if (onKeluarUsaha != null) ...[
            AppCard(
              padding: EdgeInsets.zero,
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.md),
                onTap: () => showKeluarUsahaDialog(context, onKonfirmasi: onKeluarUsaha!),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(color: AppColors.warning.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppRadius.sm)),
                        child: Icon(Ikon.logout, size: 20, color: AppColors.warning),
                      ),
                      const SizedBox(width: AppSpacing.lg),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Keluar dari Usaha', style: AppText.body.copyWith(fontWeight: FontWeight.w600, color: AppColors.warning)),
                            Text(
                              'Hapus data usaha dari perangkat ini saja dan kembali ke layar pilihan. Data di awan TIDAK terhapus — usaha tetap jalan di perangkat lain.',
                              style: AppText.caption.copyWith(color: AppColors.muted),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Icon(Ikon.chevron_right, size: 20, color: AppColors.muted),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          if (onOpenResetPenjualan != null) ...[
            AppCard(
              padding: EdgeInsets.zero,
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.md),
                onTap: onOpenResetPenjualan,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(color: AppColors.danger.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(AppRadius.sm)),
                        child: Icon(Ikon.restart_alt_outlined, size: 20, color: AppColors.danger),
                      ),
                      const SizedBox(width: AppSpacing.lg),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Reset Penjualan', style: AppText.body.copyWith(fontWeight: FontWeight.w600, color: AppColors.danger)),
                            Text(
                              'Hapus transaksi penjualan dalam rentang tanggal pilihan. Stok bahan dari penjualan yang terhapus dikembalikan.',
                              style: AppText.caption.copyWith(color: AppColors.muted),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Icon(Ikon.chevron_right, size: 20, color: AppColors.muted),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          if (onOpenResetStok != null) ...[
            AppCard(
              padding: EdgeInsets.zero,
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.md),
                onTap: onOpenResetStok,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(color: AppColors.danger.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(AppRadius.sm)),
                        child: Icon(Ikon.restart_alt_outlined, size: 20, color: AppColors.danger),
                      ),
                      const SizedBox(width: AppSpacing.lg),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Reset Stok', style: AppText.body.copyWith(fontWeight: FontWeight.w600, color: AppColors.danger)),
                            Text(
                              'Nolkan semua stok bahan untuk input dari awal. Nama bahan, satuan, dan harga tetap.',
                              style: AppText.caption.copyWith(color: AppColors.muted),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Icon(Ikon.chevron_right, size: 20, color: AppColors.muted),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          if (onHapusSemuaMenu != null) ...[
            AppCard(
              padding: EdgeInsets.zero,
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.md),
                onTap: () => showHapusSemuaMenuDialog(context, onKonfirmasi: onHapusSemuaMenu!),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(color: AppColors.danger.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(AppRadius.sm)),
                        child: Icon(Ikon.delete_outline, size: 20, color: AppColors.danger),
                      ),
                      const SizedBox(width: AppSpacing.lg),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Hapus Semua Menu', style: AppText.body.copyWith(fontWeight: FontWeight.w600, color: AppColors.danger)),
                            Text(
                              'Hapus semua menu dan resepnya saja, buat mengisi ulang dari awal. Transaksi, bahan, dan laporan TIDAK ikut terhapus.',
                              style: AppText.caption.copyWith(color: AppColors.muted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          AppCard(
            padding: EdgeInsets.zero,
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadius.md),
              onTap: () => showResetTotalDialog(context, onKonfirmasi: onResetTotal!),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(color: AppColors.danger.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(AppRadius.sm)),
                      child: Icon(Ikon.delete_outline, size: 20, color: AppColors.danger),
                    ),
                    const SizedBox(width: AppSpacing.lg),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Reset Semua Data', style: AppText.body.copyWith(fontWeight: FontWeight.w600, color: AppColors.danger)),
                          Text(
                            'Hapus semua data di awan dan di HP ini — kembali seperti baru dipasang.',
                            style: AppText.caption.copyWith(color: AppColors.muted),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Icon(Ikon.chevron_right, size: 20, color: AppColors.muted),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  /// Dialog persen DENGAN teks simulasi langsung (permintaan
  /// Adnan 2026-11-14): saat angka diubah, contoh hitungan di kasir
  /// ikut berubah di tempat — pemilik langsung paham dampaknya.
  Future<void> _editPercent(
    BuildContext context, {
    required String title,
    required int initial,
    required ValueChanged<int> onSave,
  }) async {
    final controller = TextEditingController(text: '$initial');
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) {
          final typed = (int.tryParse(controller.text.trim()) ?? initial).clamp(0, 100);
          final isTax = title == 'Pajak';
          final svc = isTax ? servicePercent : typed;
          final tax = isTax ? typed : taxPercent;
          const contoh = 100000;
          final svcRp = (contoh * svc / 100).round();
          final taxRp = (contoh * tax / 100).round();
          Widget barisSim(String label, String nilai, {bool tebal = false}) => Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                child: Row(
                  children: [
                    Expanded(child: Text(label, style: AppText.small.copyWith(fontWeight: tebal ? FontWeight.w800 : FontWeight.w400))),
                    Text(nilai, style: AppText.small.copyWith(fontWeight: tebal ? FontWeight.w800 : FontWeight.w600)),
                  ],
                ),
              );
          return GuardBack(
            dirty: () => controller.text != '$initial',
            child: AlertDialog(
              title: Text(title),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: controller,
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(suffixText: '%', hintText: '0'),
                    onChanged: (_) => setDialog(() {}),
                    onSubmitted: (_) => Navigator.of(ctx).pop(true),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text('Simulasi di kasir', style: AppText.small.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: AppSpacing.xs),
                  barisSim('Pesanan contoh', rupiah(contoh)),
                  barisSim('Biaya layanan ($svc%)', rupiah(svcRp)),
                  barisSim('Pajak ($tax%)', rupiah(taxRp)),
                  const Divider(height: AppSpacing.md),
                  barisSim('Pembeli membayar', rupiah(contoh + svcRp + taxRp), tebal: true),
                ],
              ),
              actions: [
                TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
                PrimaryButton(label: 'Simpan', onPressed: () => Navigator.of(ctx).pop(true)),
              ],
            ),
          );
        },
      ),
    );
    if (saved == true) {
      final value = int.tryParse(controller.text.trim());
      if (value != null) onSave(value.clamp(0, 100));
    }
    disposeControllersLater([controller]);
  }
}

/// Baris pengaturan dengan saklar on/off (untuk fitur opsional
/// seperti Layar Dapur).
class _SettingSwitchRow extends StatelessWidget {
  const _SettingSwitchRow({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: AppColors.accentSoft, borderRadius: BorderRadius.circular(AppRadius.sm)),
            child: Icon(icon, size: 20, color: AppColors.accentDark),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: AppText.body.copyWith(fontWeight: FontWeight.w600)),
                Text(subtitle, style: AppText.caption.copyWith(color: AppColors.muted)),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

/// Pengaturan versi terbatas untuk kasir biasa (v0.52.0,
/// role Owner/Kasir): hanya yang memang hak kasir — Warna
/// Tema, sambung/pilih Printer, Sesi Kasir, Cabang (lihat +
/// pindah), Ganti Kasir, dan info versi. Pengaturan penuh
/// (profil usaha, pajak/service, desain struk, kelola akun,
/// PIN, gabung usaha, reset, sinkron manual) khusus Owner
/// dan tidak bocor lewat halaman ini.
class PengaturanKasirScreen extends StatelessWidget {
  const PengaturanKasirScreen({
    super.key,
    required this.namaKasir,
    required this.namaTemaWarna,
    required this.onOpenWarnaTema,
    required this.statusPrinter,
    required this.onOpenPrinter,
    required this.statusSesiKasir,
    required this.onOpenSesiKasir,
    required this.onOpenCabang,
    required this.onGantiKasir,
  });

  final String namaKasir;
  final String namaTemaWarna;
  final VoidCallback onOpenWarnaTema;
  final String statusPrinter;
  final VoidCallback onOpenPrinter;
  final String statusSesiKasir;
  final VoidCallback onOpenSesiKasir;
  final VoidCallback onOpenCabang;
  final VoidCallback onGantiKasir;

  @override
  Widget build(BuildContext context) {
    Theme.of(context); // warna AppColors ikut tema
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        const PageHeader(
          title: 'Pengaturan',
          subtitle: 'Tampilan, printer, dan sesi kasir.',
        ),
        const SizedBox(height: AppSpacing.lg),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _SettingRow(
                icon: Ikon.palette_outlined,
                label: 'Warna Tema',
                value: namaTemaWarna,
                onTap: onOpenWarnaTema,
              ),
              const Divider(height: 1, indent: 68),
              _SettingRow(
                icon: Ikon.print_outlined,
                label: 'Printer',
                value: statusPrinter,
                onTap: onOpenPrinter,
              ),
              const Divider(height: 1, indent: 68),
              _SettingRow(
                icon: Ikon.lock_outlined,
                label: 'Sesi Kasir',
                value: statusSesiKasir,
                onTap: onOpenSesiKasir,
              ),
              const Divider(height: 1, indent: 68),
              _SettingRow(
                icon: Ikon.storefront_outlined,
                label: 'Cabang',
                value: 'Lihat & pindah',
                onTap: onOpenCabang,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _SettingRow(
                icon: Ikon.logout,
                label: 'Ganti Kasir',
                value: namaKasir,
                onTap: onGantiKasir,
              ),
              const Divider(height: 1, indent: 68),
              _SettingRow(
                icon: Ikon.info_outlined,
                label: 'Info Aplikasi',
                value: 'Versi $appVersion',
                onTap: () => showAppInfoDialog(context),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Pengaturan usaha, harga, dan laporan khusus Owner.',
          style: AppText.caption.copyWith(color: AppColors.muted),
        ),
      ],
    );
  }
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({required this.icon, required this.label, required this.value, required this.onTap});

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(color: AppColors.accentSoft, borderRadius: BorderRadius.circular(AppRadius.sm)),
              child: Icon(icon, size: 20, color: AppColors.accentDark),
            ),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: Text(label, style: AppText.body.copyWith(fontWeight: FontWeight.w600)),
            ),
            const SizedBox(width: AppSpacing.sm),
            // fit tight: kotak teks nilai melebar sampai tepi kanan,
            // jadi teksnya benar-benar rata kanan (tanpa ini teks nilai
            // menggantung di tengah pada layar lebar).
            Flexible(
              fit: FlexFit.tight,
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
                style: AppText.small.copyWith(color: AppColors.muted),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Icon(Ikon.chevron_right, size: 20, color: AppColors.muted),
          ],
        ),
      ),
    );
  }
}

/// Popup Info Aplikasi: nama aplikasi + pembuatnya.
void showAppInfoDialog(BuildContext context) {
  showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(AppRadius.lg)),
              child: Icon(Ikon.local_cafe, color: AppColors.card, size: 32),
            ),
            const SizedBox(height: AppSpacing.lg),
            const Text(appName, style: AppText.pageTitle),
            const SizedBox(height: AppSpacing.md),
            StatusChip(label: 'Versi $appVersion', color: AppColors.accentDark),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Aplikasi kasir untuk resto, cafe, dan kedai kopi.\nKelola pesanan, dapur, stok, dan laporan dalam satu tempat.',
              textAlign: TextAlign.center,
              style: AppText.small.copyWith(color: AppColors.muted),
            ),
            const SizedBox(height: AppSpacing.xl),
            SizedBox(
              width: double.infinity,
              child: PrimaryButton(label: 'Tutup', onPressed: () => Navigator.of(ctx).pop()),
            ),
          ],
        ),
      ),
    ),
  );
}


/// Dialog konfirmasi Hapus Cabang (v0.24.0): menyebut
/// akibatnya dengan jujur sebelum cabang benar-benar
/// dihapus. Mengembalikan true bila pengguna menekan
/// 'Hapus Cabang'.
Future<bool> showHapusCabangDialog(BuildContext context, {required Branch cabang}) async {
  final hasil = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Hapus Cabang?'),
      content: Text(
        'Cabang "${cabang.name}" akan dihapus.\n\n'
        '• Cabang ini hilang dari semua perangkat sesudah sinkron.\n'
        '• Transaksinya TIDAK ikut terhapus, tapi tidak tampil lagi di laporan cabang mana pun.\n'
        '• Keputusan ini tidak bisa dibatalkan.',
        style: AppText.body,
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
        PrimaryButton(label: 'Hapus Cabang', backgroundColor: AppColors.danger, onPressed: () => Navigator.of(ctx).pop(true)),
      ],
    ),
  );
  return hasil ?? false;
}

/// Dialog Reset Total (v0.20.0): penjelasan akibatnya dengan
/// kata biasa, lalu pengguna wajib mengetik RESET sebelum
/// tombol hapus menyala — penghapusan ini permanen dan tidak
/// bisa dibatalkan. [onKonfirmasi] mengembalikan null bila
/// reset berhasil (dialog tertutup), atau pesan galat yang
/// ditampilkan di dialog (data HP tidak berubah).
/// Dialog Hapus Semua Menu (v0.37.0): konfirmasi biasa
/// (tanpa ketik ulang) — akibatnya jauh lebih ringan dari
/// Reset Total dan tertulis jelas di isi dialog.
Future<void> showHapusSemuaMenuDialog(
  BuildContext context, {
  required void Function() onKonfirmasi,
}) async {
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Hapus Semua Menu?'),
      content: Text(
        'Semua menu beserta resepnya terhapus, termasuk di perangkat lain sesudah sinkron. Bahan, transaksi, dan laporan TIDAK ikut terhapus. Sesudah ini menu diisi ulang dari awal lewat halaman Produk.',
        style: AppText.small,
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
        TextButton(
          onPressed: () {
            Navigator.pop(ctx);
            onKonfirmasi();
          },
          child: Text('Hapus Menu', style: TextStyle(color: AppColors.danger, fontWeight: FontWeight.w700)),
        ),
      ],
    ),
  );
}

/// Dialog Keluar dari Usaha (v0.54.0): pola konfirmasi keras
/// yang sama dengan Reset Total (ketik RESET), tapi akibatnya
/// jauh lebih ringan — hanya data lokal perangkat ini yang
/// dihapus, data awan tetap aman dan usaha tetap jalan di
/// perangkat lain. [onKonfirmasi] mengembalikan null bila
/// berhasil, atau pesan galat yang ditampilkan di dialog.
Future<void> showKeluarUsahaDialog(
  BuildContext context, {
  required Future<String?> Function() onKonfirmasi,
}) async {
  final ctrl = TextEditingController();
  var sibuk = false;
  String? galat;
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialog) {
        final pas = ctrl.text.trim().toUpperCase() == 'RESET';
        return AlertDialog(
          title: const Text('Keluar dari Usaha?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Data usaha di perangkat ini dihapus dan aplikasi kembali ke layar pilihan (Usaha Baru / Sudah Punya Usaha).',
                style: AppText.small,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Data di awan TIDAK terhapus. Usaha tetap jalan di perangkat lain, dan perangkat ini bisa masuk lagi kapan saja pakai Kode Usaha atau QR.',
                style: AppText.small,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Pastikan Kode Usaha sudah dicatat atau QR-nya bisa dipindai dari perangkat lain sebelum keluar.',
                style: AppText.small,
              ),
              const SizedBox(height: AppSpacing.lg),
              TextField(
                controller: ctrl,
                enabled: !sibuk,
                autocorrect: false,
                decoration: const InputDecoration(
                  labelText: 'Ketik RESET untuk lanjut',
                  hintText: 'RESET',
                ),
                onChanged: (_) => setDialog(() {}),
              ),
              if (sibuk) ...[
                const SizedBox(height: AppSpacing.lg),
                Row(
                  children: [
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Text('Menghapus data perangkat ini…', style: AppText.small.copyWith(color: AppColors.muted)),
                  ],
                ),
              ],
              if (galat != null) ...[
                const SizedBox(height: AppSpacing.lg),
                Text(galat!, style: AppText.small.copyWith(color: AppColors.danger)),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: sibuk ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Batal'),
            ),
            PrimaryButton(
              label: sibuk ? 'Menghapus…' : 'Keluar dari Usaha',
              backgroundColor: AppColors.warning,
              onPressed: (!pas || sibuk)
                  ? null
                  : () async {
                      setDialog(() {
                        sibuk = true;
                        galat = null;
                      });
                      final hasil = await onKonfirmasi();
                      if (!ctx.mounted) return;
                      if (hasil == null) {
                        Navigator.of(ctx).pop();
                      } else {
                        setDialog(() {
                          sibuk = false;
                          galat = hasil;
                        });
                      }
                    },
            ),
          ],
        );
      },
    ),
  );
  disposeControllersLater([ctrl]);
}

Future<void> showResetTotalDialog(
  BuildContext context, {
  required Future<String?> Function() onKonfirmasi,
}) async {
  final ctrl = TextEditingController();
  var sibuk = false;
  String? galat;
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialog) {
        final pas = ctrl.text.trim().toUpperCase() == 'RESET';
        return AlertDialog(
          title: const Text('Reset Semua Data?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Semua data terhapus PERMANEN: menu, bahan, transaksi, cabang, dan pengaturan — di awan dan di HP ini.',
                style: AppText.small,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Aplikasi kembali seperti baru dipasang: sambutan awal tampil lagi dan PIN dibuat ulang.',
                style: AppText.small,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'HP atau tablet lain yang memakai aplikasi ini harus ikut direset atau diinstall ulang — kalau tidak, data lamanya bisa naik lagi ke awan.',
                style: AppText.small,
              ),
              const SizedBox(height: AppSpacing.lg),
              TextField(
                controller: ctrl,
                enabled: !sibuk,
                autocorrect: false,
                decoration: const InputDecoration(
                  labelText: 'Ketik RESET untuk lanjut',
                  hintText: 'RESET',
                ),
                onChanged: (_) => setDialog(() {}),
              ),
              if (sibuk) ...[
                const SizedBox(height: AppSpacing.lg),
                Row(
                  children: [
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Text('Menghapus data…', style: AppText.small.copyWith(color: AppColors.muted)),
                  ],
                ),
              ],
              if (galat != null) ...[
                const SizedBox(height: AppSpacing.lg),
                Text(galat!, style: AppText.small.copyWith(color: AppColors.danger)),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: sibuk ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Batal'),
            ),
            PrimaryButton(
              label: sibuk ? 'Menghapus…' : 'Hapus Semua Data',
              backgroundColor: AppColors.danger,
              onPressed: (!pas || sibuk)
                  ? null
                  : () async {
                      setDialog(() {
                        sibuk = true;
                        galat = null;
                      });
                      final hasil = await onKonfirmasi();
                      if (!ctx.mounted) return;
                      if (hasil == null) {
                        Navigator.of(ctx).pop();
                      } else {
                        setDialog(() {
                          sibuk = false;
                          galat = hasil;
                        });
                      }
                    },
            ),
          ],
        );
      },
    ),
  );
  disposeControllersLater([ctrl]);
}

/// Kotak foto profil usaha 52px: foto lokal bila ada & berkasnya
/// masih ada, selain itu kotak aksen + ikon toko seperti dulu.
class _FotoProfilMini extends StatelessWidget {
  const _FotoProfilMini({required this.path, this.url});
  final String? path;
  final String? url;

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(AppRadius.md)),
      child: Icon(Ikon.storefront, color: AppColors.card, size: 26),
    );
    return FotoAwanTampil(
      kunciCache: kunciCacheLogo(url),
      pathLokal: path,
      url: url,
      fallback: fallback,
      width: 52,
      height: 52,
      radius: AppRadius.md,
    );
  }
}
