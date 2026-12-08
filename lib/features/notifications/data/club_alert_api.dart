import 'package:dio/dio.dart';

import '../../../core/network/api_client.dart';
import '../../home/data/models/next_event_model.dart';
import '../../messages/data/models/mobile_message_model.dart';
import 'club_alert.dart';

class ClubAlertApi {
  const ClubAlertApi(this._client, {required this.associationId});

  final ApiClient _client;
  final int associationId;

  Future<List<ClubAlert>> fetch(ClubAlertCategory category) async {
    final options = Options(
      headers: {'X-Association-Id': associationId.toString()},
    );
    if (category == ClubAlertCategory.carpoolCancellations) {
      final response = await _client.dio.get<List<dynamic>>(
        '/api/carpools/cancellations',
        options: options,
      );
      return [
        for (final row in (response.data ?? []).map(_object))
          CarpoolCancellationAlert(
            id: row['id'] as int,
            title: row['title'] as String,
            body: row['body'] as String,
            date: DateTime.parse(row['createdAt'] as String).toLocal(),
          ),
      ];
    }
    if (category == ClubAlertCategory.forumReplies) {
      final response = await _client.dio.get<List<dynamic>>(
        '/api/talk/followed/replies',
        options: options,
      );
      return [
        for (final row in response.data!.map(_object))
          ForumReplyAlert(
            topicId: row['topicId'] as int,
            id: row['id'] as int,
            title: row['title'] as String,
            date: DateTime.parse(row['createdAt'] as String).toLocal(),
          ),
      ];
    }
    if (category == ClubAlertCategory.messages) {
      final response = await _client.dio.get<List<dynamic>>(
        '/api/mobile/messages',
        options: options,
      );
      return (response.data ?? [])
          .map(
            (item) => MessageAlert(MobileMessageModel.fromJson(_object(item))),
          )
          .toList();
    }

    final training = category == ClubAlertCategory.trainings;
    final now = DateTime.now();
    final alerts = <ClubAlert>[];
    var page = 0;
    while (true) {
      final response = await _client.dio.get<Map<String, dynamic>>(
        training ? '/api/mobile/trainings' : '/api/mobile/events',
        queryParameters: {'page': page++, 'size': 50},
        options: options,
      );
      final data = response.data!;
      final appointments = (data['content'] as List)
          .map((item) => NextEventModel.fromJson(_object(item)))
          .toList();
      alerts.addAll([
        for (final item in appointments)
          if (!item.startDate.isBefore(now)) AppointmentAlert(category, item),
      ]);
      // The training feed is in descending start-date order.
      if (data['last'] != false ||
          appointments.isEmpty ||
          (training && appointments.last.startDate.isBefore(now))) {
        return alerts;
      }
    }
  }

  Map<String, dynamic> _object(dynamic json) =>
      Map<String, dynamic>.from(json as Map);
}
