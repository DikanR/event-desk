import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api.dart';
import 'common.dart';
import 'draft.dart';
import 'entry.dart';

class Manage extends StatefulWidget {
  final AttendanceApi api;
  final ScrollController? scrollController;

  const Manage(this.api, {this.scrollController, super.key});

  @override
  State<Manage> createState() => _ManageState();
}

class _ManageState extends State<Manage> {
  int revision = 0;

  Future<void> visit(Widget page) async {
    await open(context, page);
    if (mounted) setState(() => revision++);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                Text(
                  'Your events & drafts',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                FilledButton.icon(
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    visit(DraftEditor(widget.api));
                  },
                  icon: const Icon(Icons.add),
                  label: const Text('New draft'),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: PagedList(
            key: ValueKey(revision),
            scrollController: widget.scrollController,
            fetch: (p) =>
                widget.api.call('organizer/events', query: {'page': '$p'}),
            row: (e) {
              final count = (e['registrations_count'] as num?) ?? 0;
              return EventTile(
                e,
                '${availability(e)} · ${count.humanizedCount()} registered',
                () => visit(Desk(widget.api, e)),
              );
            },
            empty: const EmptyStateCard(
              icon: Icons.event_note_outlined,
              message: 'Create your first event draft.',
            ),
          ),
        ),
      ],
    );
  }
}

class Desk extends StatefulWidget {
  final AttendanceApi api;
  final Json event;
  const Desk(this.api, this.event, {super.key});
  @override
  State<Desk> createState() => _DeskState();
}

class _DeskState extends State<Desk> {
  late Json event = widget.event;
  String get path => 'organizer/events/${event['id']}';
  bool get isDraft => event['published_at'] == null;
  late Future<Json> summary = widget.api.call('$path/summary');
  int revision = 0;
  String search = '';
  Timer? timer;
  bool publishing = false;
  final lookup = FocusNode();
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _draftScrollController = ScrollController();
  final ScrollController _headerScrollController = ScrollController();
  final ScrollController _rosterScrollController = ScrollController();

  @override
  void dispose() {
    lookup.dispose();
    _searchController.dispose();
    _draftScrollController.dispose();
    _headerScrollController.dispose();
    _rosterScrollController.dispose();
    timer?.cancel();
    super.dispose();
  }

  void refresh() => setState(() {
    summary = widget.api.call('$path/summary');
    revision++;
  });

  Future<void> edit() async {
    if (await open<bool>(context, DraftEditor(widget.api, event: event)) !=
        true) {
      return;
    }
    try {
      final data = await widget.api.call(path);
      if (mounted) setState(() => event = data);
    } catch (e) {
      if (mounted) notice(context, e);
    }
  }

  Future<void> publish() async {
    FocusManager.instance.primaryFocus?.unfocus();
    HapticFeedback.selectionClick();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('Publish event?'),
        content: const Text(
          'Once published, event details cannot be edited and registration opens according to your schedule.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Publish'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => publishing = true);
    try {
      final data = await widget.api.call('$path/publish', method: 'POST');
      HapticFeedback.lightImpact();
      if (mounted) setState(() => event = data);
    } catch (e) {
      if (mounted) notice(context, e);
    } finally {
      if (mounted) setState(() => publishing = false);
    }
  }

  Future<void> admit(Json? booking) async {
    FocusManager.instance.primaryFocus?.unfocus();
    HapticFeedback.selectionClick();
    final windowState = checkInWindowState(event);
    if (windowState == CheckInWindowState.notOpenYet ||
        windowState == CheckInWindowState.closed) {
      final proceed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          scrollable: true,
          title: Text(
            windowState == CheckInWindowState.notOpenYet
                ? 'Check-in has not started'
                : 'Check-in window closed',
          ),
          content: Text(
            '${checkInWindowDetails(event, windowState)}\n\nServer time determines final admission.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Continue anyway'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      if (proceed != true || !mounted) return;
    }
    if (booking != null) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          scrollable: true,
          title: const Text('Admit this attendee?'),
          content: Text(
            '${displayText(booking['name'], 'Attendee')}\n'
            '${displayText(booking['masked_email'], 'Email unavailable')}\n'
            '${displayText(booking['booking_reference'])}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Confirm check-in'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    final manual = await open<bool>(
      context,
      Admission(widget.api, event, booking: booking),
    );
    if (mounted) {
      refresh();
      if (manual == true) lookup.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final title = displayText(event['title'], 'Event desk');
    final primaryController = isDraft
        ? _draftScrollController
        : _rosterScrollController;

    return PrimaryScrollController(
      controller: primaryController,
      child: Title(
        title: '$title · Event Desk',
        color: colors.primary,
        child: Scaffold(
          appBar: AppBar(
            title: Text(title),
            actions: [
              if (!isDraft)
                IconButton(
                  tooltip: 'Refresh attendance',
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    refresh();
                  },
                  icon: const Icon(Icons.refresh),
                ),
            ],
          ),
          body: isDraft
              ? Scrollbar(
                  controller: _draftScrollController,
                  child: SingleChildScrollView(
                    controller: _draftScrollController,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    StatusPill.forAvailability(
                                      context,
                                      'draft',
                                      'Draft',
                                    ),
                                    EventTypeBadge(usableValue(event['type'])),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'Draft · ${titleCase(usableValue(event['type']) ?? 'Type pending')}',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  displayText(
                                    event['description'],
                                    'Description pending',
                                  ),
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: colors.onSurfaceVariant,
                                    height: 1.45,
                                  ),
                                ),
                                const Divider(height: 22),
                                InfoRow(
                                  icon: Icons.location_on_outlined,
                                  label: 'Venue',
                                  value: displayText(
                                    event['venue'],
                                    'Venue pending',
                                  ),
                                ),
                                const SizedBox(height: 12),
                                InfoRow(
                                  icon: Icons.public_outlined,
                                  label: 'Time zone',
                                  value: displayText(
                                    event['timezone'],
                                    'Time zone pending',
                                  ),
                                ),
                                const SizedBox(height: 12),
                                InfoRow(
                                  icon: Icons.people_outline,
                                  label: 'Capacity',
                                  value: event['capacity'] is num
                                      ? 'Capacity: ${(event['capacity'] as num).humanizedCount()}'
                                      : 'Capacity: pending',
                                  tabular: true,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SectionHeader(
                                  'Schedule & check-in window',
                                ),
                                const SizedBox(height: 10),
                                for (
                                  int i = 0;
                                  i < schedule.entries.length;
                                  i++
                                ) ...[
                                  if (i > 0) const Divider(height: 1),
                                  ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: Icon(
                                      Icons.schedule_outlined,
                                      color: colors.primary,
                                    ),
                                    title: Text(
                                      schedule.entries.elementAt(i).value,
                                    ),
                                    subtitle: Text(
                                      dateLabel(
                                        event[schedule.entries.elementAt(i).key],
                                        event['timezone'],
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : Column(
                  children: [
                    Flexible(
                      flex: 2,
                      fit: FlexFit.loose,
                      child: Scrollbar(
                        controller: _headerScrollController,
                        child: SingleChildScrollView(
                          controller: _headerScrollController,
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              FutureBuilder<Json>(
                                future: summary,
                                builder: (c, s) {
                                  if (s.hasError) {
                                    return Card(
                                      child: Padding(
                                        padding: const EdgeInsets.all(12),
                                        child: Retry(s.error!, refresh),
                                      ),
                                    );
                                  }
                                  if (!s.hasData) {
                                    return const Card(
                                      child: Padding(
                                        padding: EdgeInsets.all(16),
                                        child: LinearProgressIndicator(),
                                      ),
                                    );
                                  }
                                  return _AttendanceSummaryCard(
                                    summary: s.requireData,
                                  );
                                },
                              ),
                              const SizedBox(height: 12),
                              FilledButton.icon(
                                onPressed: () => admit(null),
                                icon: const Icon(Icons.qr_code_scanner),
                                label: const Text('Scan a pass'),
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: _searchController,
                                focusNode: lookup,
                                textInputAction: TextInputAction.search,
                                autocorrect: false,
                                decoration: InputDecoration(
                                  labelText: 'Name or booking reference',
                                  prefixIcon: const Icon(Icons.search),
                                  suffixIcon: _searchController.text.isEmpty
                                      ? null
                                      : IconButton(
                                          tooltip: 'Clear search',
                                          icon: const Icon(Icons.close),
                                          onPressed: () {
                                            HapticFeedback.selectionClick();
                                            timer?.cancel();
                                            _searchController.clear();
                                            setState(() => search = '');
                                          },
                                        ),
                                ),
                                onChanged: (v) {
                                  setState(() {});
                                  timer?.cancel();
                                  timer = Timer(
                                    const Duration(milliseconds: 300),
                                    () => setState(() => search = v.trim()),
                                  );
                                },
                                onSubmitted: (v) {
                                  timer?.cancel();
                                  setState(() => search = v.trim());
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: PagedList(
                        key: ValueKey((search, revision)),
                        scrollController: _rosterScrollController,
                        dismissKeyboardOnDrag: true,
                        fetch: (p) => widget.api.call(
                          '$path/roster',
                          query: {
                            'page': '$p',
                            if (search.isNotEmpty) 'search': search,
                          },
                        ),
                        row: (b) => _RosterTile(
                          booking: b,
                          timezone: event['timezone'],
                          onTap: () => admit(b),
                        ),
                        empty: const EmptyStateCard(
                          icon: Icons.person_search_outlined,
                          message: 'No matching registrations.',
                        ),
                      ),
                    ),
                  ],
                ),
          bottomNavigationBar: isDraft
              ? Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border(
                      top: BorderSide(
                        color: colors.outlineVariant.withValues(alpha: 0.65),
                      ),
                    ),
                  ),
                  padding: EdgeInsets.fromLTRB(
                    16,
                    12,
                    16,
                    BottomPadding.of(context, minimum: 14),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      OutlinedButton.icon(
                        onPressed: publishing ? null : edit,
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Edit draft'),
                      ),
                      const SizedBox(height: 8),
                      FilledButton.icon(
                        onPressed: publishing ? null : publish,
                        icon: const Icon(Icons.publish_outlined),
                        label: Text(
                          publishing ? 'Publishing…' : 'Publish event',
                        ),
                      ),
                    ],
                  ),
                )
              : null,
        ),
      ),
    );
  }
}

class _AttendanceSummaryCard extends StatelessWidget {
  final Json summary;
  const _AttendanceSummaryCard({required this.summary});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final registered = (summary['registered'] as num?) ?? 0;
    final checkedIn = (summary['checked_in'] as num?) ?? 0;
    final yetToArrive = (summary['yet_to_arrive'] as num?) ?? 0;
    final turnout = summary['turnout'] as num?;
    final turnoutPct = turnout == null ? null : (100 * turnout).round();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final largeText = MediaQuery.textScalerOf(context).scale(14) >= 21;
            final compact = largeText || constraints.maxWidth < 280;
            final metricCells = [
              _MetricCell(
                label: 'Registered',
                value: registered.humanizedCount(),
                color: colors.onSurface,
              ),
              _MetricCell(
                label: 'Checked in',
                value: checkedIn.humanizedCount(),
                color: colors.primary,
              ),
              _MetricCell(
                label: 'Yet to arrive',
                value: yetToArrive.humanizedCount(),
                color: colors.onSurfaceVariant,
              ),
            ];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (compact)
                  Wrap(
                    spacing: 20,
                    runSpacing: 10,
                    children: metricCells,
                  )
                else
                  Row(
                    children: [
                      for (final cell in metricCells) Expanded(child: cell),
                    ],
                  ),
                const SizedBox(height: 12),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Text(
                      turnoutPct == null
                          ? 'Turnout unavailable'
                          : 'Turnout $turnoutPct%',
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (turnoutPct != null)
                      Text(
                        '${checkedIn.humanizedCount()} / ${registered.humanizedCount()}',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    minHeight: 7,
                    value: turnout == null
                        ? 0
                        : turnout.toDouble().clamp(0.0, 1.0),
                    backgroundColor: colors.surfaceContainerHighest,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _MetricCell extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _MetricCell({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: theme.textTheme.titleLarge?.copyWith(
            color: color,
            fontWeight: FontWeight.w800,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _RosterTile extends StatelessWidget {
  final Json booking;
  final dynamic timezone;
  final VoidCallback onTap;

  const _RosterTile({
    required this.booking,
    required this.timezone,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final name = displayText(booking['name'], 'Attendee');
    final maskedEmail = displayText(
      booking['masked_email'],
      'Email unavailable',
    );
    final bookingRef = displayText(booking['booking_reference']);
    final admittedAt = usableValue(booking['admitted_at']);
    final method = displayText(booking['method'], 'entry');
    final admitted = admittedAt != null;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: CircleAvatar(
                  radius: 20,
                  backgroundColor: admitted
                      ? const Color(0xffe4f3ec)
                      : colors.surfaceContainerHighest,
                  foregroundColor: admitted
                      ? const Color(0xff145943)
                      : colors.onSurfaceVariant,
                  child: Icon(
                    admitted
                        ? Icons.check_circle_outline
                        : Icons.schedule_outlined,
                    size: 20,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      maskedEmail,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      bookingRef,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 8),
                    StatusPill(
                      label: admitted
                          ? '${dateLabel(admittedAt, timezone)} · $method'
                          : 'Awaiting arrival',
                      background: admitted
                          ? const Color(0xffe4f3ec)
                          : colors.surfaceContainerHighest,
                      foreground: admitted
                          ? const Color(0xff145943)
                          : colors.onSurfaceVariant,
                      icon: admitted ? Icons.verified_outlined : null,
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: colors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
