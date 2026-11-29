import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../context/data/models/mobile_association_model.dart';
import '../../data/club_alert.dart';
import '../../data/club_alert_api.dart';
import '../../data/talk_push.dart';

class ClubAlertsState {
  const ClubAlertsState({
    this.enabled = const {},
    this.alerts = const [],
    this.readKeys = const {},
    this.dismissedKeys = const {},
    this.ready = false,
    this.loading = true,
    this.fetchFailed = false,
    this.saving = false,
    this.storageFailed = false,
  });

  final Set<ClubAlertCategory> enabled;
  final List<ClubAlert> alerts;
  final Set<String> readKeys;
  final Set<String> dismissedKeys;
  final bool ready, loading, fetchFailed, saving, storageFailed;

  Iterable<ClubAlert> get visible => alerts.where(
    (alert) =>
        enabled.contains(alert.category) && !dismissedKeys.contains(alert.key),
  );

  int get unreadCount =>
      visible.where((alert) => !readKeys.contains(alert.key)).length;

  ClubAlertsState copyWith({
    Set<ClubAlertCategory>? enabled,
    List<ClubAlert>? alerts,
    Set<String>? readKeys,
    Set<String>? dismissedKeys,
    bool? ready,
    bool? loading,
    bool? fetchFailed,
    bool? saving,
    bool? storageFailed,
  }) => ClubAlertsState(
    enabled: enabled ?? this.enabled,
    alerts: alerts ?? this.alerts,
    readKeys: readKeys ?? this.readKeys,
    dismissedKeys: dismissedKeys ?? this.dismissedKeys,
    ready: ready ?? this.ready,
    loading: loading ?? this.loading,
    fetchFailed: fetchFailed ?? this.fetchFailed,
    saving: saving ?? this.saving,
    storageFailed: storageFailed ?? this.storageFailed,
  );
}

class ClubAlertsCubit extends Cubit<ClubAlertsState> {
  ClubAlertsCubit({
    required ClubAlertApi api,
    required int memberId,
    required List<String> modules,
    this.association,
    this.push,
  }) : _api = api,
       _key = 'pulse.alerts.v1.$memberId.${api.associationId}',
       available = ClubAlertCategory.values
           .where(
             (category) =>
                 category.module == null || modules.contains(category.module),
           )
           .toList(growable: false),
       super(const ClubAlertsState());

  final MobileAssociationModel? association;
  final TalkPush? push;
  final ClubAlertApi _api;
  final String _key;
  final List<ClubAlertCategory> available;
  final Set<ClubAlertCategory> _initialized = {};
  late SharedPreferences _preferences;
  Future<void> _writeTail = Future.value();
  int _request = 0;

  Future<void> initialize() async {
    if (isClosed || state.ready) return;
    try {
      _preferences = await SharedPreferences.getInstance();
      if (isClosed) return;
      final saved = _preferences.getStringList(_key)?.toSet() ?? {};
      _initialized.addAll(
        ClubAlertCategory.values.where(
          (category) => saved.contains('seen:${category.name}'),
        ),
      );
      emit(
        state.copyWith(
          enabled: ClubAlertCategory.values
              .where((category) => !saved.contains('off:${category.name}'))
              .toSet(),
          readKeys: saved
              .where((entry) => entry.startsWith('read:'))
              .map((entry) => entry.substring(5))
              .toSet(),
          dismissedKeys: saved
              .where((entry) => entry.startsWith('dismissed:'))
              .map((entry) => entry.substring('dismissed:'.length))
              .toSet(),
          ready: true,
          storageFailed: false,
        ),
      );
      if (push != null) {
        try {
          await push!.bind();
        } catch (_) {
          // In-app alerts remain available when browser storage is restricted.
        }
      }
      await refresh();
    } catch (_) {
      if (!isClosed) {
        emit(state.copyWith(loading: false, storageFailed: true));
      }
    }
  }

  bool _polling = false;

  Future<void> pollPersonalAlerts() async {
    if (isClosed || !state.ready || state.loading || state.saving || _polling) {
      return;
    }
    final categories =
        [
          ClubAlertCategory.forumReplies,
          ClubAlertCategory.carpoolCancellations,
        ].where(
          (category) =>
              available.contains(category) && state.enabled.contains(category),
        );
    if (categories.isEmpty) return;
    _polling = true;
    try {
      await _refresh(categories, background: true);
    } finally {
      _polling = false;
    }
  }

  Future<void> refresh() => _refresh(available.where(state.enabled.contains));

  Future<void> _refresh(
    Iterable<ClubAlertCategory> categories, {
    bool background = false,
  }) async {
    if (isClosed || !state.ready) return;
    final request = ++_request;
    if (!background) emit(state.copyWith(loading: true, fetchFailed: false));
    final results = await Future.wait([
      for (final category in categories)
        _api
            .fetch(category)
            .then<(ClubAlertCategory, List<ClubAlert>?)>(
              (alerts) => (category, alerts),
              onError: (Object _) => (category, null),
            ),
    ]);
    if (isClosed || request != _request) return;

    final updated = {
      for (final alert in state.alerts)
        if (state.enabled.contains(alert.category)) alert.key: alert,
    };
    final readKeys = {...state.readKeys};
    var initialized = false;
    for (final (category, alerts) in results) {
      if (alerts == null) continue;
      updated.removeWhere((_, alert) => alert.category == category);
      for (final alert in alerts) {
        if (alert.id > 0) updated[alert.key] = alert;
      }
      // The first successful read is the starting point for new alerts.
      if (_initialized.add(category)) {
        // Cancellations are addressed to this passenger even before their first visit.
        if (category != ClubAlertCategory.carpoolCancellations) {
          readKeys.addAll(alerts.map((alert) => alert.key));
        }
        initialized = true;
      }
    }
    final alerts = updated.values.toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    emit(
      state.copyWith(
        alerts: alerts,
        readKeys: readKeys,
        loading: false,
        fetchFailed: background
            ? state.fetchFailed
            : results.any((result) => result.$2 == null),
      ),
    );
    if (initialized) await _persist();
  }

  Future<void> setEnabled(ClubAlertCategory category, bool enabled) async {
    if (isClosed ||
        !state.ready ||
        state.saving ||
        !available.contains(category) ||
        state.enabled.contains(category) == enabled) {
      return;
    }
    final previousEnabled = state.enabled;
    final previousInitialization = _initialized.contains(category);
    final nextEnabled = {...previousEnabled};
    if (enabled) {
      nextEnabled.add(category);
    } else {
      nextEnabled.remove(category);
      _initialized.remove(category);
    }
    ++_request;
    emit(state.copyWith(enabled: nextEnabled, saving: true));
    if (!enabled &&
        (category == ClubAlertCategory.forumReplies ||
            category == ClubAlertCategory.carpoolCancellations) &&
        push != null) {
      try {
        if (category == ClubAlertCategory.carpoolCancellations) {
          await push!.disableCarpool();
        } else {
          await push!.disable();
        }
      } catch (_) {
        if (!isClosed) {
          if (previousInitialization) _initialized.add(category);
          emit(
            state.copyWith(
              enabled: previousEnabled,
              saving: false,
              storageFailed: true,
            ),
          );
        }
        return;
      }
    }
    final saved = await _persist();
    if (isClosed) return;
    if (!saved) {
      if (previousInitialization) _initialized.add(category);
      emit(state.copyWith(enabled: previousEnabled));
    }
    emit(state.copyWith(saving: false));
    await refresh();
  }

  Future<void> markRead(Iterable<String> keys) async {
    if (isClosed || !state.ready) return;
    final readKeys = {...state.readKeys, ...keys};
    if (readKeys.length == state.readKeys.length) return;
    emit(state.copyWith(readKeys: readKeys));
    await _persist();
  }

  Future<void> dismiss(Iterable<String> keys) async {
    if (isClosed || !state.ready) return;
    final dismissedKeys = {...state.dismissedKeys, ...keys};
    if (dismissedKeys.length == state.dismissedKeys.length) return;
    emit(state.copyWith(dismissedKeys: dismissedKeys));
    await _persist();
  }

  Future<void> retry() async {
    if (isClosed) return;
    if (!state.ready) return initialize();
    if (state.storageFailed) await _persist();
    if (!isClosed && state.fetchFailed) await refresh();
  }

  Future<bool> _persist() async {
    final entries = [
      for (final category in ClubAlertCategory.values)
        if (!state.enabled.contains(category)) 'off:${category.name}',
      for (final category in _initialized) 'seen:${category.name}',
      for (final key in state.readKeys) 'read:$key',
      for (final key in state.dismissedKeys) 'dismissed:$key',
    ];
    final write = _writeTail.then(
      (_) => _preferences.setStringList(_key, entries),
    );
    _writeTail = write.then<void>((_) {}, onError: (Object _) {});
    var saved = false;
    try {
      saved = await write;
    } catch (_) {
      // Keep the settings visible and report the storage error in the UI.
    }
    if (!isClosed) emit(state.copyWith(storageFailed: !saved));
    return saved;
  }
}
