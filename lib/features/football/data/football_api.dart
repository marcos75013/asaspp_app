import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';

import '../../../core/network/api_client.dart';

typedef _Json = Map<String, dynamic>;

enum FootballResponse {
  pending('PENDING', 'En attente de réponse'),
  accepted('ACCEPTED', 'Présent'),
  declined('DECLINED', 'Indisponible');

  const FootballResponse(this.code, this.label);
  final String code;
  final String label;
}

class FootballConvocation {
  FootballConvocation._fromJson(_Json json)
    : matchId = json['matchId'] as int,
      club = json['club'] as String,
      team = json['team'] as String,
      opponent = json['opponent'] as String,
      kickoff = DateTime.parse(json['kickoff'] as String),
      meetingAt = DateTime.parse(json['meetingAt'] as String),
      location = json['location'] as String,
      meetingPoint = json['meetingPoint'] as String?,
      response = FootballResponse.values.byName(
        (json['response'] as String).toLowerCase(),
      );

  final int matchId;
  final String club, team, opponent, location;
  final DateTime kickoff, meetingAt;
  final String? meetingPoint;
  final FootballResponse response;
}

class FootballMatch {
  FootballMatch._fromJson(_Json json)
    : id = json['id'] as int,
      opponent = json['opponent'] as String,
      kickoff = DateTime.parse(json['kickoff'] as String);

  final int id;
  final String opponent;
  final DateTime kickoff;
}

enum FootballTrackingStatus {
  notStarted('NOT_STARTED'),
  inProgress('IN_PROGRESS'),
  finished('FINISHED');

  const FootballTrackingStatus(this.code);
  final String code;
}

class FootballParticipant {
  FootballParticipant._fromJson(_Json json)
    : id = json['membershipId'] as int,
      name = json['name'] as String;

  final int id;
  final String name;
}

enum FootballEventType {
  goal('GOAL', 'But'),
  opponentGoal('OPPONENT_GOAL', 'But adverse'),
  yellowCard('YELLOW_CARD', 'Carton jaune'),
  redCard('RED_CARD', 'Carton rouge');

  const FootballEventType(this.code, this.label);
  final String code;
  final String label;

  bool get requiresPlayer => this != opponentGoal;
}

class FootballEvent {
  FootballEvent._fromJson(_Json json)
    : id = (json['id'] ?? json['eventId']) as int,
      type = FootballEventType.values.firstWhere(
        (type) => type.code == json['type'],
      ),
      minute = json['minute'] as int?,
      playerId = json['playerMembershipId'] as int?,
      assistId = json['assistMembershipId'] as int?,
      playerName = json['playerName'] as String?,
      assistName = json['assistName'] as String?,
      entryKey = json['entryKey'] as String?;

  final int id;
  final FootballEventType type;
  final int? minute, playerId, assistId;
  final String? playerName, assistName, entryKey;
}

class FootballEventDraft {
  FootballEventDraft({
    required this.type,
    this.minute,
    this.playerId,
    this.assistId,
  }) : entryKey = const Uuid().v4();

  final String entryKey;
  final FootballEventType type;
  final int? minute, playerId, assistId;

  _Json _toJson() => {
    'entryKey': entryKey,
    'type': type.code,
    'minute': minute,
    'playerMembershipId': playerId,
    'assistMembershipId': assistId,
  };
}

class FootballTracking {
  FootballTracking._fromJson(_Json json)
    : status = FootballTrackingStatus.values.firstWhere(
        (status) => status.code == json['status'],
      ),
      goals = json['goals'] as int,
      opponentGoals = json['opponentGoals'] as int,
      participants = (json['participants'] as List)
          .cast<_Json>()
          .map(FootballParticipant._fromJson)
          .toList(),
      events = (json['events'] as List)
          .cast<_Json>()
          .map(FootballEvent._fromJson)
          .toList();

  final FootballTrackingStatus status;
  final int goals, opponentGoals;
  final List<FootballParticipant> participants;
  final List<FootballEvent> events;
}

class FootballApi {
  FootballApi(ApiClient client, int clubId)
    : _dio = client.dio,
      _options = Options(headers: {'X-Association-Id': clubId.toString()});

  final Dio _dio;
  final Options _options;
  final _cancel = CancelToken();

  static const _convocations = '/api/mobile/football/convocations';
  static const _matches = '/api/admin-association/football/matches';

  void dispose() => _cancel.cancel();

  Future<List<FootballConvocation>> convocations() async =>
      (await _list(_convocations)).map(FootballConvocation._fromJson).toList();

  Future<FootballConvocation> convocation(int id) async =>
      FootballConvocation._fromJson(
        await _request('GET', '$_convocations/$id'),
      );

  Future<FootballConvocation> respond(
    int id,
    FootballResponse response,
  ) async => FootballConvocation._fromJson(
    await _request('PUT', '$_convocations/$id', {'response': response.code}),
  );

  Future<List<FootballMatch>> matches() async =>
      (await _list(_matches)).map(FootballMatch._fromJson).toList();

  Future<FootballTracking> tracking(int id) => _track('GET', id);
  Future<FootballTracking> start(int id) => _track('POST', id, '/start');
  Future<FootballTracking> finish(int id) => _track('POST', id, '/finish');

  Future<FootballTracking> addEvent(int id, FootballEventDraft draft) =>
      _track('POST', id, '/events', draft._toJson());

  Future<FootballTracking> deleteEvent(int id, int eventId) =>
      _track('DELETE', id, '/events/$eventId');

  Future<FootballTracking> _track(
    String method,
    int id, [
    String suffix = '',
    _Json? data,
  ]) async => FootballTracking._fromJson(
    await _request(method, '$_matches/$id/tracking$suffix', data),
  );

  Future<Iterable<_Json>> _list(String path) async {
    final result = await _dio.get<dynamic>(
      path,
      options: _options,
      cancelToken: _cancel,
    );
    final raw = result.data;
    return (raw is List ? raw : (raw as _Json)['content'] as List)
        .cast<_Json>();
  }

  Future<_Json> _request(String method, String path, [_Json? data]) async {
    final result = await _dio.request<_Json>(
      path,
      data: data,
      options: _options.copyWith(method: method),
      cancelToken: _cancel,
    );
    return result.data!;
  }
}

int? footballErrorStatus(Object error) =>
    error is DioException ? error.response?.statusCode : null;

String footballErrorMessage(Object error) {
  final status = footballErrorStatus(error);
  if (status == 400 && error is DioException) {
    final body = error.response?.data;
    final message = body is _Json ? body['message'] : body;
    if (message is String && message.trim().isNotEmpty) return message;
  }
  return switch (status) {
    401 => 'Ta session a expiré. Reconnecte-toi.',
    403 => 'Tu n’as plus accès à cette action pour ce club.',
    404 => 'Cette fiche n’est plus disponible.',
    _ => 'Impossible de charger ou d’enregistrer les données. Réessaie.',
  };
}
