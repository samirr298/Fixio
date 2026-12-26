import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/app_theme.dart';

class SlideToAccept extends StatefulWidget {
  const SlideToAccept({
    super.key,
    required this.label,
    required this.onAccepted,
    this.activeColor = AppTheme.primary,
    this.accessibleActionLabel = 'Accept without sliding',
  });

  final String label;
  final Future<bool> Function() onAccepted;
  final Color activeColor;
  final String accessibleActionLabel;

  @override
  State<SlideToAccept> createState() => _SlideToAcceptState();
}

class _SlideToAcceptState extends State<SlideToAccept> {
  static const double _handleSize = 52;
  static const double _trackHeight = 60;

  double _dragOffset = 0;
  double _maxDragOffset = 0;
  bool _isProcessing = false;
  bool _hasSucceeded = false;
  bool _hasFailed = false;
  bool _thresholdFeedbackSent = false;

  Future<void> _submit() async {
    if (_isProcessing || _hasSucceeded) return;
    setState(() {
      _isProcessing = true;
      _hasFailed = false;
    });

    try {
      final succeeded = await widget.onAccepted();
      if (!mounted) return;
      setState(() {
        _isProcessing = false;
        _hasSucceeded = succeeded;
        _hasFailed = !succeeded;
        _dragOffset = succeeded ? _maxDragOffset : 0;
      });
      if (succeeded) {
        unawaited(HapticFeedback.heavyImpact());
      }
    } catch (error) {
      debugPrint('SLIDE ACTION ERROR: $error');
      if (!mounted) return;
      setState(() {
        _isProcessing = false;
        _hasFailed = true;
        _dragOffset = 0;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    final animationDuration = reduceMotion
        ? Duration.zero
        : AppTheme.motionFast;
    final successColor = Theme.of(context).colorScheme.tertiary;
    final trackColor = _hasSucceeded
        ? successColor
        : _hasFailed
        ? Theme.of(context).colorScheme.errorContainer
        : widget.activeColor.withValues(alpha: 0.12);
    final foregroundColor = _hasSucceeded
        ? Colors.white
        : _hasFailed
        ? Theme.of(context).colorScheme.onErrorContainer
        : widget.activeColor;
    final label = _hasSucceeded ? 'Accepted' : widget.label;
    final enabled = !_isProcessing && !_hasSucceeded;

    return Column(
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            _maxDragOffset = (constraints.maxWidth - _handleSize - 8)
                .clamp(0.0, double.infinity)
                .toDouble();
            final left = 4 + _dragOffset;

            return Semantics(
              label: widget.label,
              hint: 'Slide to the end of the track to accept.',
              child: GestureDetector(
                key: const ValueKey('slide-to-accept-track'),
                onHorizontalDragStart: enabled
                    ? (_) => _thresholdFeedbackSent = false
                    : null,
                onHorizontalDragUpdate: enabled
                    ? (details) {
                        final previousProgress = _maxDragOffset == 0
                            ? 0.0
                            : _dragOffset / _maxDragOffset;
                        setState(() {
                          _dragOffset =
                              (_dragOffset + (details.primaryDelta ?? 0))
                                  .clamp(0.0, _maxDragOffset)
                                  .toDouble();
                        });
                        final progress = _maxDragOffset == 0
                            ? 0.0
                            : _dragOffset / _maxDragOffset;
                        if (previousProgress < 0.9 &&
                            progress >= 0.9 &&
                            !_thresholdFeedbackSent) {
                          _thresholdFeedbackSent = true;
                          unawaited(HapticFeedback.selectionClick());
                        }
                      }
                    : null,
                onHorizontalDragEnd: enabled
                    ? (_) {
                        final progress = _maxDragOffset == 0
                            ? 0.0
                            : _dragOffset / _maxDragOffset;
                        if (progress >= 0.9) {
                          unawaited(_submit());
                        } else {
                          setState(() => _dragOffset = 0);
                        }
                      }
                    : null,
                child: AnimatedContainer(
                  key: const ValueKey('slide-to-accept-surface'),
                  duration: animationDuration,
                  height: _trackHeight,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: trackColor,
                    borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
                    border: Border.all(
                      color: _hasFailed
                          ? Theme.of(context).colorScheme.error
                          : widget.activeColor.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 60),
                        child: _isProcessing
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: foregroundColor,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                      ),
                      AnimatedPositioned(
                        duration: animationDuration,
                        curve: Curves.easeOut,
                        left: left,
                        child: Container(
                          width: _handleSize,
                          height: _handleSize,
                          decoration: BoxDecoration(
                            color: _hasSucceeded ? successColor : Colors.white,
                            borderRadius: BorderRadius.circular(
                              AppTheme.radiusMedium,
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x1A0F172A),
                                blurRadius: 6,
                                offset: Offset(0, 2),
                              ),
                            ],
                          ),
                          child: _isProcessing
                              ? Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: widget.activeColor,
                                  ),
                                )
                              : Icon(
                                  _hasSucceeded
                                      ? Icons.check_rounded
                                      : Icons.chevron_right_rounded,
                                  color: _hasSucceeded
                                      ? Colors.white
                                      : widget.activeColor,
                                  size: 32,
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
        TextButton.icon(
          onPressed: enabled ? _submit : null,
          icon: Icon(
            _hasSucceeded ? Icons.check_circle_outline : Icons.touch_app,
            size: 18,
          ),
          label: Text(
            _hasSucceeded ? 'Accepted' : widget.accessibleActionLabel,
          ),
        ),
        if (_hasFailed)
          Semantics(
            liveRegion: true,
            child: Text(
              'Could not complete this action. Please try again.',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
      ],
    );
  }
}
