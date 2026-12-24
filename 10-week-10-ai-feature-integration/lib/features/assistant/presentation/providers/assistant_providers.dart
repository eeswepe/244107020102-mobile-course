import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/failures.dart';
import '../../../../di/providers.dart';
import '../../domain/entities/chat_message.dart';

const _unset = Object();

/// State percakapan asisten.
class AssistantChatState {
  const AssistantChatState({
    this.messages = const [],
    this.sending = false,
    this.failure,
    this.hasApiKey = false,
    this.lastQuestion,
  });

  final List<ChatMessage> messages;
  final bool sending;
  final Failure? failure;
  final bool hasApiKey;

  /// Pertanyaan terakhir yang gagal, dipakai tombol "Coba lagi" agar pengguna
  /// tidak perlu mengetik ulang.
  final String? lastQuestion;

  bool get isEmpty => messages.isEmpty;

  AssistantChatState copyWith({
    List<ChatMessage>? messages,
    bool? sending,
    Object? failure = _unset,
    bool? hasApiKey,
    Object? lastQuestion = _unset,
  }) {
    return AssistantChatState(
      messages: messages ?? this.messages,
      sending: sending ?? this.sending,
      failure: identical(failure, _unset) ? this.failure : failure as Failure?,
      hasApiKey: hasApiKey ?? this.hasApiKey,
      lastQuestion: identical(lastQuestion, _unset)
          ? this.lastQuestion
          : lastQuestion as String?,
    );
  }
}

/// Mengelola percakapan dan status API key asisten.
///
/// Streaming ditangani di sini: setiap `delta` dari repository ditambahkan ke
/// bubble asisten terakhir. Widget hanya merender state, tidak menyentuh
/// repository atau API key.
class AssistantChatNotifier extends AsyncNotifier<AssistantChatState> {
  StreamSubscription<({String delta, Failure? failure})>? _subscription;

  @override
  Future<AssistantChatState> build() async {
    ref.onDispose(() => _subscription?.cancel());
    final repository = ref.watch(assistantRepositoryProvider);
    final hasApiKey = await repository.hasApiKey();
    return AssistantChatState(hasApiKey: hasApiKey);
  }

  Future<void> send(String question) => _ask(question, addUserMessage: true);

  Future<void> _ask(String question, {required bool addUserMessage}) async {
    final value = state.value;
    if (value == null || value.sending) return;

    final trimmed = question.trim();
    if (trimmed.isEmpty) return;

    final history = value.messages.where((m) => !m.isEmpty).toList();
    final now = DateTime.now();
    final next = <ChatMessage>[...value.messages];
    if (addUserMessage) {
      next.add(ChatMessage(role: ChatRole.user, text: trimmed, createdAt: now));
    }
    next.add(ChatMessage(role: ChatRole.assistant, text: '', createdAt: now));

    state = AsyncData(
      value.copyWith(
        messages: next,
        sending: true,
        failure: null,
        lastQuestion: trimmed,
      ),
    );

    await _subscription?.cancel();
    _subscription = ref
        .read(askAssistantProvider)
        .call(trimmed, history: history)
        .listen(_onChunk, onDone: _onDone, onError: _onStreamError);
  }

  void _onChunk(({String delta, Failure? failure}) chunk) {
    final value = state.value;
    if (value == null) return;

    final failure = chunk.failure;
    if (failure != null) {
      _onFailure(failure);
      return;
    }

    final messages = <ChatMessage>[...value.messages];
    if (messages.isEmpty) return;
    final last = messages.last;
    messages[messages.length - 1] = last.copyWith(
      text: last.text + chunk.delta,
    );
    state = AsyncData(value.copyWith(messages: messages));
  }

  void _onFailure(Failure failure) {
    final value = state.value;
    if (value == null) return;

    final messages = <ChatMessage>[...value.messages];
    if (messages.isNotEmpty &&
        messages.last.role == ChatRole.assistant &&
        messages.last.isEmpty) {
      messages.removeLast();
    }
    state = AsyncData(
      value.copyWith(messages: messages, sending: false, failure: failure),
    );
  }

  void _onStreamError(Object error) => _onFailure(asFailure(error));

  void _onDone() {
    final value = state.value;
    if (value == null) return;
    state = AsyncData(value.copyWith(sending: false));
  }

  /// Mengulang pertanyaan terakhir tanpa menambah bubble pengguna baru.
  Future<void> retry() async {
    final value = state.value;
    final question = value?.lastQuestion;
    if (value == null || question == null || value.sending) return;

    final messages = <ChatMessage>[...value.messages];
    while (messages.isNotEmpty && !messages.last.isUser) {
      messages.removeLast();
    }
    state = AsyncData(
      value.copyWith(messages: messages, sending: false, failure: null),
    );
    await _ask(question, addUserMessage: false);
  }

  Future<void> clearConversation() async {
    await _subscription?.cancel();
    final value = state.value;
    if (value == null) return;
    state = AsyncData(
      value.copyWith(
        messages: const [],
        sending: false,
        failure: null,
        lastQuestion: null,
      ),
    );
  }

  Future<void> saveApiKey(String apiKey) async {
    await ref.read(assistantRepositoryProvider).saveApiKey(apiKey);
    final value = state.value;
    if (value == null) return;
    state = AsyncData(value.copyWith(hasApiKey: true, failure: null));
  }

  Future<void> clearApiKey() async {
    await ref.read(assistantRepositoryProvider).clearApiKey();
    final value = state.value;
    if (value == null) return;
    state = AsyncData(value.copyWith(hasApiKey: false));
  }
}

final assistantChatProvider =
    AsyncNotifierProvider<AssistantChatNotifier, AssistantChatState>(
      AssistantChatNotifier.new,
      retry: (retryCount, error) => null,
    );
