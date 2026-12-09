import 'dart:async';

import 'package:flutter/material.dart';

import 'api.dart';
import 'common.dart';
import 'draft.dart';
import 'entry.dart';

class Manage extends StatefulWidget {
  final AttendanceApi api;
  const Manage(this.api, {super.key});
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
  Widget build(BuildContext context) => Column(
    children: [
      Align(
        alignment: Alignment.centerRight,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: FilledButton.icon(
            onPressed: () => visit(DraftEditor(widget.api)),
            icon: const Icon(Icons.add),
            label: const Text('New draft'),
          ),
        ),
      ),
      Expanded(
        child: PagedList(
          key: ValueKey(revision),
          fetch: (p) =>
              widget.api.call('organizer/events', query: {'page': '$p'}),
          row: (e) => EventTile(
            e,
            '${availability(e)} · ${e['registrations_count']} registered',
            () => visit(Desk(widget.api, e)),
          ),
          empty: const Text(
            'Create your first event draft.',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    ],
  );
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
  @override
  void dispose() {
    lookup.dispose();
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
    setState(() => publishing = true);
    try {
      final data = await widget.api.call('$path/publish', method: 'POST');
      if (mounted) setState(() => event = data);
    } catch (e) {
      if (mounted) notice(context, e);
    } finally {
      if (mounted) setState(() => publishing = false);
    }
  }

  Future<void> admit(Json? booking) async {
    if (booking != null) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Admit this attendee?'),
          content: Text(
            "${booking['name']}\n${booking['masked_email']}\n${booking['booking_reference']}",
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
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(event['title'] ?? 'Event desk'),
      actions: [
        if (!isDraft)
          IconButton(
            tooltip: 'Refresh attendance',
            onPressed: refresh,
            icon: const Icon(Icons.refresh),
          ),
      ],
    ),
    body: isDraft
        ? ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'Draft · ${titleCase(event['type'] ?? 'Type pending')}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(event['description'] ?? 'Description pending'),
              const Divider(),
              Text(event['venue'] ?? 'Venue pending'),
              Text(event['timezone'] ?? 'Time zone pending'),
              Text('Capacity: ${event['capacity'] ?? 'pending'}'),
              for (final d in schedule.entries)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(d.value),
                  subtitle: Text(dateLabel(event[d.key], event['timezone'])),
                ),
              OutlinedButton(
                onPressed: publishing ? null : edit,
                child: const Text('Edit draft'),
              ),
              FilledButton(
                onPressed: publishing ? null : publish,
                child: const Text('Publish event'),
              ),
            ],
          )
        : SafeArea(
            child: Column(
              children: [
                Flexible(
                  flex: 2,
                  fit: FlexFit.loose,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FutureBuilder<Json>(
                          future: summary,
                          builder: (c, s) {
                            if (s.hasError) return Retry(s.error!, refresh);
                            if (!s.hasData) {
                              return const LinearProgressIndicator();
                            }
                            final d = s.requireData;
                            return Text(
                              "${d['registered']} registered · ${d['checked_in']} checked in\n${d['yet_to_arrive']} yet to arrive · Turnout ${d['turnout'] == null ? 'unavailable' : '${(100 * d['turnout']).round()}%'}",
                              style: Theme.of(context).textTheme.titleMedium,
                            );
                          },
                        ),
                        FilledButton.icon(
                          onPressed: () => admit(null),
                          icon: const Icon(Icons.qr_code_scanner),
                          label: const Text('Scan a pass'),
                        ),
                        TextField(
                          focusNode: lookup,
                          decoration: const InputDecoration(
                            labelText: 'Name or booking reference',
                            prefixIcon: Icon(Icons.search),
                          ),
                          onChanged: (v) {
                            timer?.cancel();
                            timer = Timer(
                              const Duration(milliseconds: 300),
                              () => setState(() => search = v.trim()),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: PagedList(
                    key: ValueKey((search, revision)),
                    fetch: (p) => widget.api.call(
                      '$path/roster',
                      query: {
                        'page': '$p',
                        if (search.isNotEmpty) 'search': search,
                      },
                    ),
                    row: (b) => Card(
                      child: ListTile(
                        title: Text(b['name']),
                        subtitle: Text(
                          "${b['masked_email']}\n${b['booking_reference']}\n${b['admitted_at'] == null ? 'Awaiting arrival' : '${dateLabel(b['admitted_at'], event['timezone'])} · ${b['method']}'}",
                        ),
                        onTap: () => admit(b),
                      ),
                    ),
                    empty: const Text(
                      'No matching registrations.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            ),
          ),
  );
}
