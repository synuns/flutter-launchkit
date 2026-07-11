import 'package:flutter/material.dart';
import 'package:launchkit/core/platform/app_info.dart';
import 'package:launchkit/l10n/generated/app_localizations.dart';

enum LegalDocument { privacyPolicy, termsOfService }

typedef OpenLegalTarget = Future<bool> Function(Uri uri);

final class AppLicensesPage extends StatelessWidget {
  const AppLicensesPage({required this.appInfo, super.key});

  final AppInfo appInfo;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    return Title(
      title: localizations.licensesTitle,
      color: Theme.of(context).colorScheme.primary,
      child: LicensePage(
        applicationName: appInfo.appName,
        applicationVersion: localizations.licensesApplicationVersion(
          appInfo.version,
          appInfo.buildNumber,
        ),
      ),
    );
  }
}

final class LegalPage extends StatefulWidget {
  const LegalPage({
    required this.document,
    required this.target,
    required this.onOpen,
    super.key,
  });

  static const Key openButtonKey = Key('legal.open');

  final LegalDocument document;
  final Uri? target;
  final OpenLegalTarget onOpen;

  @override
  State<LegalPage> createState() => _LegalPageState();
}

final class _LegalPageState extends State<LegalPage> {
  bool _isOpening = false;

  Future<void> _openTarget() async {
    final target = widget.target;
    if (target == null || _isOpening) {
      return;
    }

    setState(() => _isOpening = true);
    var opened = false;
    try {
      opened = await widget.onOpen(target);
    } on Object {
      opened = false;
    }

    if (!mounted) {
      return;
    }
    setState(() => _isOpening = false);
    if (!opened) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).settingsLinkOpenFailed),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final (:title, :body, :buttonLabel) = switch (widget.document) {
      LegalDocument.privacyPolicy => (
        title: localizations.privacyPolicyTitle,
        body: localizations.privacyPolicyBody,
        buttonLabel: localizations.privacyPolicyOpen,
      ),
      LegalDocument.termsOfService => (
        title: localizations.termsOfServiceTitle,
        body: localizations.termsOfServiceBody,
        buttonLabel: localizations.termsOfServiceOpen,
      ),
    };
    final targetConfigured = widget.target != null;

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 40),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Semantics(
                    header: true,
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(body, style: Theme.of(context).textTheme.bodyLarge),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    key: LegalPage.openButtonKey,
                    onPressed: targetConfigured && !_isOpening
                        ? _openTarget
                        : null,
                    icon: const Icon(Icons.open_in_new),
                    label: Text(buttonLabel),
                  ),
                  if (!targetConfigured) ...<Widget>[
                    const SizedBox(height: 12),
                    Text(
                      localizations.settingsLinkUnavailable,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
