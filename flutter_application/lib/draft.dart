import 'package:flutter/material.dart';
import 'package:timezone/timezone.dart' as tz;

import 'api.dart';
import 'common.dart';

const schedule = {
  'starts_at': 'Event start',
  'ends_at': 'Event end',
  'registration_deadline': 'Registration deadline',
  'check_in_opens_at': 'Check-in opens',
  'check_in_closes_at': 'Check-in closes',
};

class DraftEditor extends StatefulWidget {
  final AttendanceApi api;
  final Json? event;
  const DraftEditor(this.api, {this.event, super.key});
  @override
  State<DraftEditor> createState() => _DraftState();
}

class _DraftState extends State<DraftEditor> {
  late final fields = {
    for (final k in ['title', 'description', 'venue', 'capacity', 'timezone'])
      k: TextEditingController(
        text:
            widget.event?[k]?.toString() ??
            (k == 'timezone' ? 'Asia/Makassar' : ''),
      ),
  };
  late final dates = <String, DateTime>{
    for (final k in schedule.keys)
      if (widget.event?[k] != null) k: DateTime.parse(widget.event![k]),
  };
  late String? type = widget.event?['type'];
  bool busy = false;
  String? error;
  String get zone => fields['timezone']!.text.trim();
  tz.Location location() => tz.getLocation(zone);
  Future<void> pick(String key) async {
    try {
      final loc = location();
      final initial = tz.TZDateTime.from(dates[key] ?? DateTime.now(), loc);
      final day = await showDatePicker(
        context: context,
        initialDate: DateTime(initial.year, initial.month, initial.day),
        firstDate: DateTime(2000),
        lastDate: DateTime(2200),
      );
      if (day == null || !mounted) return;
      final time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay(hour: initial.hour, minute: initial.minute),
      );
      if (time == null || !mounted) return;
      setState(
        () => dates[key] = tz.TZDateTime(
          loc,
          day.year,
          day.month,
          day.day,
          time.hour,
          time.minute,
        ).toUtc(),
      );
    } on tz.LocationNotFoundException {
      notice(context, 'Enter a valid time zone first.');
    }
  }

  Future<void> save() async {
    final e = widget.event;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      location();
      final data = <String, dynamic>{
        if (type != null) 'type': type,
        for (final f in fields.entries)
          if (f.value.text.trim().isNotEmpty) f.key: f.value.text.trim(),
        for (final d in dates.entries)
          d.key: '${d.value.toUtc().toIso8601String().split('.').first}Z',
      };
      if (fields['title']!.text.trim().isEmpty) {
        throw ApiError('Enter a title for this draft.');
      }
      // Omitted fields are preserved by the update endpoint.
      if (e != null &&
          fields.entries.any(
            (f) => e[f.key] != null && f.value.text.trim().isEmpty,
          )) {
        throw ApiError('Replace the existing field value before saving.');
      }
      await widget.api.call(
        e == null ? 'organizer/events' : 'organizer/events/${e['id']}',
        method: e == null ? 'POST' : 'PATCH',
        body: data,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    for (final c in fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.event == null ? 'New draft' : 'Edit draft'),
    ),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        DropdownButtonFormField<String>(
          initialValue: type,
          decoration: const InputDecoration(labelText: 'Event type'),
          items: [
            for (final t in types)
              DropdownMenuItem(value: t, child: Text(titleCase(t))),
          ],
          onChanged: (s) => setState(() => type = s),
        ),
        for (final f in fields.entries)
          TextField(
            controller: f.value,
            maxLines: f.key == 'description' ? 3 : 1,
            keyboardType: f.key == 'capacity' ? TextInputType.number : null,
            decoration: InputDecoration(
              labelText: f.key == 'timezone'
                  ? 'Event time zone (e.g. Asia/Makassar)'
                  : titleCase(f.key),
            ),
            onChanged: f.key == 'timezone' ? (_) => setState(() {}) : null,
          ),
        for (final d in schedule.entries)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(d.value),
            subtitle: Text(
              dates[d.key] != null &&
                      tz.timeZoneDatabase.locations.containsKey(zone)
                  ? dateLabel(dates[d.key]!.toIso8601String(), zone)
                  : 'Select date and time',
            ),
            trailing: const Icon(Icons.calendar_month),
            onTap: () => pick(d.key),
          ),
        if (error != null) Text(error!),
        FilledButton(
          onPressed: busy ? null : save,
          child: Text(busy ? 'Saving…' : 'Save draft'),
        ),
      ],
    ),
  );
}
