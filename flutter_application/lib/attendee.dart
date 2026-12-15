import 'dart:async';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'api.dart';
import 'common.dart';
import 'account.dart';

class Explore extends StatefulWidget {
  final AttendanceApi api;
  const Explore(this.api, {super.key});
  @override
  State<Explore> createState() => _ExploreState();
}

class _ExploreState extends State<Explore> {
  final search = TextEditingController();
  Timer? timer;
  String query = '', type = '';
  int revision = 0;
  @override
  void dispose() {
    timer?.cancel();
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: TextField(
          controller: search,
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            labelText: 'Search events by title',
          ),
          onChanged: (s) {
            timer?.cancel();
            timer = Timer(
              const Duration(milliseconds: 300),
              () => setState(() => query = s.trim()),
            );
          },
        ),
      ),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final t in ['', ...types])
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ChoiceChip(
                  label: Text(t.isEmpty ? 'All' : titleCase(t)),
                  selected: type == t,
                  onSelected: (_) => setState(() => type = t),
                ),
              ),
          ],
        ),
      ),
      Expanded(
        child: PagedList(
          key: ValueKey((type, query, revision)),
          fetch: (page) => widget.api.call(
            'events',
            query: {
              'page': '$page',
              if (type.isNotEmpty) 'type': type,
              if (query.isNotEmpty) 'search': query,
            },
          ),
          row: (e) => EventTile(e, availability(e), () async {
            await open(context, EventPage(widget.api, e['id']));
            if (mounted) setState(() => revision++);
          }),
          empty: Column(
            children: [
              const Text('No upcoming events found.'),
              if (type.isNotEmpty || query.isNotEmpty)
                TextButton(
                  onPressed: () {
                    timer?.cancel();
                    search.clear();
                    setState(() {
                      query = '';
                      type = '';
                    });
                  },
                  child: const Text('Show all events'),
                ),
            ],
          ),
        ),
      ),
    ],
  );
}

class MyEvents extends StatelessWidget {
  final AttendanceApi api;
  const MyEvents(this.api, {super.key});
  @override
  Widget build(BuildContext context) {
    if (!api.signedIn) {
      return Center(
        child: FilledButton.icon(
          onPressed: () => open(context, AccountPage(api)),
          icon: const Icon(Icons.login),
          label: const Text('Sign in to see your passes'),
        ),
      );
    }
    return PagedList(
      fetch: (p) => api.call('me/registrations', query: {'page': '$p'}),
      row: (b) => EventTile(
        b['event'],
        'View pass · ${b['booking_reference']}',
        () => open(context, PassPage(b, api: api)),
      ),
      empty: const Text(
        'Your reservations will appear here.',
        textAlign: TextAlign.center,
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
  @override
  void initState() {
    super.initState();
    widget.api.call('me/registrations/${widget.booking['id']}').ignore();
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.booking, e = b['event'];
    return Scaffold(
      appBar: AppBar(title: const Text('Your pass')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Icon(Icons.confirmation_number_outlined, size: 36),
          const Center(child: Text('Reservation confirmed')),
          const SizedBox(height: 16),
          Text(
            e['title'],
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          Center(child: Text(titleCase(e['type']))),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 300),
              child: AspectRatio(
                aspectRatio: 1,
                child: QrImageView(
                  data: b['qr_payload'],
                  backgroundColor: Colors.white,
                  padding: const EdgeInsets.all(20),
                  semanticsLabel: 'Personal admission QR code',
                ),
              ),
            ),
          ),
          Center(
            child: SelectableText(
              b['booking_reference'],
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          const Center(child: Text('Booking reference')),
          const Divider(height: 32),
          Text(e['venue']),
          Text(
            '${dateLabel(e['starts_at'], e['timezone'])} · ${e['timezone']}',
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
  late Future<List<dynamic>> details = load();
  bool busy = false;
  Future<List<dynamic>> load() => Future.wait([
    widget.api.call('events/${widget.id}'),
    widget.api.signedIn
        ? widget.api.existingPass(widget.id)
        : Future<Json?>.value(),
  ]);
  void reload() => setState(() {
    details = load();
  });
  Future<void> reserve() async {
    setState(() => busy = true);
    try {
      if (!widget.api.signedIn &&
          await open<bool>(context, AccountPage(widget.api)) != true) {
        return;
      }
      final b = await widget.api.call(
        'events/${widget.id}/registrations',
        method: 'POST',
      );
      if (mounted) await open(context, PassPage(b, api: widget.api));
    } catch (e) {
      if (mounted) notice(context, e);
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
          details = load();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Event details')),
    body: FutureBuilder<List<dynamic>>(
      future: details,
      builder: (context, s) {
        if (s.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (s.hasError) return Center(child: Retry(s.error!, reload));
        final Json e = s.requireData[0];
        final Json? pass = s.requireData[1];
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(titleCase(e['type'])),
            Text(e['title'], style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 16),
            Text(e['description']),
            const Divider(height: 32),
            Text(e['venue'], style: Theme.of(context).textTheme.titleMedium),
            Text(
              '${dateLabel(e['starts_at'], e['timezone'])} – ${dateLabel(e['ends_at'], e['timezone'])}',
            ),
            Text(e['timezone']),
            const SizedBox(height: 16),
            Text(
              'Register by ${dateLabel(e['registration_deadline'], e['timezone'])}',
            ),
            Text(availability(e)),
            const SizedBox(height: 16),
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
            if (pass == null && e['availability'] != 'open')
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Back to Explore'),
              ),
          ],
        );
      },
    ),
  );
}
