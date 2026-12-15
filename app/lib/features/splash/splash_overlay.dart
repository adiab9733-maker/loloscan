import 'package:material_ui/material_ui.dart';

import '../../core/theme/brand.dart';
import '../../l10n/app_localizations.dart';
import 'brand_mark.dart';

/// Animated LoloScan splash (~1.7 s), drawn over the app on cold start.
///
/// It does not delay startup: the app builds and loads underneath while the
/// animation plays, and the overlay fades away on its own. It continues the
/// native launch screen (same dark teal, same mark position) seamlessly.
class SplashOverlay extends StatefulWidget {
  const SplashOverlay({super.key, required this.child, this.enabled = true});
  final Widget child;
  final bool enabled;

  @override
  State<SplashOverlay> createState() => _SplashOverlayState();
}

class _SplashOverlayState extends State<SplashOverlay> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1700));
  late bool _visible = widget.enabled;

  @override
  void initState() {
    super.initState();
    if (_visible) {
      _c.forward().whenComplete(() {
        if (mounted) setState(() => _visible = false);
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Respect "remove animations": finish almost immediately.
    if (MediaQuery.maybeDisableAnimationsOf(context) == true && _c.isAnimating) {
      _c.duration = const Duration(milliseconds: 300);
      _c.forward(from: 0.9);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      widget.child,
      if (_visible)
        Positioned.fill(
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final t = _c.value;
              // Timeline: 0–.15 mark settles · .10–.65 beam sweeps · .45–.75
              // corners glow and wordmark reveals · .85–1 everything fades out.
              final settle = easeOut(t / 0.15);
              final sweep = Curves.easeInOutCubic.transform(((t - 0.10) / 0.55).clamp(0.0, 1.0));
              final glow = t < 0.45 ? 0.0 : (t < 0.6 ? (t - 0.45) / 0.15 : 1 - ((t - 0.6) / 0.25).clamp(0.0, 1.0));
              final words = easeOut((t - 0.45) / 0.3);
              final fade = 1 - ((t - 0.85) / 0.15).clamp(0.0, 1.0);
              return IgnorePointer(
                ignoring: t > 0.85,
                child: Opacity(opacity: fade, child: _SplashView(settle: settle, sweep: sweep, glow: glow, words: words)),
              );
            },
          ),
        ),
    ]);
  }
}

class _SplashView extends StatelessWidget {
  const _SplashView({required this.settle, required this.sweep, required this.glow, required this.words});
  final double settle;
  final double sweep;
  final double glow;
  final double words;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final markSize = MediaQuery.sizeOf(context).shortestSide * 0.5;
    return ColoredBox(
      color: Brand.darkTeal,
      child: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Transform.scale(
            scale: 0.92 + 0.08 * settle,
            child: SizedBox.square(
              dimension: markSize,
              child: CustomPaint(painter: BrandMarkPainter(beam: sweep, glow: glow, reveal: sweep)),
            ),
          ),
          SizedBox(height: markSize * 0.04),
          Opacity(
            opacity: words,
            child: Transform.translate(
              offset: Offset(0, 16 * (1 - words)),
              child: Column(children: [
                const BrandWordmark(size: 40),
                const SizedBox(height: 10),
                Text(
                  t.tagline,
                  style: const TextStyle(color: Color(0xFF9CC9C0), fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: 0.2),
                ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
