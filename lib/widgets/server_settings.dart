import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/app_config.dart';
import '../core/service_locator.dart';
import '../services/chat_backend.dart';
import '../services/groq_backend_service.dart';

class ServerSettings extends StatefulWidget {
  const ServerSettings({super.key});
  @override
  State<ServerSettings> createState() => _ServerSettingsState();
}

class _ServerSettingsState extends State<ServerSettings> {
  final _url = TextEditingController(text: Services.backend.baseUrl);
  bool _checking = false;
  String? _error;
  bool _connected = false;

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    final url = GroqBackendClient.cleanBaseUrl(_url.text);
    setState(() {
      _checking = true;
      _error = null;
      _connected = false;
    });
    try {
      if (!GroqBackendClient.looksValid(url)) {
        throw ChatBackendException(
          kDebugMode
              ? 'Enter an HTTPS server URL or choose USB for a connected device.'
              : 'No HTTPS server configured for this build.',
        );
      }
      await GroqBackendClient(baseUrl: url).health();
      if (kDebugMode) {
        await Services.settings.setDevUrl(
          url == AppConfig.backendUrl ? '' : url,
        );
      }
      _connected = true;
    } on ChatBackendException catch (e) {
      _error = e.message;
    } catch (_) {
      _error = 'Unable to save the server address. Please retry.';
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('AI server', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          if (kDebugMode) ...[
            TextField(
              controller: _url,
              enabled: !_checking,
              autocorrect: false,
              keyboardType: TextInputType.url,
              onChanged: (_) => setState(() {
                _error = null;
                _connected = false;
              }),
              decoration: const InputDecoration(
                labelText: 'Server address',
                hintText: 'https://…',
              ),
            ),
            TextButton.icon(
              onPressed: _checking
                  ? null
                  : () {
                      _url.text = 'http://127.0.0.1:3000';
                      _check();
                    },
              icon: const Icon(Icons.usb_rounded),
              label: const Text('Connect via USB (ADB reverse)'),
            ),
          ],
          if (_checking) const LinearProgressIndicator(),
          if (_connected)
            const Text('Server connected. AI credentials configured.'),
          if (_error != null)
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          OutlinedButton(
            onPressed: _checking ? null : _check,
            child: Text(
              _error != null
                  ? 'Retry'
                  : kDebugMode
                  ? 'Test and save'
                  : 'Check connection',
            ),
          ),
        ],
      ),
    ),
  );
}
