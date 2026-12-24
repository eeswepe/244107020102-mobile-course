import '../../domain/entities/announcement.dart';

/// Cache daftar pengumuman di memori.
///
/// Strategi: cache-first dengan TTL singkat, lalu fallback ke data lama bila
/// jaringan gagal. Daftar pengumuman jarang berubah, sehingga membuka ulang
/// halaman dalam beberapa detik tidak perlu memanggil server lagi.
class AnnouncementCache {
  AnnouncementCache({this.ttl = const Duration(seconds: 30)});

  final Duration ttl;

  List<Announcement>? _items;
  DateTime? _storedAt;

  /// Data yang masih dianggap segar, atau `null` bila kosong/kedaluwarsa.
  List<Announcement>? get fresh {
    final items = _items;
    final storedAt = _storedAt;
    if (items == null || storedAt == null) return null;
    if (DateTime.now().difference(storedAt) > ttl) return null;
    return items;
  }

  /// Data terakhir, terlepas dari TTL, untuk fallback saat offline.
  List<Announcement>? get stale => _items;

  Announcement? findById(String id) {
    final items = _items;
    if (items == null) return null;
    for (final item in items) {
      if (item.id == id) return item;
    }
    return null;
  }

  void store(List<Announcement> items) {
    _items = List<Announcement>.unmodifiable(items);
    _storedAt = DateTime.now();
  }

  void clear() {
    _items = null;
    _storedAt = null;
  }
}
