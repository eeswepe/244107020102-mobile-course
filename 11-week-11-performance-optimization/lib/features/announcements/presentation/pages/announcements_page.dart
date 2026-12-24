import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/failures.dart';
import '../../../../core/format.dart';
import '../../../../core/routes.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../domain/entities/announcement.dart';
import '../../domain/entities/announcement_sort.dart';
import '../providers/announcement_providers.dart';
import '../widgets/announcement_empty_state.dart';

/// Daftar pengumuman dengan pencarian judul, filter, dan pengurutan.
///
/// Halaman ini tidak memiliki logika filter sendiri. Widget hanya mengirim
/// perubahan query/urutan ke notifier, lalu menampilkan hasil yang sudah
/// dihitung use case domain lewat provider. Tidak ada panggilan repository,
/// Dio, atau parsing JSON dari file ini.
class AnnouncementsPage extends ConsumerStatefulWidget {
  const AnnouncementsPage({super.key});

  @override
  ConsumerState<AnnouncementsPage> createState() => _AnnouncementsPageState();
}

class _AnnouncementsPageState extends ConsumerState<AnnouncementsPage> {
  late final TextEditingController _controller;
  Timer? _keywordDebounce;

  @override
  void initState() {
    super.initState();
    // Bila state query masih tersimpan (mis. halaman dibuka lagi), teks di
    // kolom pencarian harus sama dengan yang sedang difilter.
    _controller = TextEditingController(
      text: ref.read(announcementQueryProvider).keyword,
    );
  }

  @override
  void dispose() {
    _keywordDebounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  /// Menunda update query 250 ms selama pengguna masih mengetik.
  ///
  /// Tanpa debounce, setiap karakter memicu penyaringan, pengurutan, dan
  /// rebuild daftar. Dengan debounce, 8 karakter hanya menghasilkan satu
  /// perhitungan.
  void _setKeyword(String value) {
    _keywordDebounce?.cancel();
    _keywordDebounce = Timer(const Duration(milliseconds: 250), () {
      ref.read(announcementQueryProvider.notifier).setKeyword(value);
    });
  }

  void _clearQuery() {
    _keywordDebounce?.cancel();
    _controller.clear();
    ref.read(announcementQueryProvider.notifier).clear();
  }

  void _setSort(AnnouncementSort sort) =>
      ref.read(announcementQueryProvider.notifier).setSort(sort);

  @override
  Widget build(BuildContext context) {
    final query = ref.watch(announcementQueryProvider);
    final results = ref.watch(filteredAnnouncementsProvider);
    final keyword = query.keyword.trim();

    return Scaffold(
      appBar: AppBar(title: const Text('Pengumuman')),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: _SearchField(
              controller: _controller,
              hasKeyword: keyword.isNotEmpty,
              onChanged: _setKeyword,
              onClear: _clearQuery,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _SortSelector(selected: query.sort, onChanged: _setSort),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: results.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => ErrorView(
                failure: asFailure(error),
                onRetry: () => ref.invalidate(announcementsProvider),
              ),
              data: (items) => items.isEmpty
                  ? AnnouncementEmptyState(
                      hasQuery: keyword.isNotEmpty,
                      query: keyword,
                      onClear: _clearQuery,
                    )
                  : _ResultsList(
                      items: items,
                      keyword: keyword,
                      onClear: _clearQuery,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.hasKeyword,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final bool hasKeyword;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Cari judul pengumuman…',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: hasKeyword
            ? IconButton(
                tooltip: 'Hapus pencarian',
                icon: const Icon(Icons.close),
                onPressed: onClear,
              )
            : null,
        border: const OutlineInputBorder(),
      ),
    );
  }
}

class _SortSelector extends StatelessWidget {
  const _SortSelector({required this.selected, required this.onChanged});

  final AnnouncementSort selected;
  final ValueChanged<AnnouncementSort> onChanged;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<AnnouncementSort>(
      // Ikon centang membuat pilihan aktif jelas, bukan hanya dari warna
      // latar yang kontrasnya rendah di tema terang.
      segments: const [
        ButtonSegment(value: AnnouncementSort.newest, label: Text('Terbaru')),
        ButtonSegment(value: AnnouncementSort.oldest, label: Text('Terlama')),
        ButtonSegment(
          value: AnnouncementSort.titleAsc,
          label: Text('Judul A–Z'),
        ),
      ],
      selected: {selected},
      onSelectionChanged: (choices) => onChanged(choices.first),
    );
  }
}

class _ResultsList extends StatelessWidget {
  const _ResultsList({
    required this.items,
    required this.keyword,
    required this.onClear,
  });

  final List<Announcement> items;
  final String keyword;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final summary = keyword.isEmpty
        ? '${items.length} pengumuman'
        : '${items.length} pengumuman cocok dengan "$keyword"';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
          child: Row(
            children: [
              Expanded(child: Text(summary, style: theme.textTheme.bodySmall)),
              if (keyword.isNotEmpty)
                TextButton(onPressed: onClear, child: const Text('Reset')),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            itemCount: items.length,
            // Kartu tidak menyimpan state, jadi tidak perlu keep-alive.
            addAutomaticKeepAlives: false,
            separatorBuilder: (_, index) => const SizedBox(height: 8),
            itemBuilder: (context, index) =>
                _AnnouncementCard(announcement: items[index]),
          ),
        ),
      ],
    );
  }
}

class _AnnouncementCard extends StatelessWidget {
  const _AnnouncementCard({required this.announcement});

  final Announcement announcement;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Card(
        margin: EdgeInsets.zero,
        child: ListTile(
          leading: const CircleAvatar(child: Icon(Icons.campaign_outlined)),
          title: Text(announcement.title),
          subtitle: Text(formatTanggal(announcement.publishedAt)),
          trailing: const Icon(Icons.chevron_right),
          onTap: () =>
              context.push(AppRoutes.announcementPath(announcement.id)),
        ),
      ),
    );
  }
}
