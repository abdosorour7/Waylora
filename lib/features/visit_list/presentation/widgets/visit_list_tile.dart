import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:waylora/features/attractions/core/theme/attractions_colors.dart';
import 'package:waylora/features/attractions/core/theme/attractions_text_styles.dart';
import 'package:waylora/features/visit_list/data/models/visit_list_item.dart';

/// One saved place in My List: swipe to remove, tap the circle to move it
/// between "To visit" and "Visited".
///
/// Toggling is confirmed in place first (the check fills and the card
/// tints), then the row slides out toward its new tab and collapses. Tapping the circle again during the confirmation cancels it.
class VisitListTile extends StatefulWidget {
  const VisitListTile({
    super.key,
    required this.item,
    required this.onTap,
    required this.onVisitedChanged,
    required this.onDismissed,
    this.spacing = 10,
  });

  final VisitListItem item;
  final VoidCallback onTap;

  /// Commits the toggle. Called once, after the exit animation.
  final VoidCallback onVisitedChanged;
  final VoidCallback onDismissed;

  /// Gap below the row; collapses with it so the list closes up smoothly.
  final double spacing;

  @override
  State<VisitListTile> createState() => _VisitListTileState();
}

class _VisitListTileState extends State<VisitListTile>
    with TickerProviderStateMixin {
  /// How long the "done" state stays on screen before the row leaves.
  static const Duration _confirmDelay = Duration(milliseconds: 750);

  late final AnimationController _check = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
  );
  late final AnimationController _exit = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 340),
  );

  /// The state being confirmed, or `null` when idle.
  bool? _pendingVisited;
  Timer? _confirmTimer;
  bool _committed = false;

  bool get _isPending => _pendingVisited != null;
  bool get _displayVisited => _pendingVisited ?? widget.item.visited;

  @override
  void dispose() {
    _confirmTimer?.cancel();
    // Leaving mid-confirmation (tab switch, navigation) still honours the tap.
    if (_isPending && !_committed) {
      _committed = true;
      scheduleMicrotask(widget.onVisitedChanged);
    }
    _check.dispose();
    _exit.dispose();
    super.dispose();
  }

  void _onToggle() {
    if (_committed || _exit.isAnimating) return;

    if (_isPending) {
      HapticFeedback.selectionClick();
      _confirmTimer?.cancel();
      _check.reverse();
      setState(() => _pendingVisited = null);
      return;
    }

    final next = !widget.item.visited;
    next ? HapticFeedback.mediumImpact() : HapticFeedback.lightImpact();
    setState(() => _pendingVisited = next);
    _check.forward(from: 0);
    _confirmTimer = Timer(_confirmDelay, _leave);
  }

  Future<void> _leave() async {
    if (!mounted) return;
    await _exit.forward();
    if (!mounted || _committed) return;
    _committed = true;
    widget.onVisitedChanged();
  }

  @override
  Widget build(BuildContext context) {
    final leaving = CurvedAnimation(parent: _exit, curve: Curves.easeInCubic);
    // Out toward the tab it is moving to: "Visited" is the end segment.
    final dx = (_pendingVisited ?? true) ? 0.35 : -0.35;
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return SizeTransition(
      sizeFactor: ReverseAnimation(
        CurvedAnimation(
          parent: _exit,
          curve: const Interval(0.35, 1, curve: Curves.easeInOutCubic),
        ),
      ),
      alignment: AlignmentDirectional.topCenter,
      child: FadeTransition(
        opacity: ReverseAnimation(leaving),
        child: SlideTransition(
          position: Tween(
            begin: Offset.zero,
            end: Offset(isRtl ? -dx : dx, 0),
          ).animate(leaving),
          child: Padding(
            padding: EdgeInsets.only(bottom: widget.spacing),
            child: Dismissible(
              key: ValueKey('dismiss-${widget.item.id}'),
              direction: _isPending
                  ? DismissDirection.none
                  : DismissDirection.endToStart,
              background: const _RemoveBackground(),
              onDismissed: (_) => widget.onDismissed(),
              child: _buildCard(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCard() {
    final attraction = widget.item.attraction;
    final highlighted = _isPending;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: highlighted
            ? AttractionsColors.primaryContainer
            : AttractionsColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: highlighted
              ? AttractionsColors.primary.withValues(alpha: 0.35)
              : AttractionsColors.outlineVariant,
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: _isPending ? null : widget.onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(10, 10, 4, 10),
            child: Row(
              children: [
                _Thumbnail(
                  imageUrl: attraction.imageUrl,
                  dimmed: widget.item.visited && !_isPending,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        attraction.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AttractionsTextStyles.titleSm,
                      ),
                      const SizedBox(height: 4),
                      _buildCaption(),
                    ],
                  ),
                ),
                _VisitedToggle(
                  isVisited: _displayVisited,
                  check: _check,
                  isConfirming: _isPending,
                  onTap: _onToggle,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCaption() {
    final attraction = widget.item.attraction;

    if (widget.item.visited) {
      return _Caption(
        icon: Icons.event_available_rounded,
        color: AttractionsColors.success,
        text: [
          'list_visited_on'.trParams({
            'date': _formatDate(widget.item.visitedAt),
          }),
          attraction.formattedDistance,
        ].join('  ·  '),
      );
    }
    return _Caption(
      icon: Icons.star_rounded,
      color: AttractionsColors.accent,
      text: [
        attraction.rating.toStringAsFixed(1),
        attraction.subtitleCategory,
        attraction.formattedDistance,
      ].join('  ·  '),
    );
  }

  static const List<String> _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static String _formatDate(DateTime? date) {
    if (date == null) return '';
    return '${date.day} ${_months[date.month - 1].tr}';
  }
}

class _Caption extends StatelessWidget {
  const _Caption({required this.icon, required this.color, required this.text});

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 5),
        Expanded(
          // Shrinks a long rating/type/distance line rather than cutting it off.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              text,
              maxLines: 1,
              style: AttractionsTextStyles.bodySm,
            ),
          ),
        ),
      ],
    );
  }
}

class _Thumbnail extends StatelessWidget {
  const _Thumbnail({required this.imageUrl, required this.dimmed});

  final String imageUrl;
  final bool dimmed;

  static const double _size = 56;

  @override
  Widget build(BuildContext context) {
    const placeholder = ColoredBox(
      color: AttractionsColors.primaryContainer,
      child: Center(
        child: Icon(
          Icons.account_balance_outlined,
          size: 22,
          color: AttractionsColors.primary,
        ),
      ),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox.square(
        dimension: _size,
        child: AnimatedOpacity(
          opacity: dimmed ? 0.6 : 1,
          duration: const Duration(milliseconds: 220),
          child: imageUrl.isEmpty
              ? placeholder
              : CachedNetworkImage(
            imageUrl: imageUrl,
            fit: BoxFit.cover,
            memCacheWidth: (_size * 3).round(),
            placeholder: (_, _) => const ColoredBox(
              color: AttractionsColors.surfaceContainerLow,
            ),
            errorWidget: (_, _, _) => placeholder,
          ),
        ),
      ),
    );
  }
}

/// Circle that fills with a bouncing check; a soft ring pulses out when a
/// place is marked visited.
class _VisitedToggle extends StatelessWidget {
  const _VisitedToggle({
    required this.isVisited,
    required this.check,
    required this.isConfirming,
    required this.onTap,
  });

  final bool isVisited;
  final Animation<double> check;
  final bool isConfirming;
  final VoidCallback onTap;

  static const double _size = 30;

  @override
  Widget build(BuildContext context) {
    final label = isConfirming
        ? 'list_undo'.tr
        : isVisited
        ? 'list_mark_not_visited'.tr
        : 'list_mark_visited'.tr;

    return Semantics(
      button: true,
      checked: isVisited,
      label: label,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        child: InkResponse(
          onTap: onTap,
          radius: 24,
          child: SizedBox.square(
            dimension: 48,
            child: AnimatedBuilder(
              animation: check,
              builder: (context, _) {
                final t = check.value;
                final ring = isVisited && isConfirming ? t : 0.0;
                final bounce = isConfirming
                    ? Curves.elasticOut.transform(t)
                    : 1.0;

                return Stack(
                  alignment: Alignment.center,
                  children: [
                    if (ring > 0 && ring < 1)
                      Container(
                        width: _size + 18 * ring,
                        height: _size + 18 * ring,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AttractionsColors.primary.withValues(
                            alpha: 0.25 * (1 - ring),
                          ),
                        ),
                      ),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOut,
                      width: _size,
                      height: _size,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isVisited
                            ? AttractionsColors.primary
                            : AttractionsColors.surfaceContainerLowest,
                        border: Border.all(
                          color: isVisited
                              ? AttractionsColors.primary
                              : AttractionsColors.outline,
                          width: 2,
                        ),
                      ),
                      child: isVisited
                          ? Transform.scale(
                        scale: 0.6 + 0.4 * bounce,
                        child: const Icon(
                          Icons.check_rounded,
                          size: 18,
                          color: AttractionsColors.onPrimary,
                        ),
                      )
                          : null,
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _RemoveBackground extends StatelessWidget {
  const _RemoveBackground();

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: AlignmentDirectional.centerEnd,
      padding: const EdgeInsetsDirectional.only(end: 20),
      decoration: BoxDecoration(
        color: AttractionsColors.errorContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.delete_outline_rounded,
            size: 20,
            color: AttractionsColors.onErrorContainer,
          ),
          const SizedBox(width: 6),
          Text(
            'list_remove'.tr,
            style: AttractionsTextStyles.labelMd.copyWith(
              color: AttractionsColors.onErrorContainer,
            ),
          ),
        ],
      ),
    );
  }
}
