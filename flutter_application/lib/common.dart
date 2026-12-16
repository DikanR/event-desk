import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:timezone/timezone.dart' as tz;

import 'api.dart';

const types = ['conference', 'seminar', 'workshop'];

/// Adds safe bottom inset breathing room to scrollable pages instead of
/// clipping content behind the system navigation bar with `SafeArea`.
class BottomPadding extends StatelessWidget {
  const BottomPadding({super.key, this.minimum = 16});

  final double minimum;

  static double of(BuildContext context, {double minimum = 16}) {
    final double viewPadding = MediaQuery.viewPaddingOf(context).bottom;
    return viewPadding > minimum ? viewPadding : minimum;
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(height: of(context, minimum: minimum));
  }
}

/// Guards nullable/backend strings so `"null"` or blank values never show raw.
extension StringX on String? {
  bool get isUsable {
    final trimmed = this?.trim();
    return trimmed != null &&
        trimmed.isNotEmpty &&
        trimmed.toLowerCase() != 'null';
  }

  String orPlaceholder([String placeholder = '-']) {
    if (!isUsable) return placeholder;
    return this!.trim();
  }
}

/// Converts any dynamic JSON field into a safe display string.
String displayText(dynamic value, [String placeholder = '-']) {
  if (value == null) return placeholder;
  return value.toString().orPlaceholder(placeholder);
}

String? usableValue(dynamic value) {
  if (value == null) return null;
  final text = value.toString();
  return text.isUsable ? text.trim() : null;
}

/// Formats numbers consistently for counts, metrics, and currency.
extension NumX on num {
  String humanizedCount({int? decimalDigits}) {
    return NumberFormat.decimalPatternDigits(
      decimalDigits: decimalDigits,
    ).format(this);
  }

  String humanizedCurrency(String code) {
    return NumberFormat.simpleCurrency(name: code).format(this);
  }

  String humanizedCompact() {
    return NumberFormat.compact().format(this);
  }
}

String _safeDateFormat(String pattern, DateTime date, [String? languageCode]) {
  if (languageCode != null && languageCode.isNotEmpty) {
    try {
      return DateFormat(pattern, languageCode).format(date);
    } catch (_) {
      // Fall back to default locale if tests run without initializeDateFormatting.
    }
  }
  return DateFormat(pattern).format(date);
}

/// Formats dates cleanly across list, detail, and relative contexts.
extension DateTimeX on DateTime? {
  // 24 July 2016, 14:44
  String formattedDateTime([String? languageCode]) {
    if (this == null) return 'N/A';
    return _safeDateFormat('d MMMM yyyy, HH:mm', this!, languageCode);
  }

  // 24 Jul 2016
  String formattedDate([String? languageCode]) {
    if (this == null) return 'N/A';
    return _safeDateFormat('d MMM yyyy', this!, languageCode);
  }

  // Friday, 24 July
  String formattedWeekdayDate([String? languageCode]) {
    if (this == null) return 'N/A';
    return _safeDateFormat('EEEE, d MMMM', this!, languageCode);
  }

  // 14:44
  String get formattedTime {
    if (this == null) return 'N/A';
    return DateFormat('HH:mm').format(this!);
  }

  // Today · Yesterday · 24 Jul 2016
  String formattedDayOrDate([String? languageCode]) {
    if (this == null) return 'N/A';
    if (isToday) return 'Today';
    if (isYesterday) return 'Yesterday';
    return formattedDate(languageCode);
  }

  // 2016-07-24, for requests only
  String get formattedForBackend {
    if (this == null) return '';
    return DateFormat('yyyy-MM-dd').format(this!);
  }

  bool get isToday {
    if (this == null) return false;
    final DateTime now = DateTime.now();
    return this!.year == now.year &&
        this!.month == now.month &&
        this!.day == now.day;
  }

  bool get isYesterday {
    if (this == null) return false;
    final DateTime yesterday = DateTime.now().subtract(
      const Duration(days: 1),
    );
    return this!.year == yesterday.year &&
        this!.month == yesterday.month &&
        this!.day == yesterday.day;
  }
}

String titleCase(String s) =>
    s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

String dateLabel(dynamic value, dynamic zone) {
  final raw = usableValue(value);
  if (raw == null) return 'Unscheduled';
  final parsed = DateTime.tryParse(raw);
  if (parsed == null) return 'Unscheduled';
  final zoneName = usableValue(zone) ?? 'UTC';
  tz.Location location;
  try {
    location = tz.getLocation(zoneName);
  } catch (_) {
    location = tz.UTC;
  }
  final date = tz.TZDateTime.from(parsed, location);
  return DateFormat('EEE, d MMM yyyy · HH:mm').format(date);
}

Future<T?> open<T>(BuildContext context, Widget page) {
  FocusManager.instance.primaryFocus?.unfocus();
  return Navigator.push<T>(context, MaterialPageRoute(builder: (_) => page));
}

void notice(BuildContext context, Object error) {
  HapticFeedback.mediumImpact();
  final message = displayText(error, 'Something went wrong.');
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Visual tokens for Event Desk's three event categories.
class EventTypeStyle {
  final Color accent;
  final Color surfaceTint;
  final IconData icon;
  final String label;

  const EventTypeStyle({
    required this.accent,
    required this.surfaceTint,
    required this.icon,
    required this.label,
  });

  static EventTypeStyle of(String? rawType) {
    final normalized = usableValue(rawType)?.toLowerCase() ?? 'event';
    return switch (normalized) {
      'workshop' => const EventTypeStyle(
        accent: Color(0xff1e6b54),
        surfaceTint: Color(0xffe7f3ee),
        icon: Icons.handyman_outlined,
        label: 'Workshop',
      ),
      'seminar' => const EventTypeStyle(
        accent: Color(0xff8c4f19),
        surfaceTint: Color(0xfffaf0e4),
        icon: Icons.co_present_outlined,
        label: 'Seminar',
      ),
      'conference' => const EventTypeStyle(
        accent: Color(0xff334b8c),
        surfaceTint: Color(0xffeaedf8),
        icon: Icons.groups_outlined,
        label: 'Conference',
      ),
      _ => EventTypeStyle(
        accent: const Color(0xff27594c),
        surfaceTint: const Color(0xffeaf2ef),
        icon: Icons.event_outlined,
        label: titleCase(normalized),
      ),
    };
  }
}

class EventTypeBadge extends StatelessWidget {
  final String? type;
  const EventTypeBadge(this.type, {super.key});

  @override
  Widget build(BuildContext context) {
    final style = EventTypeStyle.of(type);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: style.surfaceTint,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(style.icon, size: 14, color: style.accent),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              style.label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: style.accent,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class StatusPill extends StatelessWidget {
  final String label;
  final Color background;
  final Color foreground;
  final IconData? icon;

  const StatusPill({
    super.key,
    required this.label,
    required this.background,
    required this.foreground,
    this.icon,
  });

  factory StatusPill.forAvailability(
    BuildContext context,
    String? availabilityKey,
    String label,
  ) {
    final colors = Theme.of(context).colorScheme;
    return switch (availabilityKey) {
      'open' => StatusPill(
        label: label,
        background: const Color(0xffe4f3ec),
        foreground: const Color(0xff145943),
        icon: Icons.event_available_outlined,
      ),
      'full' => StatusPill(
        label: label,
        background: colors.errorContainer,
        foreground: colors.onErrorContainer,
        icon: Icons.event_busy_outlined,
      ),
      'closed' => StatusPill(
        label: label,
        background: colors.surfaceContainerHighest,
        foreground: colors.onSurfaceVariant,
        icon: Icons.lock_clock_outlined,
      ),
      _ => StatusPill(
        label: label,
        background: colors.secondaryContainer,
        foreground: colors.onSecondaryContainer,
        icon: Icons.edit_note_outlined,
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: foreground),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: foreground,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  final String title;
  final String? trailing;

  const SectionHeader(this.title, {this.trailing, super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      header: true,
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (trailing != null)
            Text(
              trailing!,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
        ],
      ),
    );
  }
}

class InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color? iconColor;
  final bool tabular;

  const InfoRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.iconColor,
    this.tabular = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 18, color: iconColor ?? colors.primary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w500,
                  fontFeatures: tabular
                      ? const [FontFeature.tabularFigures()]
                      : null,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class InlineMessageBanner extends StatelessWidget {
  final String message;
  final IconData icon;
  final bool isError;

  const InlineMessageBanner({
    super.key,
    required this.message,
    this.icon = Icons.error_outline,
    this.isError = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final bg = isError ? colors.errorContainer : colors.secondaryContainer;
    final fg = isError ? colors.onErrorContainer : colors.onSecondaryContainer;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: fg),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodyMedium?.copyWith(color: fg),
            ),
          ),
        ],
      ),
    );
  }
}

enum CheckInWindowState { notOpenYet, open, closed, unknown }

/// Evaluates whether an event's check-in window is not open yet, open, or closed.
CheckInWindowState checkInWindowState(Json event, {DateTime? now}) {
  final opensRaw = event['check_in_opens_at'];
  final closesRaw = event['check_in_closes_at'];
  final opensAt = opensRaw is String
      ? DateTime.tryParse(opensRaw)?.toUtc()
      : null;
  final closesAt = closesRaw is String
      ? DateTime.tryParse(closesRaw)?.toUtc()
      : null;
  if (opensAt == null && closesAt == null) return CheckInWindowState.unknown;

  final current = (now ?? DateTime.now()).toUtc();
  if (opensAt != null && current.isBefore(opensAt)) {
    return CheckInWindowState.notOpenYet;
  }
  if (closesAt != null && !current.isBefore(closesAt)) {
    return CheckInWindowState.closed;
  }
  return CheckInWindowState.open;
}

String checkInWindowDetails(Json event, CheckInWindowState state) {
  final zone = usableValue(event['timezone']) ?? 'UTC';
  return switch (state) {
    CheckInWindowState.notOpenYet => [
      'Check-in window closed: this event has not opened for check-in yet.',
      if (usableValue(event['check_in_opens_at']) != null)
        'Check-in opens: ${dateLabel(event['check_in_opens_at'], zone)} ($zone)',
      if (usableValue(event['starts_at']) != null)
        'Event starts: ${dateLabel(event['starts_at'], zone)} ($zone)',
    ].join('\n\n'),
    CheckInWindowState.closed => [
      'This event\'s check-in window has already closed.',
      if (usableValue(event['check_in_closes_at']) != null)
        'Check-in closed: ${dateLabel(event['check_in_closes_at'], zone)} ($zone)',
    ].join('\n\n'),
    _ => 'Check-in is unavailable outside the scheduled check-in window.',
  };
}

class Retry extends StatelessWidget {
  final Object error;
  final VoidCallback retry;
  const Retry(this.error, this.retry, {super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: CircleAvatar(
              radius: 26,
              backgroundColor: colors.errorContainer.withValues(alpha: 0.7),
              foregroundColor: colors.onErrorContainer,
              child: const Icon(Icons.cloud_off_outlined),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            displayText(error, 'Something went wrong.'),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          FilledButton.tonalIcon(
            onPressed: retry,
            icon: const Icon(Icons.refresh),
            label: const Text('Try again'),
          ),
        ],
      ),
    );
  }
}

class EmptyStateCard extends StatelessWidget {
  final IconData icon;
  final String message;
  final Widget? action;

  const EmptyStateCard({
    super.key,
    required this.icon,
    required this.message,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(
              child: CircleAvatar(
                radius: 28,
                backgroundColor: colors.surfaceContainerHighest,
                foregroundColor: colors.onSurfaceVariant,
                child: Icon(icon, size: 28),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            if (action != null) ...[
              const SizedBox(height: 14),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

class PagedList extends StatefulWidget {
  final Future<Json> Function(int) fetch;
  final Widget Function(Json) row;
  final Widget empty;
  final ScrollController? scrollController;
  final bool dismissKeyboardOnDrag;

  const PagedList({
    super.key,
    required this.fetch,
    required this.row,
    required this.empty,
    this.scrollController,
    this.dismissKeyboardOnDrag = false,
  });

  @override
  State<PagedList> createState() => _PagedListState();
}

class _PagedListState extends State<PagedList> {
  int page = 1;
  late Future<Json> response = widget.fetch(page);
  ScrollController? _ownedController;

  ScrollController _resolveController(BuildContext context) {
    if (widget.scrollController != null) return widget.scrollController!;
    final primary = PrimaryScrollController.maybeOf(context);
    if (primary != null) return primary;
    return _ownedController ??= ScrollController();
  }

  @override
  void dispose() {
    _ownedController?.dispose();
    super.dispose();
  }

  void load(int n) => setState(() {
    page = n;
    response = widget.fetch(n);
  });

  @override
  Widget build(BuildContext context) {
    final controller = _resolveController(context);
    final keyboardBehavior = widget.dismissKeyboardOnDrag
        ? ScrollViewKeyboardDismissBehavior.onDrag
        : ScrollViewKeyboardDismissBehavior.manual;

    return FutureBuilder<Json>(
      future: response,
      builder: (context, s) {
        if (s.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (s.hasError) return Center(child: Retry(s.error!, () => load(page)));
        final data = s.requireData;
        final rows = (data['data'] as List?) ?? const [];
        final lastPage = (data['last_page'] as num?)?.toInt() ?? 1;

        return RefreshIndicator(
          onRefresh: () async {
            load(1);
            try {
              await response;
            } catch (_) {}
          },
          child: Scrollbar(
            controller: controller,
            child: ListView(
              controller: controller,
              keyboardDismissBehavior: keyboardBehavior,
              padding: EdgeInsets.fromLTRB(
                16,
                8,
                16,
                BottomPadding.of(context, minimum: 24),
              ),
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                if (rows.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: widget.empty,
                  ),
                for (int i = 0; i < rows.length; i++) ...[
                  if (i > 0) const SizedBox(height: 10),
                  widget.row(rows[i] as Json),
                ],
                if (lastPage > 1) ...[
                  const SizedBox(height: 16),
                  Center(
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        child: Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 4,
                          children: [
                            IconButton(
                              tooltip: 'Previous page',
                              onPressed: page > 1
                                  ? () {
                                      HapticFeedback.selectionClick();
                                      load(page - 1);
                                    }
                                  : null,
                              icon: const Icon(Icons.chevron_left),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              child: Text(
                                'Page $page of $lastPage',
                                style: Theme.of(context).textTheme.labelLarge
                                    ?.copyWith(
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Next page',
                              onPressed: page < lastPage
                                  ? () {
                                      HapticFeedback.selectionClick();
                                      load(page + 1);
                                    }
                                  : null,
                              icon: const Icon(Icons.chevron_right),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class EventTile extends StatelessWidget {
  final Json event;
  final String status;
  final VoidCallback onTap;

  const EventTile(this.event, this.status, this.onTap, {super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final rawType = usableValue(event['type']);
    final style = EventTypeStyle.of(rawType);
    final title = displayText(event['title'], 'Untitled draft');
    final venue = displayText(event['venue'], 'Venue pending');
    final startsLabel = dateLabel(event['starts_at'], event['timezone']);
    final availabilityKey = usableValue(event['availability']);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 5, color: style.accent),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(child: EventTypeBadge(rawType)),
                          const SizedBox(width: 8),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 20,
                            color: colors.onSurfaceVariant,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        title,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Icon(
                              Icons.schedule_outlined,
                              size: 16,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              startsLabel,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Icon(
                              Icons.location_on_outlined,
                              size: 16,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              venue,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      StatusPill.forAvailability(
                        context,
                        availabilityKey,
                        status,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String availability(Json e) {
  final rawSeats = e['remaining_seats'];
  final String seatsLabel = rawSeats is num
      ? rawSeats.humanizedCount()
      : displayText(rawSeats, '0');
  return switch (e['availability']) {
    'open' => rawSeats == 1
        ? '$seatsLabel seat available'
        : '$seatsLabel seats available',
    'closed' => 'Registration closed',
    'full' => 'Full',
    _ => 'Draft',
  };
}
