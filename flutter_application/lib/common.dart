import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:timezone/timezone.dart' as tz;

import 'api.dart';

const types = ['conference', 'seminar', 'workshop'];
String titleCase(String s) =>
    s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
String dateLabel(dynamic value, dynamic zone) {
  if (value == null) return 'Unscheduled';
  final date = tz.TZDateTime.from(
    DateTime.parse(value),
    tz.getLocation(zone ?? 'UTC'),
  );
  return DateFormat('EEE, d MMM yyyy · HH:mm').format(date);
}

Future<T?> open<T>(BuildContext context, Widget page) =>
    Navigator.push<T>(context, MaterialPageRoute(builder: (_) => page));
void notice(BuildContext context, Object error) =>
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(error.toString())));

class Retry extends StatelessWidget {
  final Object error;
  final VoidCallback retry;
  const Retry(this.error, this.retry, {super.key});
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text('$error', textAlign: TextAlign.center),
      TextButton.icon(
        onPressed: retry,
        icon: const Icon(Icons.refresh),
        label: const Text('Try again'),
      ),
    ],
  );
}

class PagedList extends StatefulWidget {
  final Future<Json> Function(int) fetch;
  final Widget Function(Json) row;
  final Widget empty;
  const PagedList({
    super.key,
    required this.fetch,
    required this.row,
    required this.empty,
  });
  @override
  State<PagedList> createState() => _PagedListState();
}

class _PagedListState extends State<PagedList> {
  int page = 1;
  late Future<Json> response = widget.fetch(page);
  void load(int n) => setState(() {
    page = n;
    response = widget.fetch(n);
  });
  @override
  Widget build(BuildContext context) => FutureBuilder<Json>(
    future: response,
    builder: (context, s) {
      if (s.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (s.hasError) return Center(child: Retry(s.error!, () => load(page)));
      final data = s.requireData;
      final rows = data['data'] as List;
      return RefreshIndicator(
        onRefresh: () async {
          load(1);
          try {
            await response;
          } catch (_) {}
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            if (rows.isEmpty)
              Padding(padding: const EdgeInsets.all(24), child: widget.empty),
            for (final row in rows) widget.row(row),
            if (data['last_page'] > 1)
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  IconButton(
                    tooltip: 'Previous page',
                    onPressed: page > 1 ? () => load(page - 1) : null,
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Text('Page $page of ${data['last_page']}'),
                  IconButton(
                    tooltip: 'Next page',
                    onPressed: page < data['last_page']
                        ? () => load(page + 1)
                        : null,
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
          ],
        ),
      );
    },
  );
}

class EventTile extends StatelessWidget {
  final Json event;
  final String status;
  final VoidCallback onTap;
  const EventTile(this.event, this.status, this.onTap, {super.key});
  @override
  Widget build(BuildContext context) {
    final type = event['type'] ?? 'event';
    final color = switch (type) {
      'workshop' => const Color(0xff29664f),
      'seminar' => const Color(0xff784a22),
      _ => const Color(0xff394c8c),
    };
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: IntrinsicHeight(
          child: Row(
            children: [
              Container(width: 5, color: color),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        titleCase(type),
                        style: TextStyle(
                          color: color,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        event['title'] ?? 'Untitled draft',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      Text(dateLabel(event['starts_at'], event['timezone'])),
                      Text(event['venue'] ?? 'Venue pending'),
                      const SizedBox(height: 8),
                      Text(
                        status,
                        style: const TextStyle(fontWeight: FontWeight.w600),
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

String availability(Json e) => switch (e['availability']) {
  'open' => '${e['remaining_seats']} seats available',
  'closed' => 'Registration closed',
  'full' => 'Full',
  _ => 'Draft',
};
