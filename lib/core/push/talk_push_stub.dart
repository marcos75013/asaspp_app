Future<void> bindPush(int member, int club) async {}
Future<String> preparePush(int member, int club, String channel) async =>
    'unsupported';
Future<String> subscribePush(
  String key,
  int member,
  int club,
  String channel,
) async => '';
Future<void> confirmPush(String endpoint, String channel) async {}
Future<String> detachPush() async => '';

Future<String> pushEndpoint(int member, int club, String channel) async => '';
Future<void> removePushChannel(
  int member,
  int club,
  String channel,
  String endpoint,
) async {}
