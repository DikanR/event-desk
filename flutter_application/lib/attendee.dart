import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'account.dart';
import 'api.dart';
import 'common.dart';

class Explore extends StatefulWidget {
  final AttendanceApi api;
  final ScrollController? scrollController;

  const Explore(this.api, {this.scrollController, super.key});

  @override
  State<Explore> createState() => _ExploreState();
}

class _ExploreState extends State<Explore> {
  final search = TextEditingController();
  final ScrollController _chipScrollController = ScrollController();
  late final Map<String, GlobalKey> _chipKeys = {
    for (final t in ['', ...types]) t: GlobalKey(),
  };
  Timer? timer;
  String query = '', type = '';
  int revision = 0;
  bool _fadeLeft = false;
  bool _fadeRight = false;

  @override
  void initState() {
    super.initState();
    _chipScrollController.addListener(_updateChipFades);
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateChipFades());
  }

  @override
  void dispose() {
    _chipScrollController.removeListener(_updateChipFades);
    _chipScrollController.dispose();
    timer?.cancel();
    search.dispose();
    super.dispose();
  }

  void _updateChipFades() {
    if (!mounted || !_chipScrollController.hasClients) return;
    final pos = _chipScrollController.position;
    final nextLeft = pos.pixels > 4;
    final nextRight = pos.maxScrollExtent - pos.pixels > 4;
    if (nextLeft != _fadeLeft || nextRight != _fadeRight) {
      setState(() {
        _fadeLeft = nextLeft;
        _fadeRight = nextRight;
      });
    }
  }

  void _selectType(String selectedType) {
    HapticFeedback.selectionClick();
    setState(() => type = selectedType);
    final ctx = _chipKeys[selectedType]?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        alignment: 0.5,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
          child: TextField(
            controller: search,
            textInputAction: TextInputAction.search,
            autocorrect: false,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              labelText: 'Search events by title',
              suffixIcon: search.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        timer?.cancel();
                        search.clear();
                        setState(() => query = '');
                      },
                    ),
            ),
            onChanged: (s) {
              setState(() {});
              timer?.cancel();
              timer = Timer(
                const Duration(milliseconds: 300),
                () => setState(() => query = s.trim()),
              );
            },
            onSubmitted: (s) {
              timer?.cancel();
              setState(() => query = s.trim());
            },
          ),
        ),
        NotificationListener<ScrollMetricsNotification>(
          onNotification: (_) {
            WidgetsBinding.instance.addPostFrameCallback(
              (_) => _updateChipFades(),
            );
            return false;
          },
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (rect) {
              return LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  _fadeLeft ? Colors.transparent : Colors.black,
                  Colors.black,
                  Colors.black,
                  _fadeRight ? Colors.transparent : Colors.black,
                ],
                stops: const [0.0, 0.05, 0.95, 1.0],
              ).createShader(rect);
            },
            child: SingleChildScrollView(
              controller: _chipScrollController,
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  for (final t in ['', ...types])
                    Padding(
                      key: _chipKeys[t],
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(t.isEmpty ? 'All' : titleCase(t)),
                        selected: type == t,
                        onSelected: (_) => _selectType(t),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: PagedList(
            key: ValueKey((type, query, revision)),
            scrollController: widget.scrollController,
            dismissKeyboardOnDrag: true,
            fetch: (page) => widget.api.call(
              'events',
              query: {
                'page': '$page',
                if (type.isNotEmpty) 'type': type,
                if (query.isNotEmpty) 'search': query,
              },
            ),
            row: (e) => EventTile(e, availability(e), () async {
              await open(context, EventPage(widget.api, e['id'] as int));
              if (mounted) setState(() => revision++);
            }),
            empty: EmptyStateCard(
              icon: Icons.event_busy_outlined,
              message: 'No upcoming events found.',
              action: (type.isNotEmpty || query.isNotEmpty)
                  ? FilledButton.tonal(
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        timer?.cancel();
                        search.clear();
                        setState(() {
                          query = '';
                          type = '';
                        });
                      },
                      child: const Text('Show all events'),
                    )
                  : null,
            ),
          ),
        ),
      ],
    );
  }
}

class MyEvents extends StatelessWidget {
  final AttendanceApi api;
  final ScrollController? scrollController;

  const MyEvents(this.api, {this.scrollController, super.key});

  @override
  Widget build(BuildContext context) {
    if (!api.signedIn) {
      final theme = Theme.of(context);
      final colors = theme.colorScheme;
      final controller =
          scrollController ?? PrimaryScrollController.maybeOf(context);
      return Scrollbar(
        controller: controller,
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            controller: controller,
            padding: EdgeInsets.fromLTRB(
              24,
              24,
              24,
              BottomPadding.of(context, minimum: 24),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: (constraints.maxHeight - 48).clamp(
                  0.0,
                  double.infinity,
                ),
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 400),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ExcludeSemantics(
                            child: CircleAvatar(
                              radius: 32,
                              backgroundColor: colors.primaryContainer,
                              foregroundColor: colors.onPrimaryContainer,
                              child: const Icon(
                                Icons.confirmation_number_outlined,
                                size: 32,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Your event passes',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Sign in to open your confirmed reservations and personal QR passes at the entrance.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 20),
                          FilledButton.icon(
                            onPressed: () => open(context, AccountPage(api)),
                            icon: const Icon(Icons.login),
                            label: const Text('Sign in to see your passes'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }
    return PagedList(
      scrollController: scrollController,
      fetch: (p) => api.call('me/registrations', query: {'page': '$p'}),
      row: (b) {
        final ref = displayText(b['booking_reference']);
        return EventTile(
          b['event'] as Json,
          'View pass · $ref',
          () => open(context, PassPage(b, api: api)),
        );
      },
      empty: const EmptyStateCard(
        icon: Icons.confirmation_number_outlined,
        message: 'Your reservations will appear here.',
      ),
    );
  }
}

class PassPage extends StatefulWidget {
  final Json booking;
  final AttendanceApi api;
  const PassPage(this.booking, {required this.api, super.key});
  @override
  State<PassPage> createState() => _PassState();
}

class _PassState extends State<PassPage> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    widget.api.call('me/registrations/${widget.booking['id']}').ignore();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _copyReference(String reference) async {
    await Clipboard.setData(ClipboardData(text: reference));
    HapticFeedback.lightImpact();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('Booking reference copied')),
      );
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.booking;
    final e = (b['event'] as Json?) ?? const <String, dynamic>{};
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final eventTitle = displayText(e['title'], 'Event');
    final rawType = usableValue(e['type']);
    final bookingRef = displayText(b['booking_reference']);
    final qrPayload = displayText(b['qr_payload'], bookingRef);
    final venue = displayText(e['venue'], 'Venue pending');
    final timezone = displayText(e['timezone'], 'UTC');
    final startsLabel = dateLabel(e['starts_at'], e['timezone']);

    return PrimaryScrollController(
      controller: _scrollController,
      child: Title(
        title: '$eventTitle · Your pass · Event Desk',
        color: colors.primary,
        child: Scaffold(
          appBar: AppBar(title: const Text('Your pass')),
          body: Scrollbar(
            controller: _scrollController,
            child: ListView(
              controller: _scrollController,
              padding: EdgeInsets.fromLTRB(
                16,
                12,
                16,
                BottomPadding.of(context, minimum: 24),
              ),
              children: [
                Center(
                  child: StatusPill(
                    label: 'Reservation confirmed',
                    background: const Color(0xffe4f3ec),
                    foreground: const Color(0xff145943),
                    icon: Icons.verified_outlined,
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                        child: Column(
                          children: [
                            EventTypeBadge(rawType),
                            const SizedBox(height: 10),
                            Text(
                              eventTitle,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 20),
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: colors.outlineVariant.withValues(
                                    alpha: 0.85,
                                  ),
                                ),
                              ),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 260,
                                ),
                                child: AspectRatio(
                                  aspectRatio: 1,
                                  child: QrImageView(
                                    data: qrPayload,
                                    backgroundColor: Colors.white,
                                    padding: const EdgeInsets.all(12),
                                    semanticsLabel: 'Personal admission QR code',
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const _TicketPerforation(),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                        child: Column(
                          children: [
                            Text(
                              'Booking reference',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 4),
                            SelectableText(
                              bookingRef,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.2,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextButton.icon(
                              onPressed: () => _copyReference(bookingRef),
                              icon: const Icon(Icons.copy_rounded, size: 18),
                              label: const Text('Copy reference'),
                            ),
                            const Divider(height: 24),
                            InfoRow(
                              icon: Icons.location_on_outlined,
                              label: 'Venue',
                              value: venue,
                            ),
                            const SizedBox(height: 12),
                            InfoRow(
                              icon: Icons.schedule_outlined,
                              label: 'Schedule',
                              value: '$startsLabel · $timezone',
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TicketPerforation extends StatelessWidget {
  const _TicketPerforation();

  @override
  Widget build(BuildContext context) {
    final bg = Theme.of(context).scaffoldBackgroundColor;
    final lineColor = Theme.of(context).colorScheme.outlineVariant;
    return SizedBox(
      height: 24,
      child: Row(
        children: [
          Container(
            width: 12,
            height: 24,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: const BorderRadius.horizontal(
                right: Radius.circular(12),
              ),
              border: Border.all(color: lineColor.withValues(alpha: 0.7)),
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final dashCount = (constraints.maxWidth / 10).floor().clamp(
                  4,
                  60,
                );
                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: List.generate(
                    dashCount,
                    (_) => Container(
                      width: 5,
                      height: 1.5,
                      color: lineColor.withValues(alpha: 0.75),
                    ),
                  ),
                );
              },
            ),
          ),
          Container(
            width: 12,
            height: 24,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: const BorderRadius.horizontal(
                left: Radius.circular(12),
              ),
              border: Border.all(color: lineColor.withValues(alpha: 0.7)),
            ),
          ),
        ],
      ),
    );
  }
}

class EventPage extends StatefulWidget {
  final AttendanceApi api;
  final int id;
  const EventPage(this.api, this.id, {super.key});
  @override
  State<EventPage> createState() => _EventState();
}

class _EventState extends State<EventPage> {
  final ScrollController _scrollController = ScrollController();
  late Future<List<dynamic>> details = load();
  bool busy = false;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<List<dynamic>> load() => Future.wait([
    widget.api.call('events/${widget.id}'),
    widget.api.signedIn
        ? widget.api.existingPass(widget.id)
        : Future<Json?>.value(),
  ]);

  void reload() => setState(() {
    details = load();
  });

  Future<void> _showReservationUnavailableDialog(String message) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final isFull = message == 'This event is full.';
    final backToExplore = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(isFull ? 'Event is full' : 'Registration closed'),
        content: Text(
          '$message Please choose another upcoming event in Explore.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('OK'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Back to Explore'),
          ),
        ],
      ),
    );
    if (backToExplore == true && mounted) {
      Navigator.pop(context);
    }
  }

  Future<void> reserve() async {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => busy = true);
    String? unavailableMessage;
    try {
      if (!widget.api.signedIn &&
          await open<bool>(context, AccountPage(widget.api)) != true) {
        return;
      }
      final b = await widget.api.call(
        'events/${widget.id}/registrations',
        method: 'POST',
      );
      HapticFeedback.lightImpact();
      if (mounted) await open(context, PassPage(b, api: widget.api));
    } catch (e) {
      if (mounted) {
        final message = e.toString();
        if (message == 'This event is full.' ||
            message == 'Registration has closed.') {
          HapticFeedback.mediumImpact();
          unavailableMessage = message;
        } else {
          notice(context, e);
        }
      }
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
          details = load();
        });
      }
    }
    if (unavailableMessage != null && mounted) {
      await _showReservationUnavailableDialog(unavailableMessage);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return PrimaryScrollController(
      controller: _scrollController,
      child: Title(
        title: 'Event details · Event Desk',
        color: colors.primary,
        child: Scaffold(
          appBar: AppBar(title: const Text('Event details')),
          body: FutureBuilder<List<dynamic>>(
            future: details,
            builder: (context, s) {
              if (s.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (s.hasError) return Center(child: Retry(s.error!, reload));
              final Json e = s.requireData[0] as Json;
              final rawType = usableValue(e['type']);
              final availabilityKey = usableValue(e['availability']);
              final title = displayText(e['title'], 'Event');
              final description = displayText(
                e['description'],
                'No description provided.',
              );
              final venue = displayText(e['venue'], 'Venue pending');
              final timezone = displayText(e['timezone'], 'UTC');
              final scheduleRange =
                  '${dateLabel(e['starts_at'], e['timezone'])} – ${dateLabel(e['ends_at'], e['timezone'])}';
              final deadline = dateLabel(
                e['registration_deadline'],
                e['timezone'],
              );
              final statusLabel = availability(e);

              return Scrollbar(
                controller: _scrollController,
                child: ListView(
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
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
                                EventTypeBadge(rawType),
                                StatusPill.forAvailability(
                                  context,
                                  availabilityKey,
                                  statusLabel,
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              title,
                              style: theme.textTheme.headlineMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              description,
                              style: theme.textTheme.bodyLarge?.copyWith(
                                color: colors.onSurfaceVariant,
                                height: 1.45,
                              ),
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
                            const SectionHeader('Schedule & location'),
                            const SizedBox(height: 12),
                            InfoRow(
                              icon: Icons.location_on_outlined,
                              label: 'Venue',
                              value: venue,
                            ),
                            const Divider(height: 20),
                            InfoRow(
                              icon: Icons.schedule_outlined,
                              label: 'Date & time',
                              value: scheduleRange,
                            ),
                            const Divider(height: 20),
                            InfoRow(
                              icon: Icons.public_outlined,
                              label: 'Time zone',
                              value: timezone,
                            ),
                            const Divider(height: 20),
                            InfoRow(
                              icon: Icons.how_to_reg_outlined,
                              label: 'Registration deadline',
                              value: 'Register by $deadline',
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          bottomNavigationBar: FutureBuilder<List<dynamic>>(
            future: details,
            builder: (context, s) {
              if (s.connectionState != ConnectionState.done || s.hasError) {
                return const SizedBox.shrink();
              }
              final Json e = s.requireData[0] as Json;
              final Json? pass = s.requireData[1] as Json?;
              return Container(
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
                    FilledButton(
                      onPressed: busy
                          ? null
                          : pass != null
                          ? () => open(context, PassPage(pass, api: widget.api))
                          : e['availability'] == 'open'
                          ? reserve
                          : null,
                      child: Text(
                        pass != null
                            ? 'Open my pass'
                            : busy
                            ? 'Reserving…'
                            : 'Reserve a seat',
                      ),
                    ),
                    if (pass == null && e['availability'] != 'open') ...[
                      const SizedBox(height: 6),
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Back to Explore'),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
