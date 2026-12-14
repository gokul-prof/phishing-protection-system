import 'package:material_ui/material_ui.dart';

import '../../core/i18n/app_strings.dart';
import '../../core/i18n/i18n_extension.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onFinished});

  final Future<void> Function() onFinished;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _controller = PageController();
  int _page = 0;
  bool _saving = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await widget.onFinished();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _next(int total) async {
    if (_page >= total - 1) {
      await _finish();
      return;
    }
    await _controller.nextPage(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = context.s;
    final slides = _slides(s);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _saving ? null : _finish,
                      child: Text(s.onboardingSkip),
                    ),
                  ),
                  Expanded(
                    child: PageView.builder(
                      controller: _controller,
                      itemCount: slides.length,
                      onPageChanged: (index) => setState(() => _page = index),
                      itemBuilder: (context, index) {
                        final slide = slides[index];
                        return Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            CircleAvatar(
                              radius: 48,
                              backgroundColor: theme.colorScheme.primaryContainer,
                              child: Icon(
                                slide.icon,
                                size: 48,
                                color: theme.colorScheme.onPrimaryContainer,
                              ),
                            ),
                            const SizedBox(height: 32),
                            Text(
                              slide.title,
                              style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              slide.body,
                              style: theme.textTheme.bodyLarge?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < slides.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: _page == i ? 24 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: _page == i
                                ? theme.colorScheme.primary
                                : theme.colorScheme.outlineVariant,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      if (_page > 0)
                        OutlinedButton(
                          onPressed: _saving
                              ? null
                              : () => _controller.previousPage(
                                    duration: const Duration(milliseconds: 260),
                                    curve: Curves.easeOut,
                                  ),
                          child: Text(s.onboardingBack),
                        )
                      else
                        const SizedBox.shrink(),
                      const Spacer(),
                      FilledButton(
                        onPressed: _saving ? null : () => _next(slides.length),
                        child: Text(
                          _page == slides.length - 1
                              ? s.onboardingGetStarted
                              : s.onboardingNext,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<_Slide> _slides(AppStrings s) => [
        _Slide(
          icon: Icons.qr_code_scanner,
          title: s.onboardingTitle1,
          body: s.onboardingBody1,
        ),
        _Slide(
          icon: Icons.picture_as_pdf_outlined,
          title: s.onboardingTitle2,
          body: s.onboardingBody2,
        ),
        _Slide(
          icon: Icons.verified_user_outlined,
          title: s.onboardingTitle3,
          body: s.onboardingBody3,
        ),
      ];
}

class _Slide {
  const _Slide({required this.icon, required this.title, required this.body});

  final IconData icon;
  final String title;
  final String body;
}
