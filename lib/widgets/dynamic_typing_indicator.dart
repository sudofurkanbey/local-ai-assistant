import 'dart:math';
import 'package:flutter/material.dart';
import '../services/localization_service.dart';

enum IndicatorState { analyzing, searching, thinking, exploding }

class DynamicTypingIndicator extends StatefulWidget {
  final bool isDark;
  final IndicatorState state;
  final VoidCallback? onExploded;

  const DynamicTypingIndicator({
    super.key,
    required this.isDark,
    required this.state,
    this.onExploded,
  });

  @override
  State<DynamicTypingIndicator> createState() => _DynamicTypingIndicatorState();
}

class _DynamicTypingIndicatorState extends State<DynamicTypingIndicator> with TickerProviderStateMixin {
  late AnimationController _loopController;
  late AnimationController _transitionController;
  late AnimationController _explodeController;

  @override
  void initState() {
    super.initState();

    _loopController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();

    _transitionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );

    _explodeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350), 
    );

    _explodeController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        widget.onExploded?.call();
      }
    });

    if (widget.state == IndicatorState.exploding) {
      _explodeController.forward();
    } else if (widget.state == IndicatorState.thinking) {
      _transitionController.value = 1.0;
    }
  }

  @override
  void didUpdateWidget(covariant DynamicTypingIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) {
      if (widget.state == IndicatorState.exploding) {
        _explodeController.forward();
      } else if (widget.state == IndicatorState.thinking && oldWidget.state != IndicatorState.thinking) {
        _transitionController.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _loopController.dispose();
    _transitionController.dispose();
    _explodeController.dispose();
    super.dispose();
  }

  Widget _buildText() {
    String text = "";
    if (widget.state == IndicatorState.analyzing) text = LocalizationService.t('analyzing_context');
    if (widget.state == IndicatorState.searching) text = LocalizationService.t('searching_web');
    if (widget.state == IndicatorState.thinking) text = LocalizationService.t('thinking_dot');
    
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      transitionBuilder: (child, animation) {
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(begin: const Offset(0.2, 0), end: Offset.zero).animate(animation),
            child: child,
          ),
        );
      },
      child: text.isNotEmpty
          ? Padding(
              key: ValueKey(text),
              padding: const EdgeInsets.only(left: 12),
              child: Text(
                text,
                style: TextStyle(
                  color: widget.isDark ? Colors.white70 : Colors.black54,
                  fontSize: 13,
                  fontStyle: FontStyle.italic,
                ),
              ),
            )
          : const SizedBox.shrink(key: ValueKey("empty")),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dotColor = widget.isDark ? Colors.white : Colors.black87;

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 36,
          height: 36,
          child: AnimatedBuilder(
            animation: Listenable.merge([_loopController, _transitionController, _explodeController]),
            builder: (context, child) {
              final t = _loopController.value * 2 * pi;
              final trans = _transitionController.value; 
              final expl = _explodeController.value; 

              List<Widget> stackChildren = [];

              stackChildren.addAll(List.generate(3, (index) {
                final linearX = index * 12.0 + 6.0;
                final linearY = 18.0 + sin(t - (index * 1.5)) * 6.0;

                final angleOffset = (t * 2.0) - (index * (2 * pi / 3)); 
                final circX = 18.0 + cos(angleOffset) * 10.0;
                final circY = 18.0 + sin(angleOffset) * 10.0;

                double x = linearX + (circX - linearX) * trans;
                double y = linearY + (circY - linearY) * trans;

                final moveProgress = Curves.easeIn.transform((expl / 0.3).clamp(0.0, 1.0));
                x = x + (18.0 - x) * moveProgress;
                y = y + (18.0 - y) * moveProgress;

                final dotOpacity = expl < 0.3 ? 1.0 : 0.0;

                return Positioned(
                  left: x - 3, 
                  top: y - 3,
                  child: Opacity(
                    opacity: dotOpacity,
                    child: Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: dotColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                );
              }));

              if (expl > 0.3) {
                final burstProgress = Curves.easeOut.transform((expl - 0.3) / 0.7);
                stackChildren.addAll(List.generate(6, (pIndex) {
                  final pAngle = pIndex * (2 * pi / 6);
                  final pRadius = burstProgress * 25.0; 
                  final px = 18.0 + cos(pAngle) * pRadius;
                  final py = 18.0 + sin(pAngle) * pRadius;

                  return Positioned(
                    left: px - 2, 
                    top: py - 2,
                    child: Opacity(
                      opacity: (1.0 - burstProgress).clamp(0.0, 1.0),
                      child: Container(
                        width: 4,
                        height: 4,
                        decoration: BoxDecoration(
                          color: dotColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  );
                }));
              }

              return Stack(children: stackChildren);
            },
          ),
        ),
        _buildText(),
      ],
    );
  }
}
