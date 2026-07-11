import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:launchkit/features/onboarding/onboarding_controller.dart';
import 'package:launchkit/l10n/generated/app_localizations.dart';

typedef OnboardingCompletionCallback =
    FutureOr<void> Function(BuildContext context);

final class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({this.onCompleted, this.pageController, super.key});

  final OnboardingCompletionCallback? onCompleted;

  /// When supplied, ownership transfers to this widget and it is disposed
  /// together with the onboarding page.
  final PageController? pageController;

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

final class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  static const int _pageCount = 3;
  static const Duration _pageAnimationDuration = Duration(milliseconds: 250);

  late final PageController _pageController;
  int _currentPage = 0;
  bool _isCompleting = false;

  @override
  void initState() {
    super.initState();
    _pageController = widget.pageController ?? PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final pages = <_OnboardingPageContent>[
      _OnboardingPageContent(
        title: localizations.onboardingPageOneTitle,
        body: localizations.onboardingPageOneBody,
      ),
      _OnboardingPageContent(
        title: localizations.onboardingPageTwoTitle,
        body: localizations.onboardingPageTwoBody,
      ),
      _OnboardingPageContent(
        title: localizations.onboardingPageThreeTitle,
        body: localizations.onboardingPageThreeBody,
      ),
    ];
    final isLastPage = _currentPage == _pageCount - 1;

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final pageHeight = math.max(240.0, constraints.maxHeight * 0.5);
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: math.max(0, constraints.maxHeight - 40),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Semantics(
                      header: true,
                      child: Text(
                        localizations.onboardingTitle,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton(
                        onPressed: _isCompleting ? null : _startCompletion,
                        child: Text(localizations.onboardingSkip),
                      ),
                    ),
                    SizedBox(
                      height: pageHeight,
                      child: PageView.builder(
                        controller: _pageController,
                        itemCount: pages.length,
                        onPageChanged: (int page) {
                          setState(() => _currentPage = page);
                        },
                        itemBuilder: (BuildContext context, int index) {
                          return _OnboardingPageBody(content: pages[index]);
                        },
                      ),
                    ),
                    const SizedBox(height: 16),
                    _OnboardingProgress(
                      currentPage: _currentPage,
                      pageCount: _pageCount,
                      semanticLabel: localizations.onboardingProgressLabel(
                        _currentPage + 1,
                        _pageCount,
                      ),
                    ),
                    const SizedBox(height: 24),
                    OverflowBar(
                      alignment: MainAxisAlignment.end,
                      overflowAlignment: OverflowBarAlignment.end,
                      spacing: 12,
                      overflowSpacing: 8,
                      children: <Widget>[
                        if (_currentPage > 0)
                          OutlinedButton(
                            onPressed: _isCompleting ? null : _goBack,
                            child: Text(localizations.onboardingBack),
                          ),
                        FilledButton(
                          onPressed: _isCompleting
                              ? null
                              : isLastPage
                              ? _startCompletion
                              : _goNext,
                          child: Text(
                            isLastPage
                                ? localizations.onboardingFinish
                                : localizations.onboardingNext,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  void _goBack() {
    unawaited(
      _pageController.animateToPage(
        _currentPage - 1,
        duration: _pageAnimationDuration,
        curve: Curves.easeOutCubic,
      ),
    );
  }

  void _goNext() {
    unawaited(
      _pageController.animateToPage(
        _currentPage + 1,
        duration: _pageAnimationDuration,
        curve: Curves.easeOutCubic,
      ),
    );
  }

  void _startCompletion() {
    unawaited(_complete());
  }

  Future<void> _complete() async {
    if (_isCompleting) {
      return;
    }

    setState(() => _isCompleting = true);
    try {
      await ref.read(onboardingControllerProvider.notifier).complete();
      if (!mounted) {
        return;
      }

      await widget.onCompleted?.call(context);
    } finally {
      if (mounted) {
        setState(() => _isCompleting = false);
      }
    }
  }
}

final class _OnboardingPageContent {
  const _OnboardingPageContent({required this.title, required this.body});

  final String title;
  final String body;
}

final class _OnboardingPageBody extends StatelessWidget {
  const _OnboardingPageBody({required this.content});

  final _OnboardingPageContent content;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final contentConstraints = constraints.deflate(
          const EdgeInsets.symmetric(vertical: 16),
        );
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: contentConstraints.maxHeight,
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Semantics(
                    header: true,
                    child: Text(
                      content.title,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    content.body,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

final class _OnboardingProgress extends StatelessWidget {
  const _OnboardingProgress({
    required this.currentPage,
    required this.pageCount,
    required this.semanticLabel,
  });

  final int currentPage;
  final int pageCount;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Semantics(
      label: semanticLabel,
      liveRegion: true,
      child: ExcludeSemantics(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List<Widget>.generate(pageCount, (int index) {
            final selected = index == currentPage;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: selected ? 24 : 8,
              height: 8,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                color: selected
                    ? colorScheme.primary
                    : colorScheme.outlineVariant,
                borderRadius: BorderRadius.circular(4),
              ),
            );
          }),
        ),
      ),
    );
  }
}
