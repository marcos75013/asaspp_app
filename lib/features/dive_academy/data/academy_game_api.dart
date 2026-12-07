import 'package:dio/dio.dart';

import '../../../core/network/api_client.dart';
import '../../../core/storage/auth_storage.dart';

typedef Json = Map<String, dynamic>;

List<Json> exerciseItems(Json board, String field, String? exerciseId) {
  final items = List<Json>.from(board[field]);
  final selected = exerciseId == null
      ? items
      : items.where((item) => item['id'] == exerciseId).toList();
  if (selected.isEmpty) throw const FormatException('Exercice indisponible');
  return selected;
}

class AcademyGameApi {
  AcademyGameApi(this.clubId, this.storage) : client = ApiClient(storage);
  final int clubId;
  final AuthStorage storage;
  final ApiClient client;
  static const root = '/api/mobile/academy';

  Future<Options> _options() async {
    if (await storage.getActiveAssociationId() != clubId) {
      throw StateError('Association modifiée');
    }
    return Options(headers: {'X-Association-Id': clubId.toString()});
  }

  Future<List<Json>> reviews() async {
    final r = await client.dio.get<List<dynamic>>(
      '$root/reviews',
      options: await _options(),
    );
    return List<Json>.from(r.data!);
  }

  Future<void> startReview(String game, String exercise) async {
    await client.dio.post<dynamic>(
      '$root/reviews/start',
      data: {'gameId': game, 'exerciseId': exercise},
      options: await _options(),
    );
  }

  Future<List<Json>> catalogue() async {
    final response = await client.dio.get<List<dynamic>>(
      '$root/catalogue',
      options: await _options(),
    );
    return List<Json>.from(response.data!);
  }

  Future<void> pauseReview(String game, String exercise) async {
    await client.dio.post<dynamic>(
      '$root/reviews/pause',
      data: {'gameId': game, 'exerciseId': exercise},
      options: await _options(),
    );
  }

  Future<Json> progression() async {
    final response = await client.dio.get<Json>(
      '$root/progress',
      options: await _options(),
    );
    final value = response.data!;
    if (value['schemaVersion'] != 1) {
      throw const FormatException('Version de progression incompatible');
    }
    return value;
  }

  static const _signs = '$root/games/signes-de-plongee';

  Future<Json> signsBoard() async {
    final response = await client.dio.get<Json>(
      '$_signs/board',
      options: await _options(),
    );
    final board = response.data!;
    if (board['schemaVersion'] != 1) {
      throw const FormatException('Version de jeu incompatible');
    }
    return board;
  }

  Future<Json> checkSigns(
    int version,
    Map<String, String> links, {
    String? roundId,
  }) async {
    final response = await client.dio.post<Json>(
      '$_signs/check',
      data: {
        'contentVersion': version,
        'links': links,
        if (roundId != null) 'roundId': roundId,
      },
      options: await _options(),
    );
    return response.data!;
  }

  static const _briefing = '$root/games/briefing-de-plongee';

  Future<Json> briefingBoard() async {
    final response = await client.dio.get<Json>(
      '$_briefing/board',
      options: await _options(),
    );
    final board = response.data!;
    if (board['schemaVersion'] != 1) {
      throw const FormatException('Version de jeu incompatible');
    }
    return board;
  }

  Future<Json> checkBriefing(
    int version,
    String scenario,
    List<String> order,
  ) async {
    final response = await client.dio.post<Json>(
      '$_briefing/check',
      data: {'contentVersion': version, 'scenarioId': scenario, 'order': order},
      options: await _options(),
    );
    return response.data!;
  }

  Future<Json> equipmentBoard(String game) => exerciseBoard(game);

  Future<Json> exerciseBoard(String game) async {
    final response = await client.dio.get<Json>(
      '$root/games/$game/board',
      options: await _options(),
    );
    final board = response.data!;
    if (board['schemaVersion'] != 1) {
      throw const FormatException('Version de jeu incompatible');
    }
    return board;
  }

  Future<Json> checkEquipment(String game, int version, Json answers) =>
      checkExercise(game, version, answers);

  Future<Json> checkExercise(String game, int version, Json answers) async {
    final response = await client.dio.post<Json>(
      '$root/games/$game/check',
      options: await _options(),
      data: {'contentVersion': version, ...answers},
    );
    return response.data!;
  }

  static const _gas = '$root/games/gestion-des-gaz';

  Future<Json> gasBoard() async {
    final response = await client.dio.get<Json>(
      '$_gas/board',
      options: await _options(),
    );
    final board = response.data!;
    if (board['schemaVersion'] != 1 || (board['questions'] as List).isEmpty) {
      throw const FormatException('Version de jeu incompatible');
    }
    return board;
  }

  Future<Json> checkGas(int version, String questionId, String answer) async {
    final response = await client.dio.post<Json>(
      '$_gas/check',
      options: await _options(),
      data: {
        'contentVersion': version,
        'questionId': questionId,
        'answer': answer,
      },
    );
    return response.data!;
  }

  static const _risks = '$root/games/risques-de-plongee';

  Future<Json> riskBoard() async {
    final response = await client.dio.get<Json>(
      '$_risks/board',
      options: await _options(),
    );
    final board = response.data!;
    if (board['schemaVersion'] != 1) {
      throw const FormatException('Version de jeu incompatible');
    }
    return board;
  }

  Future<Json> checkRisks(
    int version,
    Map<String, String> classification,
    Map<String, String> decisions,
  ) async {
    final response = await client.dio.post<Json>(
      '$_risks/check',
      options: await _options(),
      data: {
        'contentVersion': version,
        'classification': classification,
        'decisions': decisions,
      },
    );
    return response.data!;
  }

  Future<Json> resume() async {
    final catalogue = await client.dio.get<List<dynamic>>(
      '$root/catalogue',
      options: await _options(),
    );
    if (!catalogue.data!.any(
      (g) => g['id'] == 'ma-palanquee' && g['schemaVersion'] == 1,
    )) {
      throw const FormatException('Jeu indisponible');
    }
    return _post('/games/ma-palanquee/attempt');
  }

  Future<Json> answer(String id, String step, Set<String> selected) => _post(
    '/attempts/$id/answers',
    {'stepId': step, 'choices': selected.toList()},
  );

  Future<Json> restart(String id) => _post('/attempts/$id/restart');

  Future<Json> _post(String path, [Json? data]) async {
    final response = await client.dio.post<Json>(
      '$root$path',
      data: data,
      options: await _options(),
    );
    final state = response.data!;
    final step = state['next'];
    if (state['schemaVersion'] != 1 ||
        (step != null &&
            !const {
              'SINGLE',
              'MULTIPLE',
              'TRUE_FALSE',
            }.contains(step['type']))) {
      throw const FormatException('Version de jeu incompatible');
    }
    return state;
  }
}
