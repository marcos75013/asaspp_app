typedef ClubPushTarget = ({int member, int club, int? topic, int alertId});

ClubPushTarget? parseClubPushTarget(Uri uri) {
  if (uri.path != '/home') return null;
  final params = uri.queryParameters;
  int read(String field) => int.tryParse(params[field] ?? '') ?? 0;
  final member = read('member');
  final club = read('club');
  if (member <= 0 || club <= 0) return null;
  if (params.containsKey('carpoolCancellation')) {
    final id = read('carpoolCancellation');
    if (id <= 0 || params.containsKey('talk') || params.containsKey('reply')) {
      return null;
    }
    return (member: member, club: club, topic: null, alertId: id);
  }
  final topic = read('talk');
  final reply = read('reply');
  if (topic <= 0 || reply <= 0) return null;
  return (member: member, club: club, topic: topic, alertId: reply);
}
