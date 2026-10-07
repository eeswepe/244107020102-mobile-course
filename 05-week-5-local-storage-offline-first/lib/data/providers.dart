import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api_client.dart';
import 'repositories/note_repository.dart';
import 'repositories/post_repository.dart';
import 'sync.dart';

final dioProvider = Provider<Dio>((ref) => createDio());

final postRepositoryProvider = Provider<PostRepository>(
  (ref) => PostRepository(ref.watch(dioProvider)),
);

final postCacheStoreProvider = Provider<PostCacheStore>(
  (ref) => PostCacheStore(),
);

final noteRepositoryProvider = Provider<NoteRepository>(
  (ref) => NoteRepository(),
);

/// Menyatukan sumber data jaringan dan lokal untuk pola offline-first.
final syncServiceProvider = Provider<SyncService>(
  (ref) => SyncService(
    posts: ref.watch(postRepositoryProvider),
    cache: ref.watch(postCacheStoreProvider),
    notes: ref.watch(noteRepositoryProvider),
  ),
);
