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

  Future<String> prepare() => _prepare('forum');
  Future<String> prepareCarpool() => _prepare('carpool');

  Future<String> _prepare(String channel) async {
    final status = await browser.preparePush(member, club, channel);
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

  Future<String> enable() => _enable('forum');
  Future<String> enableCarpool() => _enable('carpool');

  Future<String> _enable(String channel) async {
    final key = _key;
    if (key == null) return 'unavailable';
    final subscription = await browser.subscribePush(
      key,
      member,
      club,
      channel,
    );
    if (subscription.isEmpty) return _prepare(channel);
    final data = jsonDecode(subscription) as Map<String, dynamic>;
    await client.dio.put<void>(
      '/api/talk/push/subscription',
      data: {
        'endpoint': data['endpoint'],
        'keys': data['keys'],
        'channel': channel,
      },
      options: _options,
    );
    await browser.confirmPush(data['endpoint'] as String, channel);
    return 'enabled';
  }

  Future<void> disable() => _disable('forum');
  Future<void> disableCarpool() => _disable('carpool');

  Future<void> _disable(String channel) async {
    final endpoint = await browser.pushEndpoint(member, club, channel);
    if (endpoint.isEmpty) return;
    await client.dio.delete<void>(
      '/api/talk/push/subscription',
      data: {'endpoint': endpoint, 'channel': channel},
      options: _options,
    );
    await browser.removePushChannel(member, club, channel, endpoint);
  }
}
