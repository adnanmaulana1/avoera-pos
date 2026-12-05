import 'package:flutter/material.dart';
import '../data.dart';
import '../theme.dart';
import '../widgets.dart';
import '../ikon.dart';

class MejaScreen extends StatefulWidget {
  const MejaScreen({super.key, required this.tables, required this.selectedTable, required this.onSelect, required this.onGoKasir, this.onBebaskan});

  final List<CafeTable> tables;
  final CafeTable? selectedTable;
  final ValueChanged<CafeTable> onSelect;
  final VoidCallback onGoKasir;

  /// Bebaskan meja (v0.33.0, keluhan klien: status meja
  /// tidak pernah berubah sesudah tamu pulang — dulu memang
  /// tidak ada jalan mengembalikan meja ke Kosong). Null =
  /// tombol tidak tampil.
  final ValueChanged<CafeTable>? onBebaskan;

  @override
  State<MejaScreen> createState() => _MejaScreenState();
}

class _MejaScreenState extends State<MejaScreen> {
  String _filter = 'Semua';

  Future<void> _konfirmasiBebaskan(BuildContext context, CafeTable t) async {
    final yakin = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Bebaskan Meja ${t.number}?'),
        content: const Text('Status kembali Kosong. Nama tamu & total belanja meja ini dibersihkan — transaksi yang sudah tercatat tidak berubah.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Bebaskan')),
        ],
      ),
    );
    if (yakin != true || !context.mounted) return;
    widget.onBebaskan!(t);
    tampilToast(context, 'Meja ${t.number} sudah kosong.', icon: Ikon.check_circle_outline);
  }

  @override
  Widget build(BuildContext context) {
    final tables = widget.tables;
    final selectedTable = widget.selectedTable;
    final onSelect = widget.onSelect;
    final onGoKasir = widget.onGoKasir;
    final kosong = tables.where((t) => t.status == TableStatus.kosong).length;
    final terisi = tables.where((t) => t.status == TableStatus.terisi).length;
    final belum = tables.where((t) => t.status == TableStatus.belumBayar).length;
    final tampil = tables.where((t) {
      return switch (_filter) {
        'Kosong' => t.status == TableStatus.kosong,
        'Terisi' => t.status == TableStatus.terisi,
        'Belum Bayar' => t.status == TableStatus.belumBayar,
        _ => true,
      };
    }).toList();
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        const PageHeader(
          title: 'Meja',
          subtitle: 'Ketuk meja untuk menjadikannya meja aktif di kasir.',
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Meja jadi Terisi saat ada pesanan yang dibayar untuk meja itu. Sesudah tamu pulang, pilih mejanya lalu ketuk Bebaskan Meja supaya Kosong lagi.',
          style: AppText.caption.copyWith(color: AppColors.muted),
        ),
        const SizedBox(height: AppSpacing.md),
        FilterChipRow(
          children: [
            for (final f in ['Semua', 'Kosong', 'Terisi', 'Belum Bayar'])
              AppChip(label: f, selected: _filter == f, onSelected: (_) => setState(() => _filter = f)),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            StatusChip(label: 'Kosong: $kosong', color: TableStatus.kosong.color),
            StatusChip(label: 'Terisi: $terisi', color: TableStatus.terisi.color),
            StatusChip(label: 'Belum Bayar: $belum', color: TableStatus.belumBayar.color),
            if (selectedTable != null) StatusChip(label: 'Aktif: Meja ${selectedTable.number}', color: AppColors.accentDark),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        if (tampil.isEmpty)
          const EmptyState(message: 'Tidak ada meja pada filter ini.', icon: Ikon.table_restaurant_outlined),
        LayoutBuilder(
          builder: (context, constraints) {
            final cross = constraints.maxWidth >= 900 ? 6 : (constraints.maxWidth >= 560 ? 4 : 3);
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: cross,
                crossAxisSpacing: AppSpacing.md,
                mainAxisSpacing: AppSpacing.md,
                // 180: isi kartu terisi (nomor + kursi + chip + tamu +
                // nominal baris sendiri + sejak) butuh ±172 di font tes;
                // di bawah itu Column meluber (tes tablet yang menangkap).
                mainAxisExtent: 180,
              ),
              itemCount: tampil.length,
              itemBuilder: (_, i) {
                final t = tampil[i];
                final selected = selectedTable?.number == t.number;
                return Material(
                  color: AppColors.card,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    onTap: () => onSelect(t),
                    child: Container(
                      decoration: cardDecoration(
                        borderColor: selected ? AppColors.accent : AppColors.border,
                      ),
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text('${t.number}', style: AppText.hero),
                              const Spacer(),
                              Container(width: 8, height: 8, decoration: BoxDecoration(color: t.status.color, shape: BoxShape.circle)),
                            ],
                          ),
                          Text('${t.capacity} kursi', style: AppText.small.copyWith(color: AppColors.muted)),
                          const Spacer(),
                          StatusChip(label: t.status.label, color: t.status.color),
                          if (t.status != TableStatus.kosong) ...[
                            const SizedBox(height: AppSpacing.sm),
                            // Nama & nominal di baris terpisah: digabung
                            // satu baris nominalnya kepotong di kartu
                            // sempit ('Budi · Rp124.0…').
                            Text(t.guestName ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption.copyWith(fontWeight: FontWeight.w600)),
                            Text(rupiah(t.openAmount), style: AppText.small.copyWith(fontWeight: FontWeight.w800)),
                            if (t.since != null) Text('Sejak ${t.since}', style: AppText.caption.copyWith(color: AppColors.muted)),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
        const SizedBox(height: AppSpacing.lg),
        if (selectedTable != null)
          SizedBox(
            width: double.infinity,
            child: PrimaryButton(
              label: 'Pakai Meja ${selectedTable.number} & Buka Kasir',
              icon: Ikon.point_of_sale,
              onPressed: onGoKasir,
            ),
          ),
        if (selectedTable != null && selectedTable.status != TableStatus.kosong && widget.onBebaskan != null) ...[
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => _konfirmasiBebaskan(context, selectedTable),
              icon: const Icon(Ikon.undo, size: 19),
              label: Text('Bebaskan Meja ${selectedTable.number}'),
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
            ),
          ),
        ],
      ],
    );
  }
}
