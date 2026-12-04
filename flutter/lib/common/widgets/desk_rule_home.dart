import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../common.dart';
import '../../consts.dart';
import '../../models/platform_model.dart';
import 'desk_rule_connection.dart';

class DeskRuleHome extends StatefulWidget {
  const DeskRuleHome({super.key});

  @override
  State<DeskRuleHome> createState() => _DeskRuleHomeState();
}

enum _IosConnectionAction { clear, help }

class _IosLanguageOption {
  final String key;
  final String name;

  const _IosLanguageOption(this.key, this.name);
}

class _DeskRuleHomeState extends State<DeskRuleHome> {
  final _address = TextEditingController();
  final _fingerprint = TextEditingController();
  final _form = GlobalKey<FormState>();
  Timer? _timer;
  String _hostKey = '';
  String _passcode = '';
  bool _sharing = false;
  bool _loading = false;
  bool _connecting = false;
  List<_IosLanguageOption> _languageOptions = const [];

  @override
  void initState() {
    super.initState();
    gFFI.serverModel.addListener(_onServerChanged);
    unawaited(_refreshHost());
    unawaited(_loadIosLanguages());
    _timer = Timer.periodic(
        const Duration(seconds: 2), (_) => unawaited(_refreshHost()));
  }

  void _onServerChanged() => unawaited(_refreshHost());

  Future<void> _loadIosLanguages() async {
    if (!isIOS) return;
    try {
      final raw = await bind.mainGetLangs();
      final decoded = jsonDecode(raw) as List<dynamic>;
      final options = decoded
          .whereType<List<dynamic>>()
          .where((entry) => entry.length >= 2)
          .map((entry) => _IosLanguageOption(
                entry[0] as String,
                entry[1] as String,
              ))
          .toList(growable: false);
      if (mounted) {
        setState(() => _languageOptions = options);
      }
    } catch (error) {
      debugPrint('Failed to load languages: $error');
    }
  }

  Future<void> _refreshHost() async {
    if (_loading || isIOS) return;
    _loading = true;
    try {
      final sharing = isAndroid
          ? gFFI.serverModel.isStart
          : await bind.mainGetOption(key: kOptionStopService) == 'N';
      final key = sharing ? await bind.mainGetFingerprint() : '';
      final password = sharing ? await bind.mainGetTemporaryPassword() : '';
      if (!mounted) return;
      setState(() {
        _sharing = sharing;
        _hostKey = key;
        _passcode = password;
      });
    } finally {
      _loading = false;
    }
  }

  Future<void> _toggleHost() async {
    if (isAndroid) {
      await gFFI.serverModel.toggleService();
    } else if (_sharing) {
      await bind.mainStopService();
    } else {
      if (isMacOS) {
        final screen = bind.mainIsCanScreenRecording(prompt: true);
        final input = bind.mainIsProcessTrusted(prompt: true);
        if (!screen || !input) return;
      }
      await bind.mainStartService();
    }
    await _refreshHost();
  }

  bool _isIpAddress(String value) {
    if (InternetAddress.tryParse(value) != null) return true;
    final endpoint =
        RegExp(r'^(?:\[([^\]]+)\]|([^:]+)):(\d+)$').firstMatch(value);
    if (endpoint == null) return false;
    final port = int.tryParse(endpoint.group(3)!);
    return port != null &&
        port > 0 &&
        port <= 65535 &&
        InternetAddress.tryParse(endpoint.group(1) ?? endpoint.group(2)!) !=
            null;
  }

  Future<void> _connect() async {
    if (_connecting) return;
    if (!_form.currentState!.validate()) return;
    final address = normalizeDeskRuleAddress(_address.text);
    if (address == null) return;
    await bind.mainSetLocalOption(
        key: 'peer-fingerprint-$address',
        value: _fingerprint.text.replaceAll(RegExp(r'\s'), ''));
    if (mounted) {
      setState(() => _connecting = true);
    }
    try {
      await connect(context, address);
    } finally {
      if (mounted) {
        setState(() => _connecting = false);
      }
    }
  }

  String _savedIosFingerprint(String raw) {
    final normalized = normalizeDeskRuleAddress(raw);
    if (normalized != null) {
      final saved =
          bind.mainGetLocalOption(key: 'peer-fingerprint-$normalized');
      if (saved.isNotEmpty) return saved;
    }
    return bind.mainGetLocalOption(key: 'peer-fingerprint-${raw.trim()}');
  }

  Future<void> _selectIosLanguage(String language) async {
    await bind.mainSetLocalOption(key: kCommConfKeyLang, value: language);
    await bind.mainChangeLanguage(lang: language);
    if (mounted) setState(() {});
  }

  Widget _buildIosHome(BuildContext context) {
    final theme = Theme.of(context);
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide:
          BorderSide(color: theme.colorScheme.onSurface.withOpacity(0.48)),
    );
    InputDecoration fieldDecoration(String label, String hint) =>
        InputDecoration(
          labelText: translate(label),
          hintText: hint,
          hintStyle:
              TextStyle(color: theme.colorScheme.onSurface.withOpacity(0.64)),
          floatingLabelBehavior: FloatingLabelBehavior.always,
          floatingLabelStyle: theme.textTheme.titleSmall,
          filled: true,
          fillColor: theme.scaffoldBackgroundColor,
          border: border,
          enabledBorder: border,
          errorMaxLines: 3,
        );

    final form = Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(translate('Control Remote Desktop'),
              style: theme.textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 20),
          TextFormField(
            controller: _address,
            decoration: fieldDecoration('Device IP address', '100.64.0.10'),
            keyboardType: TextInputType.url,
            textInputAction: TextInputAction.next,
            autocorrect: false,
            enableSuggestions: false,
            onChanged: (value) {
              _fingerprint.text = _savedIosFingerprint(value);
            },
            validator: (value) => normalizeDeskRuleAddress(value ?? '') != null
                ? null
                : translate(
                    'Enter the port 21118 address, e.g. 192.168.1.10 or [fd00::1].'),
          ),
          const SizedBox(height: 8),
          Text(
            translate(
                'Port 21118 is used by default, e.g. 192.168.1.10 or [fd00::1]. Add :port to override.'),
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _fingerprint,
            decoration: fieldDecoration(
                'Device fingerprint', translate('64 hex characters')),
            textInputAction: TextInputAction.go,
            autocorrect: false,
            enableSuggestions: false,
            validator: (value) => RegExp(r'^[0-9a-fA-F]{64}$')
                    .hasMatch((value ?? '').replaceAll(RegExp(r'\s'), ''))
                ? null
                : translate(
                    'Enter the 64-character fingerprint shown on the controlled device.'),
            onFieldSubmitted: (_) => _connect(),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9a-fA-F\s]')),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  backgroundColor: Color.alphaBlend(
                      Colors.black.withOpacity(0.06), MyTheme.accent),
                  foregroundColor: Colors.white,
                  elevation: 0,
                ),
                onPressed: _connecting ? null : _connect,
                child: Text(translate('Connect'), textAlign: TextAlign.center),
              ),
              SizedBox.square(
                dimension: 48,
                child: PopupMenuButton<_IosConnectionAction>(
                  tooltip: translate('More'),
                  icon: const Icon(Icons.more_horiz),
                  onSelected: _onIosConnectionAction,
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: _IosConnectionAction.help,
                      child: Text(translate('Help')),
                    ),
                    PopupMenuItem(
                      value: _IosConnectionAction.clear,
                      child: Text(translate('Clear')),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Desk Rule'),
        actions: [
          if (_languageOptions.isNotEmpty)
            PopupMenuButton<String>(
              tooltip: translate('Language'),
              icon: const Icon(Icons.translate),
              onSelected: _selectIosLanguage,
              itemBuilder: (context) {
                final current = bind.mainGetLocalOption(key: kCommConfKeyLang);
                return [
                  CheckedPopupMenuItem(
                    value: defaultOptionLang,
                    checked: current.isEmpty || current == defaultOptionLang,
                    child: Text(translate('Default')),
                  ),
                  for (final option in _languageOptions)
                    CheckedPopupMenuItem(
                      value: option.key,
                      checked: current == option.key,
                      child: Text(translate(option.name)),
                    ),
                ];
              },
            ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Material(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(12),
                child: Padding(padding: const EdgeInsets.all(16), child: form),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _onIosConnectionAction(_IosConnectionAction action) {
    if (action == _IosConnectionAction.clear) {
      _form.currentState?.reset();
      _address.clear();
      _fingerprint.clear();
      return;
    }
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(translate('Help')),
        scrollable: true,
        content: Text([
          translate('Device IP address'),
          '192.168.1.10\n192.168.1.10:21118\nfd00::1\n[fd00::1]:21118',
          translate(
              'Port 21118 is used by default, e.g. 192.168.1.10 or [fd00::1]. Add :port to override.'),
          translate(
              'Compare each character with the fingerprint shown on the controlled device.'),
        ].join('\n\n')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(translate('Close'))),
        ],
      ),
    );
  }

  Future<void> _setPermanentPassword() async {
    final password = TextEditingController();
    final confirmation = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Set permanent password'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
              controller: password,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Password')),
          TextField(
              controller: confirmation,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Confirm password')),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () {
                if (password.text.isNotEmpty &&
                    password.text == confirmation.text) {
                  Navigator.pop(context, password.text);
                }
              },
              child: const Text('Save')),
        ],
      ),
    );
    password.dispose();
    confirmation.dispose();
    if (value == null) return;
    final saved =
        await bind.mainSetPermanentPasswordWithResult(password: value);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(
            saved ? 'Permanent password saved' : 'Could not save password'),
      ));
    }
  }

  Widget _copyable(String label, String value) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label),
      subtitle: SelectableText(value.isEmpty ? '…' : value),
      trailing: IconButton(
        tooltip: 'Copy $label',
        onPressed: value.isEmpty
            ? null
            : () => Clipboard.setData(ClipboardData(text: value)),
        icon: const Icon(Icons.copy),
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    gFFI.serverModel.removeListener(_onServerChanged);
    _address.dispose();
    _fingerprint.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (Theme.of(context).platform == TargetPlatform.iOS) {
      return _buildIosHome(context);
    }
    return Scaffold(
      appBar: isDesktop ? null : AppBar(title: const Text('Desk Rule')),
      body: SafeArea(
        child: Center(
          child: SizedBox(
            width: 480,
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(24),
              children: [
                Text('Control a device',
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 12),
                Form(
                  key: _form,
                  child: Column(
                    children: [
                      TextFormField(
                        controller: _address,
                        decoration: const InputDecoration(
                          labelText: 'Device IP address',
                          hintText: '100.64.0.10',
                        ),
                        autocorrect: false,
                        onChanged: (value) {
                          _fingerprint.text = bind.mainGetLocalOption(
                              key: 'peer-fingerprint-${value.trim()}');
                        },
                        validator: (value) => _isIpAddress(value!.trim())
                            ? null
                            : 'Enter an IPv4 or IPv6 address',
                      ),
                      TextFormField(
                        controller: _fingerprint,
                        decoration: const InputDecoration(
                            labelText: 'Device fingerprint'),
                        autocorrect: false,
                        validator: (value) => RegExp(r'^[0-9a-fA-F]{64}$')
                                .hasMatch(value!.replaceAll(RegExp(r'\s'), ''))
                            ? null
                            : 'Paste the fingerprint shown on the controlled device',
                        onFieldSubmitted: (_) => _connect(),
                      ),
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerRight,
                        child: FilledButton(
                            onPressed: _connect, child: const Text('Connect')),
                      ),
                    ],
                  ),
                ),
                if (!isIOS) ...[
                  const Divider(height: 32),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Allow remote control'),
                    subtitle: isAndroid && _sharing && !gFFI.serverModel.mediaOk
                        ? const Text(
                            'Allow screen sharing in the Android prompt')
                        : null,
                    value: _sharing,
                    onChanged: (_) => _toggleHost(),
                  ),
                  if (isAndroid)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Allow touch and keyboard control'),
                      subtitle: const Text(
                          'Enable Desk Rule in Android accessibility settings'),
                      value: gFFI.serverModel.inputOk,
                      onChanged: (_) => gFFI.serverModel.toggleInput(),
                    ),
                  if (_sharing) ...[
                    TextButton(
                        onPressed: _setPermanentPassword,
                        child: const Text('Set permanent password')),
                    const Text(
                        'Share this device’s IP address, fingerprint and temporary password with your controller.'),
                    _copyable('Fingerprint', _hostKey),
                    _copyable('Temporary password', _passcode),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
