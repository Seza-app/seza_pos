import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'sezarea_kiosk_screensaver_content.dart';

class SezareaKioskScreenSaver extends StatefulWidget {
  const SezareaKioskScreenSaver({
    super.key,
    required this.onStart,
    this.playlist = defaultSezareaKioskScreenSaverPlaylist,
  });

  final VoidCallback onStart;
  final SezareaKioskScreenSaverPlaylist playlist;

  @override
  State<SezareaKioskScreenSaver> createState() =>
      _SezareaKioskScreenSaverState();
}

class _SezareaKioskScreenSaverState extends State<SezareaKioskScreenSaver>
    with SingleTickerProviderStateMixin {
  late final AnimationController _atmosphereController;
  Timer? _sceneTimer;
  int _sceneIndex = 0;
  bool _assetsQueued = false;

  @override
  void initState() {
    super.initState();
    _atmosphereController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    )..repeat();
    _startSceneTimer();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_assetsQueued) {
      _assetsQueued = true;
      _preloadCurrentAndNext();
    }
  }

  @override
  void dispose() {
    _sceneTimer?.cancel();
    _atmosphereController.dispose();
    super.dispose();
  }

  void _startSceneTimer() {
    _sceneTimer?.cancel();
    if (widget.playlist.scenes.length < 2) return;
    _sceneTimer = Timer.periodic(widget.playlist.sceneDuration, (_) {
      if (!mounted) return;
      setState(() {
        _sceneIndex = (_sceneIndex + 1) % widget.playlist.scenes.length;
      });
      _preloadCurrentAndNext();
    });
  }

  void _preloadCurrentAndNext() {
    if (widget.playlist.scenes.isEmpty) return;
    final current = widget.playlist.scenes[_sceneIndex];
    final next = widget
        .playlist
        .scenes[(_sceneIndex + 1) % widget.playlist.scenes.length];
    unawaited(precacheImage(AssetImage(current.assetPath), context));
    if (next.assetPath != current.assetPath) {
      unawaited(precacheImage(AssetImage(next.assetPath), context));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.playlist.scenes.isEmpty) {
      return const ColoredBox(color: Color(0xFF06152D));
    }
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final scene = widget.playlist.scenes[_sceneIndex];

    return Semantics(
      container: true,
      button: true,
      label: 'Sezarea Kiosk. Touchez pour commencer.',
      child: GestureDetector(
        key: const Key('sezarea-kiosk-screensaver'),
        behavior: HitTestBehavior.opaque,
        onTap: widget.onStart,
        child: ColoredBox(
          color: const Color(0xFF06152D),
          child: RepaintBoundary(
            child: Stack(
              fit: StackFit.expand,
              children: [
                AnimatedSwitcher(
                  duration: reducedMotion
                      ? Duration.zero
                      : widget.playlist.transitionDuration,
                  reverseDuration: reducedMotion
                      ? Duration.zero
                      : widget.playlist.transitionDuration,
                  switchInCurve: Curves.easeInOutCubic,
                  switchOutCurve: Curves.easeInOutCubic,
                  transitionBuilder: (child, animation) => _CinematicTransition(
                    animation: animation,
                    reducedMotion: reducedMotion,
                    child: child,
                  ),
                  child: _CinematicScene(
                    key: ValueKey(scene.id),
                    scene: scene,
                    duration: widget.playlist.sceneDuration,
                    reducedMotion: reducedMotion,
                  ),
                ),
                if (!reducedMotion)
                  IgnorePointer(
                    child: AnimatedBuilder(
                      animation: _atmosphereController,
                      builder: (context, _) => CustomPaint(
                        painter: _AtmospherePainter(
                          progress: _atmosphereController.value,
                        ),
                      ),
                    ),
                  ),
                _ScreenSaverChrome(
                  scene: scene,
                  sceneIndex: _sceneIndex,
                  sceneCount: widget.playlist.scenes.length,
                  pulse: reducedMotion ? null : _atmosphereController,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CinematicTransition extends StatelessWidget {
  const _CinematicTransition({
    required this.animation,
    required this.reducedMotion,
    required this.child,
  });

  final Animation<double> animation;
  final bool reducedMotion;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (reducedMotion) return child;
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeInOutCubic,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0.018, 0),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}

class _CinematicScene extends StatefulWidget {
  const _CinematicScene({
    super.key,
    required this.scene,
    required this.duration,
    required this.reducedMotion,
  });

  final SezareaKioskScene scene;
  final Duration duration;
  final bool reducedMotion;

  @override
  State<_CinematicScene> createState() => _CinematicSceneState();
}

class _CinematicSceneState extends State<_CinematicScene>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    if (!widget.reducedMotion) _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.reducedMotion) return _image(1);
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) =>
          _image(Curves.easeInOut.transform(_controller.value)),
    );
  }

  Widget _image(double progress) {
    final translation = Offset.lerp(
      widget.scene.motionBegin,
      widget.scene.motionEnd,
      progress,
    )!;
    return ClipRect(
      child: FractionalTranslation(
        translation: translation,
        child: Transform.scale(
          scale: 1.035 + (0.055 * progress),
          child: Image.asset(
            widget.scene.assetPath,
            fit: BoxFit.cover,
            alignment: widget.scene.imageAlignment,
            filterQuality: FilterQuality.medium,
            gaplessPlayback: true,
          ),
        ),
      ),
    );
  }
}

class _ScreenSaverChrome extends StatelessWidget {
  const _ScreenSaverChrome({
    required this.scene,
    required this.sceneIndex,
    required this.sceneCount,
    required this.pulse,
  });

  final SezareaKioskScene scene;
  final int sceneIndex;
  final int sceneCount;
  final Animation<double>? pulse;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final compact = constraints.maxWidth < 650;
      final horizontal = compact ? 24.0 : 54.0;
      final infoOnRight = scene.contentSide == SezareaKioskContentSide.right;
      final informationWidth = compact
          ? constraints.maxWidth - (horizontal * 2)
          : math.min(480.0, constraints.maxWidth * 0.28);
      return Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: infoOnRight
                    ? Alignment.centerRight
                    : Alignment.centerLeft,
                end: infoOnRight ? Alignment.centerLeft : Alignment.centerRight,
                colors: const [
                  Color(0xD90B1D38),
                  Color(0x8F0B1D38),
                  Color(0x180B1D38),
                  Color(0x4D06152D),
                ],
                stops: [0, 0.34, 0.7, 1],
              ),
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x8A06152D),
                  Color(0x0006152D),
                  Color(0xC906152D),
                ],
                stops: [0, 0.46, 1],
              ),
            ),
          ),
          Positioned(
            left: horizontal,
            top: compact ? 28 : 42,
            child: _SezareaBrand(pulse: pulse),
          ),
          Positioned(
            left: infoOnRight ? null : horizontal,
            right: infoOnRight ? horizontal : null,
            top: compact ? 112 : 104,
            bottom: compact ? null : 104,
            width: informationWidth,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 700),
              child: Align(
                key: ValueKey(scene.id),
                alignment: compact
                    ? (infoOnRight ? Alignment.topRight : Alignment.topLeft)
                    : (infoOnRight
                          ? Alignment.centerRight
                          : Alignment.centerLeft),
                child: _SceneInformation(
                  key: const Key('sezarea-kiosk-scene-information'),
                  scene: scene,
                  compact: compact,
                  alignRight: infoOnRight,
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: Center(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: horizontal),
                child: _TouchToStartPrompt(pulse: pulse),
              ),
            ),
          ),
          Positioned(
            left: horizontal,
            right: horizontal,
            bottom: compact ? 24 : 32,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var index = 0; index < sceneCount; index++) ...[
                  if (index > 0) const SizedBox(width: 7),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 450),
                    width: index == sceneIndex ? 28 : 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: index == sceneIndex
                          ? const Color(0xFF67B5FF)
                          : const Color(0x8FFFFFFF),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      );
    },
  );
}

class _SceneInformation extends StatelessWidget {
  const _SceneInformation({
    super.key,
    required this.scene,
    required this.compact,
    required this.alignRight,
  });

  final SezareaKioskScene scene;
  final bool compact;
  final bool alignRight;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: alignRight
        ? CrossAxisAlignment.end
        : CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        scene.overline,
        textAlign: alignRight ? TextAlign.right : TextAlign.left,
        style: TextStyle(
          color: const Color(0xFF8EC5FF),
          fontSize: compact ? 13 : 17,
          fontWeight: FontWeight.w900,
          letterSpacing: compact ? 1.6 : 2.4,
        ),
      ),
      const SizedBox(height: 11),
      Text(
        scene.title,
        maxLines: 2,
        textAlign: alignRight ? TextAlign.right : TextAlign.left,
        style: TextStyle(
          color: Colors.white,
          fontSize: compact ? 34 : 54,
          height: 0.98,
          fontWeight: FontWeight.w900,
          letterSpacing: compact ? -0.8 : -1.4,
          shadows: const [
            Shadow(
              color: Color(0x7A000000),
              blurRadius: 22,
              offset: Offset(0, 4),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      Text(
        scene.message,
        maxLines: compact ? 3 : 4,
        textAlign: alignRight ? TextAlign.right : TextAlign.left,
        style: TextStyle(
          color: const Color(0xFFE8F2FF),
          fontSize: compact ? 15 : 20,
          height: 1.35,
          fontWeight: FontWeight.w600,
        ),
      ),
    ],
  );
}

class _SezareaBrand extends StatelessWidget {
  const _SezareaBrand({required this.pulse});

  final Animation<double>? pulse;

  @override
  Widget build(BuildContext context) {
    Widget brand(double progress) {
      final glow = 0.18 + (math.sin(progress * math.pi * 2) + 1) * 0.08;
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
        decoration: BoxDecoration(
          color: const Color(0xB80A2A58),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0x99BFE0FF)),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF54A9FF).withValues(alpha: glow),
              blurRadius: 24,
              spreadRadius: 2,
            ),
          ],
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.public_rounded, color: Color(0xFF8CC8FF), size: 24),
            SizedBox(width: 9),
            Text(
              'SEZAREA',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.6,
              ),
            ),
            SizedBox(width: 8),
            Text(
              'KIOSK',
              style: TextStyle(
                color: Color(0xFF8CC8FF),
                fontSize: 12,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.7,
              ),
            ),
          ],
        ),
      );
    }

    final animation = pulse;
    if (animation == null) return brand(0);
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) => brand(animation.value),
    );
  }
}

class _TouchToStartPrompt extends StatelessWidget {
  const _TouchToStartPrompt({required this.pulse});

  final Animation<double>? pulse;

  @override
  Widget build(BuildContext context) {
    Widget prompt(double progress) {
      final wave = (math.sin(progress * math.pi * 2) + 1) / 2;
      return Transform.scale(
        scale: 1 + (wave * 0.025),
        child: Container(
          key: const Key('sezarea-kiosk-touch-to-start'),
          constraints: const BoxConstraints(minHeight: 58),
          padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 15),
          decoration: BoxDecoration(
            color: Color.lerp(const Color(0xD9FFFFFF), Colors.white, wave),
            borderRadius: BorderRadius.circular(32),
            border: Border.all(color: const Color(0xC7FFFFFF)),
            boxShadow: [
              BoxShadow(
                color: const Color(
                  0xFF58AFFF,
                ).withValues(alpha: 0.22 + (wave * 0.18)),
                blurRadius: 26 + (wave * 12),
                spreadRadius: wave * 2,
              ),
            ],
          ),
          child: const FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.touch_app_rounded,
                  color: Color(0xFF0B3B78),
                  size: 25,
                ),
                SizedBox(width: 11),
                Text(
                  'TOUCHEZ POUR COMMENCER',
                  style: TextStyle(
                    color: Color(0xFF0B2E61),
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.05,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final animation = pulse;
    if (animation == null) return prompt(0);
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) => prompt(animation.value),
    );
  }
}

class _AtmospherePainter extends CustomPainter {
  const _AtmospherePainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    for (var index = 0; index < 18; index++) {
      final seed = index / 18;
      final cycle = (progress + seed) % 1;
      final x = size.width * ((seed * 1.71 + cycle * 0.035) % 1);
      final y = size.height * (0.14 + ((seed * 2.37 + cycle * 0.2) % 0.74));
      final opacity = math.sin(cycle * math.pi).clamp(0.0, 1.0) * 0.16;
      paint.color = const Color(0xFFCFE9FF).withValues(alpha: opacity);
      canvas.drawCircle(Offset(x, y), 1.1 + ((index % 4) * 0.55), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _AtmospherePainter oldDelegate) =>
      oldDelegate.progress != progress;
}
