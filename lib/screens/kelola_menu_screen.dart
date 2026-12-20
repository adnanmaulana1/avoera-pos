
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../data.dart';
import '../foto_sinkron.dart';
import '../media_store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'kelola_widgets.dart';
import '../ikon.dart';

/// Palet warna kartu menu yang bisa dipilih (pengganti foto produk).
const menuPalette = <Color>[
  Color(0xFF8D6E63),
  Color(0xFF4E342E),
  Color(0xFFA1887F),
  Color(0xFF7CB342),
  Color(0xFFF9A825),
  Color(0xFFEF6C00),
  Color(0xFFC62828),
  Color(0xFFAD1457),
  Color(0xFF00695C),
  Color(0xFF00838F),
  Color(0xFF4527A0),
  Color(0xFF5D4037),
];

/// Ikon yang bisa dipilih untuk kartu menu = daftar resmi di
/// data.dart (menuIconChoices), supaya nomor urutnya stabil.

/// Kelola Menu: tambah, ubah, hapus menu. Perubahan langsung tampil
/// di kasir dan tersimpan permanen lewat callback ke HomeShell.
class KelolaMenuScreen extends StatefulWidget {
  const KelolaMenuScreen({super.key, required this.menus, required this.onAdd, required this.onChanged, required this.onDelete, this.embedded = false, this.ingredients = const []});

  final List<MenuItem> menus;

  /// Bahan untuk editor resep di formulir menu.
  final List<Ingredient> ingredients;
  final ValueChanged<MenuItem> onAdd;
  final ValueChanged<MenuItem> onChanged;
  final ValueChanged<MenuItem> onDelete;

  /// true = dipakai sebagai isi layar Produk (tanpa Scaffold/AppBar
  /// sendiri; judul disediakan layar induk).
  final bool embedded;

  @override
  State<KelolaMenuScreen> createState() => _KelolaMenuScreenState();
}

class _KelolaMenuScreenState extends State<KelolaMenuScreen> {
  @override
  Widget build(BuildContext context) {
    if (widget.embedded) return _body();
    return Scaffold(
      appBar: AppBar(title: const Text('Kelola Menu')),
      body: _body(),
    );
  }

  Widget _body() {
    return Column(
      children: [
        Expanded(
          child: widget.menus.isEmpty
              ? const EmptyState(message: 'Belum ada menu.\nKetuk Tambah Menu untuk membuat yang pertama.', icon: Ikon.restaurant_menu_outlined)
              : ListView.builder(
                  padding: EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, paddingBawahAman(context)),
                  itemCount: widget.menus.length,
                  itemBuilder: (_, i) {
                    final m = widget.menus[i];
                    return AppCard(
                      margin: const EdgeInsets.only(bottom: AppSpacing.md),
                      child: Row(
                        children: [
                          MenuThumb(menu: m, size: 48),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(m.name, style: AppText.body.copyWith(fontWeight: FontWeight.w600)),
                                Text(
                                  m.bervarian ? '${m.category} · Mulai ${rupiah(m.hargaTampil)}' : '${m.category} · ${rupiah(m.price)}',
                                  style: AppText.small.copyWith(color: AppColors.muted),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Ikon.edit_outlined, size: 20),
                            color: AppColors.accentDark,
                            onPressed: () => _openEditor(m),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: SizedBox(
              width: double.infinity,
              child: PrimaryButton(label: 'Tambah Menu', icon: Ikon.add, onPressed: () => _openEditor(null)),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _openEditor(MenuItem? item) async {
    await showMenuEditor(
      context,
      initial: item,
      onAdd: widget.onAdd,
      onChanged: widget.onChanged,
      onDelete: widget.onDelete,
      ingredients: widget.ingredients,
      allMenus: widget.menus,
    );
    // Layar ini rute terdorong: induk tidak membangun ulang kita —
    // segarkan sendiri sesudah editor selesai.
    if (mounted) setState(() {});
  }
}

/// Kotak gambar menu resmi: foto produk bila ada (dan berkasnya
/// masih ada), selain itu kotak warna + ikon menu. Satu komponen
/// untuk kasir, produk, dan kelola supaya tidak ada tampilan
/// gambar yang pecah di satu tempat saja.
class MenuThumb extends StatelessWidget {
  const MenuThumb({super.key, required this.menu, this.size = 48, this.radius = AppRadius.md});
  final MenuItem menu;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: menu.color, borderRadius: BorderRadius.circular(radius)),
      child: Icon(menu.icon, color: AppColors.card, size: size * 0.5),
    );
    // Foto awan (v0.58.0): berkas lokal/cache unduhan dulu,
    // selain itu unduh dari fotoUrl, gagal jadi ikon.
    return FotoAwanTampil(
      kunciCache: kunciCacheFotoMenu(menu),
      pathLokal: menu.imagePath,
      url: menu.fotoUrl,
      fallback: fallback,
      width: size,
      height: size,
      radius: radius,
    );
  }
}

/// Formulir menu bersama (Kelola Menu & layar Produk). Termasuk
/// foto produk: ambil dari kamera / galeri (permintaan Adnan
/// 2026-11-14), harga berformat titik otomatis, dan penjaga tombol
/// kembali (GuardBack) supaya isian tidak hilang tanpa peringatan.
/// Dialog kecil "kategori baru" dari editor menu (v0.17.0):
/// mengembalikan nama ter-trim, atau null bila batal/kosong.
/// Kategori ini langsung jadi kategori menu yang sedang
/// diedit; pendaftaran resminya terjadi saat menu disimpan.
Future<String?> _dialogKategoriBaru(BuildContext context) async {
  final ctrl = TextEditingController();
  final nama = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Kategori Baru'),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(hintText: 'Contoh: Minuman Segar'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Batal')),
        PrimaryButton(label: 'Pakai', onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim())),
      ],
    ),
  );
  disposeControllersLater([ctrl]);
  return (nama == null || nama.isEmpty) ? null : nama;
}

/// Editor SATU varian menu (Model B, v0.40.0): nama, harga,
/// harga ojol, kemasan dine-in/take-away, waste %, dan resep
/// varian — editor resepnya komponen bersama
/// [EditorResepBahan], sama seperti resep tingkat menu.
/// Mengembalikan varian hasil edit (objek BARU; pemanggil
/// yang mengganti di daftar), atau null bila batal.
/// [namaTerpakai] = nama varian LAIN di menu yang sama —
/// nama tidak boleh kembar dalam satu menu.
Future<VarianMenu?> showVarianEditor(
  BuildContext context, {
  VarianMenu? awal,
  required List<Ingredient> ingredients,
  List<String> namaTerpakai = const [],
}) async {
  final namaCtrl = TextEditingController(text: awal?.nama ?? '');
  final hargaCtrl = TextEditingController(text: awal == null || awal.harga == 0 ? '' : ThousandsFormatter.format(awal.harga));
  final ojolCtrl = TextEditingController(text: awal == null || awal.hargaOjol == 0 ? '' : ThousandsFormatter.format(awal.hargaOjol));
  final kemasanDICtrl = TextEditingController(text: awal == null || awal.biayaKemasanDineIn == 0 ? '' : ThousandsFormatter.format(awal.biayaKemasanDineIn));
  final kemasanTACtrl = TextEditingController(text: awal == null || awal.biayaKemasanTakeAway == 0 ? '' : ThousandsFormatter.format(awal.biayaKemasanTakeAway));
  final wasteCtrl = TextEditingController(text: awal == null || awal.persenWaste == 0 ? '' : '${awal.persenWaste}'.replaceAll('.', ','));
  // Salinan kerja resep (asli hanya berubah saat disimpan).
  final resep = <RecipeLine>[for (final r in awal?.resep ?? const <RecipeLine>[]) RecipeLine(ingredientId: r.ingredientId, qty: r.qty)];
  String? error;
  // Penjaga buang perubahan (v0.60.0): editor varian dulu
  // tidak punya GuardBack — bahan yang sudah diinput hilang
  // diam-diam bila lembar ditutup lewat X/tombol kembali.
  String snapshotVarian() => [
        namaCtrl.text,
        hargaCtrl.text,
        ojolCtrl.text,
        kemasanDICtrl.text,
        kemasanTACtrl.text,
        wasteCtrl.text,
        resep.map((r) => '${r.ingredientId}:${r.qty}').join(','),
      ].join('|');
  final awalSnapshot = snapshotVarian();
  final hasil = await showAppSheet<VarianMenu>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) {
        int bacaRp(TextEditingController c) => int.tryParse(c.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
        return GuardBack(
          dirty: () => snapshotVarian() != awalSnapshot,
          child: FormSheet(
          title: awal == null ? 'Tambah Varian' : 'Ubah Varian',
          showClose: true,
          saveLabel: awal == null ? 'Simpan Varian' : 'Simpan Perubahan',
          errorText: error,
          onSave: () {
            final nama = namaCtrl.text.trim();
            final harga = bacaRp(hargaCtrl);
            if (nama.isEmpty) {
              setSheet(() => error = 'Nama varian belum diisi.');
              return;
            }
            if (namaTerpakai.any((n) => n.trim().toLowerCase() == nama.toLowerCase())) {
              setSheet(() => error = 'Nama varian "$nama" sudah ada di menu ini.');
              return;
            }
            if (harga <= 0) {
              setSheet(() => error = 'Harga varian harus angka lebih dari 0.');
              return;
            }
            Navigator.of(ctx).pop(VarianMenu(
              id: awal?.id ?? 'v${DateTime.now().millisecondsSinceEpoch}',
              nama: nama,
              harga: harga,
              hargaOjol: bacaRp(ojolCtrl),
              resep: resep,
              biayaKemasanDineIn: bacaRp(kemasanDICtrl),
              biayaKemasanTakeAway: bacaRp(kemasanTACtrl),
              persenWaste: (double.tryParse(wasteCtrl.text.trim().replaceAll(',', '.')) ?? 0).clamp(0, 100).toDouble(),
            ));
          },
          children: [
            const FormLabel('Nama Varian'),
            TextField(
              controller: namaCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(hintText: 'Contoh: Cup Sedang'),
            ),
            const SizedBox(height: AppSpacing.lg),
            const FormLabel('Harga (Rp)'),
            TextField(
              controller: hargaCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, const ThousandsFormatter()],
              decoration: const InputDecoration(prefixText: 'Rp ', hintText: '15.000'),
            ),
            const SizedBox(height: AppSpacing.lg),
            const FormLabel('Harga Ojol (Rp) — boleh kosong'),
            TextField(
              controller: ojolCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, const ThousandsFormatter()],
              decoration: const InputDecoration(prefixText: 'Rp ', hintText: 'Sama dengan harga biasa'),
            ),
            const SizedBox(height: AppSpacing.lg),
            const FormLabel('Kemasan per Porsi (Rp)'),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Dine-in', style: AppText.small.copyWith(color: AppColors.muted)),
                      const SizedBox(height: AppSpacing.xs),
                      TextField(
                        controller: kemasanDICtrl,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly, const ThousandsFormatter()],
                        decoration: const InputDecoration(hintText: '0'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Take-away', style: AppText.small.copyWith(color: AppColors.muted)),
                      const SizedBox(height: AppSpacing.xs),
                      TextField(
                        controller: kemasanTACtrl,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly, const ThousandsFormatter()],
                        decoration: const InputDecoration(hintText: '0'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            const FormLabel('Penyusutan / Waste (%)'),
            TextField(
              controller: wasteCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
              decoration: const InputDecoration(hintText: '0', suffixText: '%'),
            ),
            const SizedBox(height: AppSpacing.xl),
            const FormLabel('Resep Varian — Bahan per Porsi'),
            if (ingredients.isEmpty)
              Text('Belum ada bahan. Tambah dulu bahan di Stok Bahan, lalu kembali ke sini.', style: AppText.caption.copyWith(color: AppColors.muted))
            else ...[
              EditorResepBahan(resep: resep, ingredients: ingredients, onBerubah: () => setSheet(() {})),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Takaran varian ini sendiri — cup lebih besar boleh beda takaran dari varian lain.',
                style: AppText.caption.copyWith(color: AppColors.muted),
              ),
            ],
          ],
          ),
        );
      },
    ),
  );
  disposeControllersLater([namaCtrl, hargaCtrl, ojolCtrl, kemasanDICtrl, kemasanTACtrl, wasteCtrl]);
  return hasil;
}

Future<void> showMenuEditor(
  BuildContext context, {
  MenuItem? initial,
  required ValueChanged<MenuItem> onAdd,
  required ValueChanged<MenuItem> onChanged,
  required ValueChanged<MenuItem> onDelete,
  List<Ingredient> ingredients = const [],
  List<MenuItem> allMenus = const [],
  List<String> kategoriList = const [],
  String? fokusVarianId,
}) async {
  final item = initial;
  final menuId = item?.id ?? 'm${DateTime.now().millisecondsSinceEpoch}';
  final nameCtrl = TextEditingController(text: item?.name ?? '');
  final priceCtrl = TextEditingController(text: item == null ? '' : ThousandsFormatter.format(item.price));
  final ojolCtrl = TextEditingController(text: item == null || item.priceOjol == 0 ? '' : ThousandsFormatter.format(item.priceOjol));
  // Salinan kerja resep & isi bundle (asli hanya berubah saat Simpan).
  final resep = <RecipeLine>[for (final r in item?.recipe ?? const <RecipeLine>[]) RecipeLine(ingredientId: r.ingredientId, qty: r.qty)];
  final isiBundle = <BundleLine>[for (final b in item?.bundle ?? const <BundleLine>[]) BundleLine(menuId: b.menuId, qty: b.qty)];
  // Salinan kerja varian (v0.40.0): salinan DALAM (resep
  // ikut disalin) supaya batal tidak mengubah data asli.
  VarianMenu salinVarian(VarianMenu v) => VarianMenu(
        id: v.id,
        nama: v.nama,
        harga: v.harga,
        hargaOjol: v.hargaOjol,
        resep: [for (final r in v.resep) RecipeLine(ingredientId: r.ingredientId, qty: r.qty)],
        biayaKemasanDineIn: v.biayaKemasanDineIn,
        biayaKemasanTakeAway: v.biayaKemasanTakeAway,
        persenWaste: v.persenWaste,
      );
  final daftarVarian = <VarianMenu>[for (final v in item?.varian ?? const <VarianMenu>[]) salinVarian(v)];
  // Editor varian yang diminta dibuka otomatis (dari lembar
  // rincian HPP varian) hanya dibuka SEKALI.
  var fokusVarianDibuka = false;
  // Daftar kategori dari induk (CRUD kategori v0.17.0); kosong
  // = pakai bawaan. Kategori baru juga bisa dibuat dari sini —
  // induk mendaftarkannya otomatis saat menu disimpan.
  final daftarKategori = kategoriList.isNotEmpty ? kategoriList : kategoriBawaan;
  var category = item?.category ?? (daftarKategori.contains('Kopi') ? 'Kopi' : daftarKategori.first);
  var color = item?.color ?? menuPalette.first;
  var icon = item?.icon ?? menuIconChoices.first;
  var isDrink = item?.isDrink ?? false;
  String? imagePath = item?.imagePath;
  // Foto dipilih/diganti/dihapus di editor ini (v0.58.0):
  // saat disimpan menu ditandai menunggu unggah/hapus awan.
  var fotoBerubah = false;
  String? error;
  String snapshot() => [
        nameCtrl.text,
        priceCtrl.text,
        ojolCtrl.text,
        category,
        '${color.toARGB32()}',
        '${icon.codePoint}',
        '$isDrink',
        imagePath ?? '',
        resep.map((r) => '${r.ingredientId}:${r.qty}').join(','),
        isiBundle.map((b) => '${b.menuId}:${b.qty}').join(','),
        daftarVarian.map((v) => '${v.id}:${v.nama}:${v.harga}:${v.hargaOjol}:${v.biayaKemasanDineIn}:${v.biayaKemasanTakeAway}:${v.persenWaste}:${v.resep.map((r) => '${r.ingredientId}:${r.qty}').join(',')}').join(';'),
      ].join('|');
  final awal = snapshot();

  await showAppSheet<void>(
    context: context,
    isScrollControlled: true,
    isDismissible: false,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) {
        Future<void> pilihFoto(ImageSource sumber) async {
          try {
            final x = await ImagePicker().pickImage(source: sumber, maxWidth: 900, imageQuality: 82);
            if (x == null) return;
            final permanen = await simpanFotoMenu(x.path, menuId);
            setSheet(() {
              imagePath = permanen;
              fotoBerubah = true;
            });
          } catch (_) {
            setSheet(() => error = 'Tidak bisa membuka ${sumber == ImageSource.camera ? 'kamera' : 'galeri'} di perangkat ini.');
          }
        }

        Future<double?> tanyaTakaran(String judul, double awalQty, {bool bulat = false}) async {
          final ctrl = TextEditingController(text: awalQty == 0 ? '' : (bulat ? '${awalQty.round()}' : '$awalQty'.replaceAll('.', ',')));
          final hasil = await showDialog<double>(
            context: ctx,
            builder: (dctx) => AlertDialog(
              title: Text(judul),
              content: TextField(
                controller: ctrl,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                decoration: const InputDecoration(hintText: '0'),
                onSubmitted: (v) => Navigator.of(dctx).pop(double.tryParse(v.replaceAll(',', '.'))),
              ),
              actions: [
                TextButton(onPressed: () => Navigator.of(dctx).pop(), child: const Text('Batal')),
                PrimaryButton(label: 'Pakai', onPressed: () => Navigator.of(dctx).pop(double.tryParse(ctrl.text.replaceAll(',', '.')))),
              ],
            ),
          );
          disposeControllersLater([ctrl]);
          return hasil;
        }

        // --- Varian (v0.40.0): edit/tambah/hapus di daftar
        // kerja; editornya sheet terpisah showVarianEditor.
        Future<void> editVarian(VarianMenu v) async {
          final hasil = await showVarianEditor(
            ctx,
            awal: v,
            ingredients: ingredients,
            namaTerpakai: [for (final x in daftarVarian) if (x.id != v.id) x.nama],
          );
          if (hasil == null) return;
          setSheet(() {
            final i = daftarVarian.indexWhere((x) => x.id == v.id);
            if (i >= 0) daftarVarian[i] = hasil;
          });
        }

        Future<void> tambahVarian() async {
          final hasil = await showVarianEditor(
            ctx,
            ingredients: ingredients,
            namaTerpakai: [for (final x in daftarVarian) x.nama],
          );
          if (hasil == null) return;
          setSheet(() => daftarVarian.add(hasil));
        }

        // Jalur migrasi: harga+resep+kemasan+waste tingkat
        // menu saat ini menjadi varian pertama (nama bawaan
        // 'Sedang', bisa diubah di editor yang langsung
        // terbuka) — untuk data yang sudah terlanjur diisi
        // klien sebelum ada varian.
        Future<void> jadikanVarian() async {
          final hargaKini = int.tryParse(priceCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
          final v = VarianMenu(
            id: 'v${DateTime.now().millisecondsSinceEpoch}',
            nama: 'Sedang',
            harga: hargaKini,
            hargaOjol: int.tryParse(ojolCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0,
            resep: [for (final r in resep) RecipeLine(ingredientId: r.ingredientId, qty: r.qty)],
            biayaKemasanDineIn: item?.biayaKemasanDineIn ?? 0,
            biayaKemasanTakeAway: item?.biayaKemasanTakeAway ?? 0,
            persenWaste: item?.persenWaste ?? 0,
          );
          setSheet(() => daftarVarian.add(v));
          await editVarian(v);
        }

        Future<void> tambahIsiBundle() async {
          final belum = allMenus.where((m) => m.id != menuId && !isiBundle.any((b) => b.menuId == m.id)).toList();
          if (belum.isEmpty) return;
          final dipilih = await showDialog<MenuItem>(
            context: ctx,
            builder: (dctx) => AlertDialog(
              title: const Text('Pilih Menu Komponen'),
              content: SizedBox(
                width: double.maxFinite,
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final m in belum)
                      ListTile(
                        title: Text(m.name),
                        subtitle: Text(rupiah(m.price)),
                        onTap: () => Navigator.of(dctx).pop(m),
                      ),
                  ],
                ),
              ),
            ),
          );
          if (dipilih == null) return;
          final qty = await tanyaTakaran('Jumlah ${dipilih.name} dalam bundle', 1, bulat: true);
          if (qty == null || qty < 1) return;
          setSheet(() => isiBundle.add(BundleLine(menuId: dipilih.id, qty: qty.round())));
        }

        String namaMenu(String id) => allMenus.where((m) => m.id == id).map((m) => m.name).firstOrNull ?? '(menu terhapus)';

        // Fokus varian dari lembar rincian HPP (v0.40.0):
        // editor varian yang diminta dibuka otomatis sekali
        // sesudah sheet ini tampil.
        if (fokusVarianId != null && !fokusVarianDibuka) {
          fokusVarianDibuka = true;
          final target = daftarVarian.where((v) => v.id == fokusVarianId).firstOrNull;
          if (target != null) {
            WidgetsBinding.instance.addPostFrameCallback((_) => editVarian(target));
          }
        }

        return GuardBack(
          dirty: () => snapshot() != awal,
          child: FormSheet(
            title: item == null ? 'Tambah Menu' : 'Ubah Menu',
            showClose: true,
            saveLabel: item == null ? 'Simpan Menu' : 'Simpan Perubahan',
            errorText: error,
            onDelete: item == null
                ? null
                : () async {
                    final ok = await showConfirmDelete(
                      ctx,
                      title: 'Hapus Menu',
                      message: 'Menu "${item.name}" akan dihapus dari daftar dan tidak bisa lagi dijual di kasir.',
                    );
                    if (ok) {
                      onDelete(item);
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    }
                  },
            onSave: () {
              final name = nameCtrl.text.trim();
              if (name.isEmpty) {
                setSheet(() => error = 'Nama menu belum diisi.');
                return;
              }
              final priceMentah = int.tryParse(priceCtrl.text.replaceAll(RegExp(r'[^0-9]'), ''));
              // Menu bervarian (v0.40.0): harga tingkat menu
              // tidak menentukan apa pun — validasinya per
              // varian. Harga menu disimpan mengikuti varian
              // pertama supaya sisa tampilan lama tetap masuk
              // akal.
              if (daftarVarian.isNotEmpty) {
                final namaKecil = daftarVarian.map((v) => v.nama.trim().toLowerCase()).toList();
                if (namaKecil.toSet().length != namaKecil.length) {
                  setSheet(() => error = 'Ada nama varian yang kembar di menu ini.');
                  return;
                }
                if (daftarVarian.any((v) => v.harga <= 0)) {
                  setSheet(() => error = 'Ada varian yang harganya belum diisi — ketuk variannya untuk melengkapi.');
                  return;
                }
              } else if (priceMentah == null || priceMentah <= 0) {
                setSheet(() => error = 'Harga harus angka lebih dari 0.');
                return;
              }
              final price = (priceMentah != null && priceMentah > 0) ? priceMentah : daftarVarian.first.harga;
              final ojol = int.tryParse(ojolCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
              if (item == null) {
                onAdd(MenuItem(
                  id: menuId,
                  name: name,
                  category: category,
                  price: price,
                  color: color,
                  icon: icon,
                  isDrink: isDrink,
                  imagePath: imagePath,
                  fotoKotor: imagePath != null,
                  priceOjol: ojol,
                  recipe: resep,
                  bundle: isiBundle,
                  varian: daftarVarian,
                ));
              } else {
                item.name = name;
                item.category = category;
                item.price = price;
                item.color = color;
                item.icon = icon;
                item.isDrink = isDrink;
                item.imagePath = imagePath;
                if (fotoBerubah) {
                  // Antre unggah (ada berkas baru) atau antre
                  // hapus objek awan (foto dikosongkan) —
                  // diproses sebelum sinkron berikutnya.
                  item.fotoKotor = true;
                  if (imagePath == null) item.fotoUrl = null;
                }
                item.priceOjol = ojol;
                item.recipe = resep;
                item.bundle = isiBundle;
                item.varian = daftarVarian;
                // Hasil edit diserahkan ke induk untuk diganti
                // berdasarkan id di daftar hidup (v0.60.0) —
                // objek ini bisa sudah yatim bila sinkron
                // mengganti daftar menu selagi editor terbuka.
                onChanged(item);
              }
              Navigator.of(ctx).pop();
            },
            children: [
              const FormLabel('Foto Produk (boleh kosong)'),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _PratinjauFoto(imagePath: imagePath, fotoUrl: fotoBerubah ? null : item?.fotoUrl, menuId: menuId, color: color, icon: icon),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: AppSpacing.sm,
                          children: [
                            OutlinedButton.icon(onPressed: () => pilihFoto(ImageSource.camera), icon: const Icon(Ikon.photo_camera_outlined, size: 18), label: const Text('Kamera')),
                            OutlinedButton.icon(onPressed: () => pilihFoto(ImageSource.gallery), icon: const Icon(Ikon.photo_library_outlined, size: 18), label: const Text('Galeri')),
                          ],
                        ),
                        if (imagePath != null)
                          TextButton(
                            onPressed: () => setSheet(() {
                              imagePath = null;
                              fotoBerubah = true;
                            }),
                            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                            child: const Text('Hapus Foto'),
                          ),
                        Text('Foto tampil di kartu kasir & daftar produk.', style: AppText.caption.copyWith(color: AppColors.muted)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              const FormLabel('Nama Menu'),
              TextField(controller: nameCtrl, decoration: const InputDecoration(hintText: 'Contoh: Kopi Susu Gula Aren')),
              const SizedBox(height: AppSpacing.lg),
              const FormLabel('Kategori'),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final c in daftarKategori)
                    AppChip(label: c, selected: category == c, onSelected: (_) => setSheet(() => category = c)),
                  // Kategori menu ini belum terdaftar (baru dibuat
                  // di bawah / data lama) → tetap tampil terpilih.
                  if (!daftarKategori.contains(category))
                    AppChip(label: category, selected: true, onSelected: (_) {}),
                  AppChip(
                    label: 'Kategori Baru',
                    selected: false,
                    onSelected: (_) async {
                      final nama = await _dialogKategoriBaru(ctx);
                      if (nama != null && nama.isNotEmpty) setSheet(() => category = nama);
                    },
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              if (daftarVarian.isEmpty) ...[
                const FormLabel('Harga (Rp)'),
                TextField(
                  controller: priceCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, const ThousandsFormatter()],
                  decoration: const InputDecoration(prefixText: 'Rp ', hintText: '18.000'),
                  onChanged: (_) => setSheet(() {}),
                ),
                const SizedBox(height: AppSpacing.lg),
                const FormLabel('Harga Ojol (Rp) — boleh kosong'),
                TextField(
                  controller: ojolCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, const ThousandsFormatter()],
                  decoration: const InputDecoration(prefixText: 'Rp ', hintText: 'Sama dengan harga biasa'),
                  onChanged: (_) => setSheet(() {}),
                ),
              ] else
                // Menu bervarian (v0.40.0): harga & resep
                // tingkat menu tidak dipakai lagi.
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(color: AppColors.accentSoft, borderRadius: BorderRadius.circular(AppRadius.md)),
                  child: Text(
                    'Harga & resep diatur per varian — ubah lewat daftar Varian di bawah.',
                    style: AppText.small.copyWith(color: AppColors.accentDark, fontWeight: FontWeight.w600),
                  ),
                ),
              const SizedBox(height: AppSpacing.lg),
              const FormLabel('Warna Kartu'),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final c in menuPalette)
                    GestureDetector(
                      onTap: () => setSheet(() => color = c),
                      // Warna terpilih ditandai CINCIN (tepi putih +
                      // lingkaran luar aksen), bukan centang —
                      // aturan permanen Adnan.
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: c,
                          shape: BoxShape.circle,
                          border: color == c ? Border.all(color: Colors.white, width: 3) : Border.all(color: AppColors.border),
                          boxShadow: color == c
                              ? [BoxShadow(color: AppColors.accentDark, spreadRadius: 2, blurRadius: 0)]
                              : null,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              const FormLabel('Ikon'),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final ic in menuIconChoices)
                    GestureDetector(
                      onTap: () => setSheet(() => icon = ic),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          // Terpilih (v0.12.0): permukaan kartu +
                          // garis aksen 2px — bukan isian pastel.
                          color: icon == ic ? AppColors.card : AppColors.track,
                          border: icon == ic ? Border.all(color: AppColors.accent, width: 2) : null,
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                        ),
                        child: Icon(ic, size: 22, color: icon == ic ? AppColors.accentDark : AppColors.muted),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Menu minuman', style: AppText.body.copyWith(fontWeight: FontWeight.w600)),
                        Text('Ada pilihan level gula di kasir.', style: AppText.caption.copyWith(color: AppColors.muted)),
                      ],
                    ),
                  ),
                  Switch(value: isDrink, onChanged: (v) => setSheet(() => isDrink = v)),
                ],
              ),
              if (daftarVarian.isEmpty) ...[
                const SizedBox(height: AppSpacing.xl),
                const FormLabel('Resep — Bahan per Porsi'),
                if (ingredients.isEmpty)
                  Text('Belum ada bahan. Tambah dulu bahan di Stok Bahan, lalu kembali ke sini.', style: AppText.caption.copyWith(color: AppColors.muted))
                else ...[
                  EditorResepBahan(resep: resep, ingredients: ingredients, onBerubah: () => setSheet(() {})),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Menu terjual di kasir otomatis memotong stok bahan sesuai resep ini.',
                    style: AppText.caption.copyWith(color: AppColors.muted),
                  ),
                ],
              ],
              const SizedBox(height: AppSpacing.xl),
              const FormLabel('Varian — Ukuran & Harga per Varian'),
              if (daftarVarian.isEmpty) ...[
                Text(
                  'Untuk menu dengan beberapa ukuran (mis. 3 ukuran cup): tiap varian punya harga & resep sendiri, dan HPP/marginnya dihitung per varian.',
                  style: AppText.caption.copyWith(color: AppColors.muted),
                ),
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton.icon(
                  onPressed: jadikanVarian,
                  icon: const Icon(Ikon.add, size: 18),
                  label: const Text('Jadikan Varian'),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Tombol ini mengubah harga & resep di atas menjadi varian pertama. Sesudah menu punya varian, harga & resep diatur per varian.',
                  style: AppText.caption.copyWith(color: AppColors.muted),
                ),
              ] else ...[
                for (final v in daftarVarian)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: () => editVarian(v),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(v.nama, style: AppText.body.copyWith(fontWeight: FontWeight.w600)),
                                Text(
                                  '${rupiah(v.harga)} · ${v.resep.isEmpty ? 'belum ada resep' : '${v.resep.length} bahan'}',
                                  style: AppText.caption.copyWith(color: AppColors.muted),
                                ),
                              ],
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Ikon.edit_outlined, size: 19),
                          color: AppColors.accentDark,
                          tooltip: 'Ubah varian',
                          onPressed: () => editVarian(v),
                        ),
                        IconButton(
                          icon: const Icon(Ikon.close, size: 18),
                          color: AppColors.danger,
                          tooltip: 'Hapus varian',
                          onPressed: () => setSheet(() => daftarVarian.remove(v)),
                        ),
                      ],
                    ),
                  ),
                OutlinedButton.icon(
                  onPressed: tambahVarian,
                  icon: const Icon(Ikon.add, size: 18),
                  label: const Text('Tambah Varian'),
                ),
              ],
              const SizedBox(height: AppSpacing.xl),
              const FormLabel('Isi Bundle — bila menu ini paket'),
              if (allMenus.where((m) => m.id != menuId).isEmpty)
                Text('Belum ada menu lain untuk dijadikan isi bundle.', style: AppText.caption.copyWith(color: AppColors.muted))
              else ...[
                for (final b in isiBundle)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Row(
                      children: [
                        Expanded(child: Text(namaMenu(b.menuId), style: AppText.body.copyWith(fontWeight: FontWeight.w600))),
                        InkWell(
                          onTap: () async {
                            final q = await tanyaTakaran('Jumlah ${namaMenu(b.menuId)} dalam bundle', b.qty.toDouble(), bulat: true);
                            if (q != null && q >= 1) setSheet(() => b.qty = q.round());
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
                            decoration: BoxDecoration(color: AppColors.track, borderRadius: BorderRadius.circular(AppRadius.sm)),
                            child: Text('${b.qty}×', style: AppText.small.copyWith(fontWeight: FontWeight.w700)),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Ikon.close, size: 18),
                          color: AppColors.danger,
                          tooltip: 'Hapus dari bundle',
                          onPressed: () => setSheet(() => isiBundle.remove(b)),
                        ),
                      ],
                    ),
                  ),
                OutlinedButton.icon(
                  onPressed: tambahIsiBundle,
                  icon: const Icon(Ikon.add, size: 18),
                  label: const Text('Tambah Isi Bundle'),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Bundle terjual memotong stok lewat resep menu komponennya. Harga jual bundle = kolom Harga di atas.',
                  style: AppText.caption.copyWith(color: AppColors.muted),
                ),
              ],
              Builder(
                builder: (_) {
                  final hargaKini = int.tryParse(priceCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
                  // Menu bervarian: pratinjau tingkat menu
                  // tidak berlaku (HPP-nya per varian).
                  if (daftarVarian.isNotEmpty || (resep.isEmpty && isiBundle.isEmpty) || hargaKini <= 0) return const SizedBox.shrink();
                  final contoh = MenuItem(
                    id: menuId,
                    name: nameCtrl.text,
                    category: category,
                    price: hargaKini,
                    color: color,
                    icon: icon,
                    recipe: resep,
                    bundle: isiBundle,
                  );
                  final hpp = hppMenu(contoh, allMenus, ingredients);
                  if (hpp <= 0) return const SizedBox.shrink();
                  final margin = hargaKini - hpp;
                  final persen = (margin / hargaKini * 100).round();
                  return Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xl),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(color: AppColors.accentSoft, borderRadius: BorderRadius.circular(AppRadius.md)),
                      child: Text(
                        'Perkiraan HPP ${rupiah(hpp)} · Margin kotor ${rupiah(margin)} ($persen%)',
                        style: AppText.small.copyWith(color: AppColors.accentDark, fontWeight: FontWeight.w700),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        );
      },
    ),
  );
  disposeControllersLater([nameCtrl, priceCtrl, ojolCtrl]);
}

class _PratinjauFoto extends StatelessWidget {
  const _PratinjauFoto({required this.imagePath, this.fotoUrl, this.menuId = '', required this.color, required this.icon});
  final String? imagePath;

  /// Foto yang sudah di awan (v0.58.0): pratinjau tetap
  /// tampil di perangkat yang berkas lokalnya tidak ada.
  final String? fotoUrl;
  final String menuId;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final kosong = Container(
      width: 84,
      height: 84,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(AppRadius.md)),
      child: Icon(icon, color: AppColors.card, size: 36),
    );
    return FotoAwanTampil(
      kunciCache: 'menu-$menuId-${versiDariUrlFoto(fotoUrl)}',
      pathLokal: imagePath,
      url: fotoUrl,
      fallback: kosong,
      width: 84,
      height: 84,
      radius: AppRadius.md,
    );
  }
}
