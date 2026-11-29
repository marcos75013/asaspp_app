import 'dart:js_interop';

@JS('multiAssoTalkPush.bind')
external JSPromise<JSAny?> _bind(JSNumber member, JSNumber club);
@JS('multiAssoTalkPush.prepare')
external JSPromise<JSString> _prepare(JSNumber member, JSNumber club);
@JS('multiAssoTalkPush.subscribe')
external JSPromise<JSString> _subscribe(
  JSString key,
  JSNumber member,
  JSNumber club,
);
@JS('multiAssoTalkPush.confirm')
external JSPromise<JSAny?> _confirm(JSString endpoint);
@JS('multiAssoTalkPush.detach')
external JSPromise<JSString> _detach();
Future<void> bindPush(int member, int club) async {
  await _bind(member.toJS, club.toJS).toDart;
}

Future<String> preparePush(int member, int club) async =>
    (await _prepare(member.toJS, club.toJS).toDart).toDart;
Future<String> subscribePush(String key, int member, int club) async =>
    (await _subscribe(key.toJS, member.toJS, club.toJS).toDart).toDart;
Future<void> confirmPush(String endpoint) async {
  await _confirm(endpoint.toJS).toDart;
}

Future<String> detachPush() async => (await _detach().toDart).toDart;
