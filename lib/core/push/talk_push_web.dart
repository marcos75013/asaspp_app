import 'dart:js_interop';

@JS('multiAssoTalkPush.bind')
external JSPromise<JSAny?> _bind(JSNumber member, JSNumber club);
@JS('multiAssoTalkPush.prepare')
external JSPromise<JSString> _prepare(
  JSNumber member,
  JSNumber club,
  JSString channel,
);
@JS('multiAssoTalkPush.subscribe')
external JSPromise<JSString> _subscribe(
  JSString key,
  JSNumber member,
  JSNumber club,
  JSString channel,
);
@JS('multiAssoTalkPush.confirm')
external JSPromise<JSAny?> _confirm(JSString endpoint, JSString channel);
@JS('multiAssoTalkPush.endpoint')
external JSPromise<JSString> _endpoint(
  JSNumber member,
  JSNumber club,
  JSString channel,
);
@JS('multiAssoTalkPush.remove')
external JSPromise<JSAny?> _remove(
  JSNumber member,
  JSNumber club,
  JSString channel,
  JSString endpoint,
);
@JS('multiAssoTalkPush.detach')
external JSPromise<JSString> _detach();
Future<void> bindPush(int member, int club) async {
  await _bind(member.toJS, club.toJS).toDart;
}

Future<String> preparePush(int member, int club, String channel) async =>
    (await _prepare(member.toJS, club.toJS, channel.toJS).toDart).toDart;
Future<String> subscribePush(
  String key,
  int member,
  int club,
  String channel,
) async => (await _subscribe(
  key.toJS,
  member.toJS,
  club.toJS,
  channel.toJS,
).toDart).toDart;
Future<void> confirmPush(String endpoint, String channel) async {
  await _confirm(endpoint.toJS, channel.toJS).toDart;
}

Future<String> detachPush() async => (await _detach().toDart).toDart;

Future<String> pushEndpoint(int member, int club, String channel) async =>
    (await _endpoint(member.toJS, club.toJS, channel.toJS).toDart).toDart;
Future<void> removePushChannel(
  int member,
  int club,
  String channel,
  String endpoint,
) async {
  await _remove(member.toJS, club.toJS, channel.toJS, endpoint.toJS).toDart;
}
