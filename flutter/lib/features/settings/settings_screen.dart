import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/env.dart';
import '../../data/api_exception.dart';
import '../../domain/api_token.dart';
import '../../theme.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/services_scope.dart';
import '../../widgets/window_class.dart';
import 'delete_account_dialog.dart';

const defaultTokenName = 'Claude Code';
const maxTokenNameLength = 64;

String mcpAddCommand(String origin, String token) =>
    'claude mcp add --transport http training $origin/api/mcp '
    '--header "Authorization: Bearer $token"';

String settingsErrorMessage(Object? error, String fallback) {
  if (error is NetworkException) {
    return 'Could not reach the server. Check your connection and try again.';
  }
  if (error is ApiException) return error.message;
  return fallback;
}

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, this.origin, this.onSignOut});

  /// Origin shown in the MCP command; defaults to the API origin.
  final String? origin;

  /// Defaults to `AuthService.logout` from the services scope.
  final VoidCallback? onSignOut;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController(text: defaultTokenName);
  Timer? _copiedTimer;
  bool _started = false;

  List<ApiTokenSummary>? _tokens;
  Object? _loadError;
  bool _loading = true;
  bool _busy = false;
  String? _createError;
  String? _createdToken;
  bool _copied = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load();
  }

  @override
  void dispose() {
    _copiedTimer?.cancel();
    _name.dispose();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    final api = ServicesScope.of(context).apiTokens;
    if (!silent) {
      setState(() {
        _loading = true;
        _loadError = null;
      });
    }
    try {
      final tokens = await api.list();
      if (!mounted) return;
      setState(() {
        _tokens = tokens;
        _loadError = null;
        _loading = false;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        if (_tokens == null || !silent) _loadError = error;
        _loading = false;
      });
    }
  }

  Future<void> _create() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    final api = ServicesScope.of(context).apiTokens;
    setState(() {
      _busy = true;
      _createError = null;
    });
    try {
      final created = await api.create(_name.text.trim());
      if (!mounted) return;
      _copiedTimer?.cancel();
      setState(() {
        _createdToken = created.token;
        _copied = false;
      });
      await _load(silent: true);
    } on Object catch (error) {
      if (!mounted) return;
      setState(
        () => _createError = settingsErrorMessage(
          error,
          'Could not create the token.',
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copy(String command) async {
    await Clipboard.setData(ClipboardData(text: command));
    if (!mounted) return;
    setState(() => _copied = true);
    _copiedTimer?.cancel();
    _copiedTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  Future<void> _revoke(ApiTokenSummary token) async {
    final api = ServicesScope.of(context).apiTokens;
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await confirmDialog(
      context,
      title: 'Revoke “${token.name}”?',
      message: 'Anything using this token will stop working.',
      confirmLabel: 'Revoke',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    try {
      await api.revoke(token.id);
    } on Object catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            settingsErrorMessage(error, 'Could not revoke the token.'),
          ),
        ),
      );
      return;
    }
    if (!mounted) return;
    await _load(silent: true);
  }

  Future<void> _openPrivacyPolicy() => launchUrl(
    apiBaseUri().resolve('/privacy'),
    mode: LaunchMode.externalApplication,
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final services = ServicesScope.of(context);
    final wide = windowClassOf(context) != WindowClass.compact;
    final pad = wide ? 24.0 : 16.0;

    return ContentWidth(
      maxWidth: 672,
      child: ListView(
        padding: EdgeInsets.fromLTRB(pad, pad, pad, 24),
        children: [
          _Section(
            title: 'API tokens',
            subtitle: 'For Claude Code / MCP. Full access — keep it secret.',
            children: [
              _buildForm(),
              if (_createdToken != null) _buildCreated(_createdToken!),
              _buildTokens(),
            ],
          ),
          const SizedBox(height: 16),
          _Section(
            title: 'Appearance',
            children: [
              ListenableBuilder(
                listenable: services.theme,
                builder: (context, _) => SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment(
                        value: ThemeMode.light,
                        icon: Icon(Icons.light_mode_outlined),
                        label: Text('Light'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.dark,
                        icon: Icon(Icons.dark_mode_outlined),
                        label: Text('Dark'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.system,
                        icon: Icon(Icons.brightness_auto_outlined),
                        label: Text('Auto'),
                      ),
                    ],
                    selected: {services.theme.mode},
                    showSelectedIcon: false,
                    style: const ButtonStyle(
                      minimumSize: WidgetStatePropertyAll(Size(48, 48)),
                    ),
                    onSelectionChanged: (selection) =>
                        services.theme.setMode(selection.first),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _Section(
            title: 'Account',
            children: [
              ListenableBuilder(
                listenable: services.auth,
                builder: (context, _) => Text(
                  services.auth.user?.email ?? '',
                  style: theme.textTheme.bodyLarge,
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: widget.onSignOut ?? services.auth.logout,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, 48),
                  ),
                  icon: const Icon(Icons.logout),
                  label: const Text('Sign out'),
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  TextButton.icon(
                    onPressed: _openPrivacyPolicy,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    icon: const Icon(Icons.privacy_tip_outlined),
                    label: const Text('Privacy policy'),
                  ),
                  TextButton.icon(
                    onPressed: () =>
                        showDeleteAccountDialog(context, services.auth),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      foregroundColor: theme.colorScheme.error,
                    ),
                    icon: const Icon(Icons.delete_forever_outlined),
                    label: const Text('Delete account'),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildForm() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextFormField(
            controller: _name,
            readOnly: _busy,
            maxLength: maxTokenNameLength,
            textInputAction: TextInputAction.done,
            decoration: const InputDecoration(
              labelText: 'Name',
              border: OutlineInputBorder(),
            ),
            validator: (value) => (value ?? '').trim().isEmpty
                ? 'Enter a name for the token.'
                : null,
            onFieldSubmitted: (_) => _create(),
          ),
          if (_createError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                _createError!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          FilledButton.icon(
            onPressed: _busy ? null : _create,
            style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
            icon: _busy
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.vpn_key_outlined),
            label: const Text('Create token'),
          ),
        ],
      ),
    );
  }

  Widget _buildCreated(String token) {
    final theme = Theme.of(context);
    final color =
        theme.extension<ApexColors>()?.success ?? theme.colorScheme.primary;
    final command = mcpAddCommand(widget.origin ?? apiBaseUri().origin, token);
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          border: Border.all(color: color.withValues(alpha: 0.3)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Copy now — shown only once.',
              style: theme.textTheme.labelLarge?.copyWith(color: color),
            ),
            const SizedBox(height: 8),
            SelectableText(
              command,
              style: theme.textTheme.bodySmall?.copyWith(
                fontFamily: 'monospace',
                height: 1.5,
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => _copy(command),
              style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
              icon: Icon(_copied ? Icons.check : Icons.copy),
              label: Text(_copied ? 'Copied' : 'Copy'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTokens() {
    final theme = Theme.of(context);
    if (_loading) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Semantics(
            label: 'Loading',
            child: const CircularProgressIndicator(),
          ),
        ),
      );
    }
    if (_loadError != null && _tokens == null) {
      return Column(
        children: [
          Text(
            settingsErrorMessage(_loadError, 'Could not load your tokens.'),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: _load,
            style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
            icon: const Icon(Icons.refresh),
            label: const Text('Try again'),
          ),
        ],
      );
    }
    final tokens = _tokens ?? const <ApiTokenSummary>[];
    if (tokens.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: Border.all(color: theme.colorScheme.outlineVariant),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          'No active tokens.',
          style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
        ),
      );
    }
    return Column(
      children: [
        for (final token in tokens)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _TokenTile(token: token, onRevoke: () => _revoke(token)),
          ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children, this.subtitle});

  final String title;
  final String? subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(title, style: theme.textTheme.titleMedium),
            ),
            if (subtitle != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  subtitle!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            for (final child in children)
              Padding(padding: const EdgeInsets.only(top: 16), child: child),
          ],
        ),
      ),
    );
  }
}

class _TokenTile extends StatelessWidget {
  const _TokenTile({required this.token, required this.onRevoke});

  final ApiTokenSummary token;
  final VoidCallback onRevoke;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final created = DateFormat.yMd().format(token.createdAt.toLocal());
    final lastUsed = token.lastUsedAt == null
        ? 'never'
        : DateFormat.yMd().add_jm().format(token.lastUsedAt!.toLocal());
    return Container(
      padding: const EdgeInsets.only(left: 16, right: 4, top: 4, bottom: 4),
      decoration: BoxDecoration(
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  token.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall,
                ),
                Text(
                  'created $created · last used $lastUsed',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onRevoke,
            tooltip: 'Revoke token ${token.name}',
            color: theme.colorScheme.error,
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
    );
  }
}
