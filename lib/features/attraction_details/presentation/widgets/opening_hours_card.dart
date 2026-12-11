import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:waylora/features/attraction_details/data/models/opening_hours.dart';
import 'package:waylora/features/attraction_details/presentation/controllers/attraction_details_controller.dart';
import 'package:waylora/features/attractions/core/theme/attractions_colors.dart';
import 'package:waylora/features/attractions/core/theme/attractions_text_styles.dart';

/// Live open/closed status plus the weekly schedule.
class OpeningHoursCard extends StatelessWidget {
  const OpeningHoursCard({
    super.key,
    required this.status,
    required this.hours,
    required this.rawHours,
    required this.now,
    required this.onRetry,
  });

  final PlaceDetailsStatus status;

  /// Parsed schedule; `null` when hours are missing or not machine-readable.
  final OpeningHours? hours;

  /// The hours exactly as published, shown when they could not be parsed.
  final String? rawHours;
  final DateTime now;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final parsed = hours;
    final child = switch (status) {
      PlaceDetailsStatus.loading => const _LoadingContent(),
      PlaceDetailsStatus.error => _MessageContent(
        icon: Icons.cloud_off_rounded,
        message: 'details_hours_load_error'.tr,
        action: TextButton(onPressed: onRetry, child: Text('details_retry'.tr)),
      ),
      PlaceDetailsStatus.unavailable => _MessageContent(
        icon: Icons.schedule_rounded,
        message: 'details_hours_unavailable'.tr,
      ),
      PlaceDetailsStatus.loaded when parsed != null => _ScheduleContent(
        hours: parsed,
        now: now,
      ),
      PlaceDetailsStatus.loaded => _RawContent(text: rawHours ?? ''),
    };

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AttractionsColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AttractionsColors.outlineVariant),
      ),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        alignment: AlignmentDirectional.topStart,
        child: child,
      ),
    );
  }
}

class _ScheduleContent extends StatefulWidget {
  const _ScheduleContent({required this.hours, required this.now});

  final OpeningHours hours;
  final DateTime now;

  @override
  State<_ScheduleContent> createState() => _ScheduleContentState();
}

class _ScheduleContentState extends State<_ScheduleContent> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final summary = _StatusSummary.of(context, widget.hours, widget.now);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          expanded: _expanded,
          hint: _expanded ? 'details_hours_hide_weekly'.tr : 'details_hours_show_weekly'.tr,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 8, 14),
              child: Row(
                children: [
                  _StatusDot(color: summary.color),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          summary.title,
                          style: AttractionsTextStyles.titleSm.copyWith(
                            color: summary.color,
                          ),
                        ),
                        if (summary.subtitle case final subtitle?) ...[
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            style: AttractionsTextStyles.bodyMd.copyWith(
                              color: AttractionsColors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  AnimatedRotation(
                    turns: _expanded ? 0.5 : 0,
                    duration: const Duration(milliseconds: 220),
                    child: const Padding(
                      padding: EdgeInsets.all(8),
                      child: Icon(
                        Icons.expand_more_rounded,
                        color: AttractionsColors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_expanded) ...[
          const Divider(
            height: 1,
            indent: 16,
            endIndent: 16,
            color: AttractionsColors.outlineVariant,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
            child: Column(
              children: [
                for (var day = DateTime.monday; day <= DateTime.sunday; day++)
                  _DayRow(
                    weekday: day,
                    ranges: widget.hours.rangesOn(day),
                    isToday: day == widget.now.weekday,
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Headline + detail line for the current moment.
class _StatusSummary {
  const _StatusSummary(this.title, this.subtitle, this.color);

  factory _StatusSummary.of(
      BuildContext context,
      OpeningHours hours,
      DateTime now,
      ) {
    final status = hours.statusAt(now);
    final next = status.nextChange;

    if (status.isOpen) {
      if (next == null) {
        return _StatusSummary(
          'details_open_24_hours'.tr,
          null,
          AttractionsColors.success,
        );
      }
      final closingSoon = next.difference(now) <= _closingSoon;
      return _StatusSummary(
        closingSoon ? 'details_closes_soon'.tr : 'details_open_now'.tr,
        'details_closes_at'.trParams({'time': _formatTime(context, next)}),
        closingSoon ? AttractionsColors.warning : AttractionsColors.success,
      );
    }

    return _StatusSummary(
      'details_closed'.tr,
      next == null
          ? 'details_no_upcoming_hours'.tr
          : _opensLabel(context, now, next),
      AttractionsColors.error,
    );
  }

  /// Within this window before closing, warn instead of just "Open now".
  static const Duration _closingSoon = Duration(hours: 1);

  final String title;
  final String? subtitle;
  final Color color;

  static String _opensLabel(BuildContext context, DateTime now, DateTime at) {
    final time = _formatTime(context, at);
    final today = DateTime(now.year, now.month, now.day);
    final days = DateTime(at.year, at.month, at.day).difference(today).inDays;

    return switch (days) {
      0 => 'details_opens_at'.trParams({'time': time}),
      1 => 'details_opens_tomorrow_at'.trParams({'time': time}),
      _ => 'details_opens_day_at'.trParams({
        'day': _weekdayName(at.weekday),
        'time': time,
      }),
    };
  }
}

class _DayRow extends StatelessWidget {
  const _DayRow({
    required this.weekday,
    required this.ranges,
    required this.isToday,
  });

  final int weekday;
  final List<TimeRange> ranges;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final closed = ranges.isEmpty;
    final allDay =
        ranges.length == 1 &&
            ranges.first.startMinute == 0 &&
            ranges.first.endMinute >= TimeRange.minutesPerDay;

    final hoursText = closed
        ? 'details_closed'.tr
        : allDay
        ? 'details_open_24_hours'.tr
        : ranges.map((r) => _formatRange(context, r)).join('\n');

    final weight = isToday ? FontWeight.w700 : FontWeight.w400;
    final dayName = _weekdayName(weekday);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: isToday ? AttractionsColors.primaryContainer : null,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              isToday ? '$dayName · ${'details_today'.tr}' : dayName,
              style: AttractionsTextStyles.bodyMd.copyWith(
                fontWeight: weight,
                color: AttractionsColors.onSurface,
              ),
            ),
          ),
          Text(
            hoursText,
            textAlign: TextAlign.end,
            style: AttractionsTextStyles.bodyMd.copyWith(
              fontWeight: weight,
              color: closed
                  ? AttractionsColors.error
                  : AttractionsColors.onSurface,
            ),
          ),
        ],
      ),
    );
  }

  static String _formatRange(BuildContext context, TimeRange range) {
    String clock(int minute) {
      final wrapped = minute % TimeRange.minutesPerDay;
      return _formatClock(
        context,
        TimeOfDay(hour: wrapped ~/ 60, minute: wrapped % 60),
      );
    }

    return '${clock(range.startMinute)} – ${clock(range.endMinute)}';
  }
}

/// Hours that exist but use syntax we do not model: show them verbatim.
class _RawContent extends StatelessWidget {
  const _RawContent({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.schedule_rounded,
            size: 20,
            color: AttractionsColors.primary,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'details_as_published'.tr,
                  style: AttractionsTextStyles.labelMd.copyWith(
                    color: AttractionsColors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                Text(text, style: AttractionsTextStyles.bodyMd),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageContent extends StatelessWidget {
  const _MessageContent({
    required this.icon,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        16,
        12,
        action == null ? 16 : 8,
        12,
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AttractionsColors.onSurfaceVariant),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: AttractionsTextStyles.bodyMd.copyWith(
                color: AttractionsColors.onSurfaceVariant,
              ),
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}

/// Skeleton of the status line while hours load.
class _LoadingContent extends StatelessWidget {
  const _LoadingContent();

  @override
  Widget build(BuildContext context) {
    Widget bar(double width, double height) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: AttractionsColors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(6),
      ),
    );

    return Semantics(
      label: 'details_loading_hours'.tr,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            const _StatusDot(color: AttractionsColors.surfaceContainerHigh),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [bar(96, 14), const SizedBox(height: 8), bar(150, 12)],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusDot extends StatelessWidget {
  const _StatusDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

String _formatTime(BuildContext context, DateTime time) =>
    _formatClock(context, TimeOfDay.fromDateTime(time));

String _formatClock(BuildContext context, TimeOfDay time) =>
    MaterialLocalizations.of(context).formatTimeOfDay(
      time,
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );

String _weekdayName(int weekday) => const [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
][weekday - 1].tr;
