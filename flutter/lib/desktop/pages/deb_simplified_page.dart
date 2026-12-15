import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/common/formatter/id_formatter.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/models/server_model.dart';
import 'package:provider/provider.dart';

/// Option locale : 'Y' = interface RustDesk complete (technicien).
const String kDebTechnicianModeKey = 'deb-technician-mode';

bool isDebTechnicianMode() =>
    bind.mainGetLocalOption(key: kDebTechnicianModeKey) == 'Y';

void setDebTechnicianMode(bool on) => bind.mainSetLocalOption(
    key: kDebTechnicianModeKey, value: on ? 'Y' : 'N');

const Duration kDebTechnicianHold = Duration(seconds: 5);

/// Deverrouille la vue technicienne par un appui maintenu sur le logo.
class DebTechnicianLogoHold extends StatefulWidget {
  final Widget child;
  final VoidCallback onTriggered;

  const DebTechnicianLogoHold(
      {Key? key, required this.child, required this.onTriggered})
      : super(key: key);

  @override
  State<DebTechnicianLogoHold> createState() => _DebTechnicianLogoHoldState();
}

class _DebTechnicianLogoHoldState extends State<DebTechnicianLogoHold> {
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTapDown: (_) => _timer = Timer(kDebTechnicianHold, () {
          _timer = null;
          widget.onTriggered();
        }),
        onTapUp: (_) => _timer?.cancel(),
        onTapCancel: () => _timer?.cancel(),
        child: widget.child,
      );
}

/// Ecran utilisateur de DEB Remote : mon ID, mon mot de passe a usage unique,
/// et la prise en main d'un appareil distant apres confirmation.
class DebSimplifiedPage extends StatefulWidget {
  final VoidCallback onTechnicianMode;

  const DebSimplifiedPage({Key? key, required this.onTechnicianMode})
      : super(key: key);

  @override
  State<DebSimplifiedPage> createState() => _DebSimplifiedPageState();
}

class _DebSimplifiedPageState extends State<DebSimplifiedPage> {
  final _remoteId = IDTextEditingController();
  final _remotePasswd = TextEditingController();
  late bool _websocket = mainGetBoolOptionSync(kOptionAllowWebSocket);

  @override
  void dispose() {
    _remoteId.dispose();
    _remotePasswd.dispose();
    super.dispose();
  }

  bool get _canConnect =>
      _remoteId.id.isNotEmpty && _remotePasswd.text.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final textColor = Theme.of(context).textTheme.titleLarge?.color;
    return ChangeNotifierProvider.value(
      value: gFFI.serverModel,
      child: Consumer<ServerModel>(builder: (context, model, child) {
        return Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DebTechnicianLogoHold(
                    onTriggered: widget.onTechnicianMode,
                    child: Center(child: loadLogo()),
                  ),
                  const SizedBox(height: 18),
                  _sectionTitle(context, 'Mon appareil'),
                  _valueRow(
                    context,
                    label: 'ID',
                    value: model.serverId.text,
                    tooltip: 'Copier l\'ID',
                    onCopy: () =>
                        _copy(model.serverId.text, 'ID copié'),
                  ),
                  _valueRow(
                    context,
                    label: 'Mot de passe à usage unique',
                    value: model.serverPasswd.text,
                    tooltip: 'Copier le mot de passe',
                    onCopy: () => _copy(
                        model.serverPasswd.text, 'Mot de passe copié'),
                    trailing: IconButton(
                      tooltip: 'Nouveau mot de passe',
                      icon: const Icon(Icons.refresh, size: 20),
                      onPressed: () => bind.mainUpdateTemporaryPassword(),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      'Communiquez ces deux informations à votre technicien.',
                      style:
                          TextStyle(fontSize: 12, color: textColor?.withOpacity(0.6)),
                    ),
                  ),
                  const Divider(height: 36),
                  _sectionTitle(context, 'Prendre la main sur un appareil'),
                  TextField(
                    controller: _remoteId,
                    inputFormatters: [IDTextInputFormatter()],
                    decoration: const InputDecoration(
                      labelText: 'ID de l\'appareil distant',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _remotePasswd,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Mot de passe',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) {
                      if (_canConnect) _confirmAndConnect(context);
                    },
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(elevation: 0),
                    onPressed:
                        _canConnect ? () => _confirmAndConnect(context) : null,
                    icon: const Icon(Icons.desktop_windows_outlined),
                    label: const Text('Se connecter'),
                  ),
                  const SizedBox(height: 24),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final value = !_websocket;
                      await mainSetBoolOption(kOptionAllowWebSocket, value);
                      setState(() => _websocket = value);
                      showToast(value
                          ? 'WebSocket activé : à utiliser si la connexion directe échoue'
                          : 'WebSocket désactivé');
                    },
                    icon: Icon(_websocket
                        ? Icons.check_circle_outline
                        : Icons.wifi_tethering),
                    label: Text(_websocket
                        ? 'WebSocket (secours) : activé'
                        : 'WebSocket (secours)'),
                  ),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _sectionTitle(BuildContext context, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 13,
            color: Theme.of(context)
                .textTheme
                .titleLarge
                ?.color
                ?.withOpacity(0.6),
          ),
        ),
      );

  Widget _valueRow(BuildContext context,
      {required String label,
      required String value,
      required String tooltip,
      required VoidCallback onCopy,
      Widget? trailing}) {
    final textColor = Theme.of(context).textTheme.titleLarge?.color;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
      decoration: BoxDecoration(
        border: Border.all(color: MyTheme.accent.withOpacity(0.35)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: TextStyle(
                        fontSize: 11, color: textColor?.withOpacity(0.55))),
                SelectableText(
                  value.isEmpty ? '-' : value,
                  style: const TextStyle(fontSize: 20, letterSpacing: 1.5),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: tooltip,
            icon: const Icon(Icons.copy, size: 18),
            onPressed: onCopy,
          ),
          if (trailing != null) trailing,
        ],
      ),
    );
  }

  void _copy(String text, String toast) {
    if (text.isEmpty) return;
    Clipboard.setData(ClipboardData(text: text));
    showToast(toast);
  }

  void _confirmAndConnect(BuildContext context) {
    final id = _remoteId.id;
    final password = _remotePasswd.text.trim();
    if (id.isEmpty || password.isEmpty) return;
    gFFI.dialogManager.show((setState, close, context) {
      return CustomAlertDialog(
        title: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: const [
            Icon(Icons.help_outline),
            Padding(
              padding: EdgeInsets.only(left: 10),
              child: Text('Confirmer la connexion'),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Vous allez prendre la main sur l\'appareil :'),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                formatID(id),
                style:
                    const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
            ),
            const Text(
              'Une session de contrôle à distance va s\'ouvrir. '
              'N\'acceptez que si vous êtes à l\'origine de cette demande.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          dialogButton('Cancel', onPressed: close, isOutline: true),
          dialogButton('Connect', onPressed: () {
            close();
            _remotePasswd.clear();
            this.setState(() {});
            connect(context, id, password: password);
          }),
        ],
      );
    });
  }
}
