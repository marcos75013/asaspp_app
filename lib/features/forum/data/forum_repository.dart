import 'package:dio/dio.dart';

import '../../../core/network/api_client.dart';
import '../../../core/storage/auth_storage.dart';

typedef Json = Map<String, dynamic>;

class ForumSpace {
  final int id;
  final String name, description, color, icon, visibility, publishing;
  final int topicCount;
  final bool canPost;

  ForumSpace.fromJson(Json json)
    : id = json['id'] as int,
      name = json['name'] as String,
      description = json['description'] as String? ?? '',
      icon = json['icon'] as String? ?? 'chat',
      color = json['color'] as String? ?? 'purple',
      visibility = json['visibility'] as String? ?? 'MEMBERS',
      publishing = json['publishing'] as String? ?? 'MEMBERS',
      topicCount = json['topicCount'] as int? ?? 0,
      canPost = json['canPost'] == true;
}

class ForumPost {
  final int id;
  final String body, author;
  final String? authorAvatarUrl;
  final DateTime createdAt;
  final bool canEdit, canDelete, own;

  ForumPost.fromJson(Json json)
    : id = json['id'] as int,
      body = json['body'] as String,
      author = json['author'] as String,
      authorAvatarUrl = json['authorAvatarUrl'] as String?,
      createdAt = DateTime.parse(json['createdAt'] as String).toLocal(),
      own = json['own'] == true,
      canEdit = json['canEdit'] == true,
      canDelete = json['canDelete'] == true;
}

class ForumTopic extends ForumPost {
  final int forumId, replyCount, photoCount;
  final String title;
  final bool closed, pinned, following, canPost, canModerate;

  ForumTopic.fromJson(super.json)
    : forumId = json['forumId'] as int,
      title = json['title'] as String,
      photoCount = json['photoCount'] as int? ?? 0,
      replyCount = json['replyCount'] as int? ?? 0,
      closed = json['closed'] == true,
      pinned = json['pinned'] == true,
      following = json['following'] == true,
      canPost = json['canPost'] == true,
      canModerate = json['canModerate'] == true,
      super.fromJson();
}

class ForumReport {
  final int id, topicId;
  final int? replyId;
  final String reason;
  ForumReport.fromJson(Json json)
    : id = json['id'] as int,
      topicId = json['topicId'] as int,
      replyId = json['replyId'] as int?,
      reason = json['reason'] as String;
}

class ForumRepository {
  ForumRepository(int associationId, {ApiClient? client})
    : _dio = (client ?? ApiClient(AuthStorage())).dio,
      _options = Options(
        headers: {'X-Association-Id': associationId.toString()},
      );

  final Dio _dio;
  final Options _options;
  static const _base = '/api/talk';
  static const pageSize = 30;

  Future<List<T>> _list<T>(
    String path,
    T Function(Json) parse, [
    Json? query,
  ]) async {
    final res = await _dio.get<List<dynamic>>(
      '$_base/$path',
      queryParameters: query,
      options: _options,
    );
    return res.data!.cast<Json>().map(parse).toList();
  }

  Future<List<ForumSpace>> spaces() async {
    final result = <int, ForumSpace>{};
    for (var page = 0; ; page++) {
      final entries = await _list('forums', ForumSpace.fromJson, {
        'page': page,
      });
      for (final entry in entries) {
        result[entry.id] = entry;
      }
      if (entries.length < pageSize) return result.values.toList();
    }
  }

  Future<List<ForumReport>> reports(int page) =>
      _list('reports', ForumReport.fromJson, {'page': page});
  Future<void> dismissReport(int id) =>
      _dio.delete('$_base/reports/$id', options: _options);

  Future<ForumSpace> createSpace({
    required String name,
    required String description,
    required String color,
    required String icon,
    required String visibility,
    required String publishing,
  }) async {
    final response = await _dio.post<Json>(
      '$_base/forums',
      data: {
        'name': name,
        'description': description,
        'color': color,
        'icon': icon,
        'visibility': visibility,
        'publishing': publishing,
      },
      options: _options,
    );
    return ForumSpace.fromJson(response.data!);
  }

  Future<List<ForumTopic>> topics({
    int? forumId,
    String query = '',
    String filter = 'recent',
    required int page,
  }) => _list('topics', ForumTopic.fromJson, {
    if (forumId != null) 'forumId': forumId,
    if (query.trim().isNotEmpty) 'q': query.trim(),
    'filter': filter,
    'page': page,
  });

  Future<ForumTopic> createTopic(
    int forumId,
    String title,
    String body,
    List<String> photos,
  ) async {
    final res = await _dio.post<Json>(
      '$_base/topics',
      data: {
        'forumId': forumId,
        'title': title,
        'body': body,
        if (photos.isNotEmpty) 'photos': photos,
      },
      options: _options,
    );
    return ForumTopic.fromJson(res.data!);
  }

  Future<ForumTopic> topic(int id) async => ForumTopic.fromJson(
    (await _dio.get<Json>('$_base/topics/$id', options: _options)).data!,
  );
  Future<List<ForumPost>> replies(int id, int page) =>
      _list('topics/$id/replies', ForumPost.fromJson, {'page': page});
  Future<void> respond(int id, String body) => _dio.post(
    '$_base/topics/$id/replies',
    data: {'body': body},
    options: _options,
  );
  Future<ForumTopic> follow(int id, bool following) async =>
      ForumTopic.fromJson(
        (await _dio.put<Json>(
          '$_base/topics/$id/follow',
          data: {'following': following},
          options: _options,
        )).data!,
      );
  Future<ForumTopic> moderate(int id, {bool? pinned, bool? closed}) async =>
      ForumTopic.fromJson(
        (await _dio.patch<Json>(
          '$_base/topics/$id/moderation',
          data: {
            if (pinned != null) 'pinned': pinned,
            if (closed != null) 'closed': closed,
          },
          options: _options,
        )).data!,
      );

  String _postPath(int id, int? replyId) =>
      '$_base/topics/$id${replyId == null ? '' : '/replies/$replyId'}';
  Future<void> edit(
    int id, {
    int? replyId,
    String? title,
    required String body,
  }) => _dio.put(
    _postPath(id, replyId),
    data: {if (title != null) 'title': title, 'body': body},
    options: _options,
  );
  Future<void> remove(int id, {int? replyId}) =>
      _dio.delete(_postPath(id, replyId), options: _options);
  Future<void> report(int id, String reason, {int? replyId}) => _dio.post(
    '${_postPath(id, replyId)}/reports',
    data: {'reason': reason},
    options: _options,
  );
}
