import 'dart:convert';

import 'package:dio/dio.dart';
import '../../../core/network/api_client.dart';
import '../../../core/push/talk_push_browser.dart' as browser;

class TalkPush {
  TalkPush(this.client, {required this.member, required this.club});
  final ApiClient client;
  final int member, club;
  String? _key;
  Options get _options =>
      Options(headers: {'X-Association-Id': club.toString()});

  Future<void> bind() => browser.bindPush(member, club);

  Future<String> prepare() async {
    final status = await browser.preparePush(member, club);
    if (status == 'ready') {
      final response = await client.dio.get<Map<String, dynamic>>(
        '/api/talk/push/key',
        options: _options,
      );
      _key = response.data?['publicKey'] as String?;
      if (_key == null || _key!.isEmpty) return 'unavailable';
    }
    return status;
  }

  Future<String> enable() async {
    final key = _key;
    if (key == null) return 'unavailable';
    final subscription = await browser.subscribePush(key, member, club);
    if (subscription.isEmpty) return prepare();
    final data = jsonDecode(subscription) as Map<String, dynamic>;
    await client.dio.put<void>(
      '/api/talk/push/subscription',
      data: {'endpoint': data['endpoint'], 'keys': data['keys']},
      options: _options,
    );
    await browser.confirmPush(data['endpoint'] as String);
    return 'enabled';
  }

  Future<void> disable() => client.releaseTalkPush();
}
