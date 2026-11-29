typedef ForumPushTarget = ({int member, int club, int topic, int reply});

ForumPushTarget? parseForumPushTarget(Uri uri) {
  if (uri.path != '/home') return null;
  int read(String key) => int.tryParse(uri.queryParameters[key] ?? '') ?? 0;
  final target = (
    member: read('member'),
    club: read('club'),
    topic: read('talk'),
    reply: read('reply'),
  );
  return [
        target.member,
        target.club,
        target.topic,
        target.reply,
      ].every((id) => id > 0)
      ? target
      : null;
}
