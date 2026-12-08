import '../../home/data/models/next_event_model.dart';
import '../../messages/data/models/mobile_message_model.dart';

enum ClubAlertCategory {
  messages('Messages du club', 'CLUB_COMMUNICATION'),
  events('Événements', 'EVENTS'),
  trainings('Entraînements', 'EVENTS'),
  carpoolCancellations('Annulations de covoiturage', 'CARPOOLING'),
  forumReplies('Réponses aux discussions suivies', null);

  const ClubAlertCategory(this.label, this.module);

  final String label;
  final String? module;
}

sealed class ClubAlert {
  const ClubAlert(this.category, this.id, this.title, this.date);

  final ClubAlertCategory category;
  final int id;
  final String title;
  final DateTime date;
  String get key => '${category.name}:$id';
}

final class MessageAlert extends ClubAlert {
  MessageAlert(this.message)
    : super(
        ClubAlertCategory.messages,
        message.id,
        message.title,
        message.publicationDate ?? message.createdAt,
      );

  final MobileMessageModel message;
}

final class AppointmentAlert extends ClubAlert {
  AppointmentAlert(ClubAlertCategory category, this.appointment)
    : super(
        category,
        appointment.id,
        appointment.title,
        appointment.createdAt ?? appointment.startDate,
      );

  final NextEventModel appointment;
}

final class ForumReplyAlert extends ClubAlert {
  final int topicId;
  ForumReplyAlert({
    required this.topicId,
    required int id,
    required String title,
    required DateTime date,
  }) : super(ClubAlertCategory.forumReplies, id, title, date);
}

final class CarpoolCancellationAlert extends ClubAlert {
  final String body;
  CarpoolCancellationAlert({
    required this.body,
    required int id,
    required String title,
    required DateTime date,
  }) : super(ClubAlertCategory.carpoolCancellations, id, title, date);
}
