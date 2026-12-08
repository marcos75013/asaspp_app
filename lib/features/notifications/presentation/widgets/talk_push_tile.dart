import 'package:flutter/material.dart';
import '../../data/talk_push.dart';

class TalkPushTile extends StatefulWidget {
  const TalkPushTile({
    super.key,
    required this.push,
    required this.followedReplies,
    this.carpool = false,
  });
  final TalkPush push;
  final bool followedReplies;
  final bool carpool;

  @override
  State<TalkPushTile> createState() => _TalkPushTileState();
}

class _TalkPushTileState extends State<TalkPushTile>
    with WidgetsBindingObserver {
  String _status = 'loading';
  bool _busy = false;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didUpdateWidget(TalkPushTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.push != widget.push ||
        oldWidget.followedReplies != widget.followedReplies) {
      _refresh();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_busy) _refresh();
  }

  Future<void> _refresh() async {
    final request = ++_request;
    if (!widget.followedReplies) {
      setState(() {
        _status = 'off';
        _busy = false;
      });
      return;
    }
    setState(() {
      _status = 'loading';
      _busy = true;
    });
    var status = 'unavailable';
    try {
      status = widget.carpool
          ? await widget.push.prepareCarpool()
          : await widget.push.prepare();
    } catch (_) {
      // Retry remains available for network and browser storage failures.
    }
    if (mounted && request == _request) {
      setState(() {
        _status = status;
        _busy = false;
      });
    }
  }

  Future<void> _toggle() async {
    final request = ++_request;
    setState(() => _busy = true);
    try {
      if (_status == 'enabled') {
        await (widget.carpool
            ? widget.push.disableCarpool()
            : widget.push.disable());
        if (mounted && request == _request) await _refresh();
      } else {
        final status = await (widget.carpool
            ? widget.push.enableCarpool()
            : widget.push.enable());
        if (mounted && request == _request) setState(() => _status = status);
      }
    } catch (_) {
      if (mounted && request == _request) {
        setState(() => _status = 'unavailable');
      }
    } finally {
      if (mounted && request == _request) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final description = switch (_status) {
      'install' =>
        'Dans Safari, touche Partager puis « Sur l’écran d’accueil ». Ouvre MultiAsso depuis son icône pour activer les alertes (iOS 16.4 ou ultérieur).',
      'denied' =>
        'Les notifications sont bloquées. Autorise MultiAsso dans les réglages de notifications de ton appareil ou de ton navigateur.',
      'off' when widget.carpool =>
        'Active les alertes d’annulation ci-dessus pour les recevoir sur cet appareil.',
      'off' =>
        'Active les alertes des discussions suivies ci-dessus pour recevoir les réponses sur cet appareil.',
      'ready' when widget.carpool =>
        'Reçois une notification si le conducteur annule un trajet que tu as réservé.',
      'ready' =>
        'Reçois les nouvelles réponses à tes discussions suivies même quand MultiAsso est fermé.',
      'enabled' when widget.carpool =>
        'Cet appareil reçoit les annulations de tes trajets réservés pour ce club.',
      'enabled' =>
        'Cet appareil reçoit les nouvelles réponses à tes discussions suivies dans ce club.',
      'unsupported' =>
        'Ce navigateur ne prend pas en charge les notifications sur cet appareil.',
      'unavailable' =>
        'Impossible de configurer les notifications pour le moment.',
      _ => 'Vérification de cet appareil…',
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.carpool
                  ? 'Covoiturage sur cet appareil'
                  : 'Discussions sur cet appareil',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(description),
            if (_status == 'ready' ||
                _status == 'enabled' ||
                _status == 'unavailable') ...[
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: _busy
                    ? null
                    : _status == 'unavailable'
                    ? _refresh
                    : _toggle,
                child: Text(
                  _status == 'enabled'
                      ? 'Désactiver'
                      : _status == 'ready'
                      ? 'Activer sur cet appareil'
                      : 'Réessayer',
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
