import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
  final ScrollController _scrollController = ScrollController();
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
  late final Map<String, String> _initialFields = {
    for (final f in fields.entries) f.key: f.value.text,
  };
  late final Map<String, DateTime> _initialDates = Map<String, DateTime>.from(
    dates,
  );
  late final String? _initialType = widget.event?['type'];
  late String? type = _initialType;
  bool busy = false;
  bool _discardConfirmed = false;
  String? error;
  String get zone => fields['timezone']!.text.trim();
  tz.Location location() => tz.getLocation(zone);

  bool get _hasUnsavedChanges {
    if (type != _initialType) return true;
    for (final entry in fields.entries) {
      if (entry.value.text != _initialFields[entry.key]) return true;
    }
    if (dates.length != _initialDates.length) return true;
    for (final entry in dates.entries) {
      if (_initialDates[entry.key] != entry.value) return true;
    }
    return false;
  }

  Future<void> _confirmDiscard() async {
    FocusManager.instance.primaryFocus?.unfocus();
    HapticFeedback.selectionClick();
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('Discard changes?'),
        content: const Text(
          'You have unsaved draft changes. Leave without saving?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep editing'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (discard == true && mounted) {
      setState(() => _discardConfirmed = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.pop(context);
      });
    }
  }

  Future<void> pick(String key) async {
    FocusManager.instance.primaryFocus?.unfocus();
    HapticFeedback.selectionClick();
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
      HapticFeedback.lightImpact();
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
    FocusManager.instance.primaryFocus?.unfocus();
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
      HapticFeedback.lightImpact();
      _discardConfirmed = true;
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      HapticFeedback.mediumImpact();
      if (mounted) setState(() => error = displayText(e, 'Could not save draft.'));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    for (final c in fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextInputType? _keyboardTypeFor(String key) => switch (key) {
    'venue' => TextInputType.streetAddress,
    'capacity' => TextInputType.number,
    'description' => null,
    _ => TextInputType.text,
  };

  List<String>? _autofillHintsFor(String key) => switch (key) {
    'venue' => const [AutofillHints.fullStreetAddress],
    _ => null,
  };

  TextInputAction? _inputActionFor(String key) => switch (key) {
    'description' => null,
    'timezone' => TextInputAction.done,
    _ => TextInputAction.next,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final pageTitle = widget.event == null ? 'New draft' : 'Edit draft';
    final hasValidZone = tz.timeZoneDatabase.locations.containsKey(zone);

    return PrimaryScrollController(
      controller: _scrollController,
      child: Title(
        title: '$pageTitle · Event Desk',
        color: colors.primary,
        child: ListenableBuilder(
          listenable: Listenable.merge(fields.values),
          builder: (context, child) => PopScope(
            canPop: _discardConfirmed || busy || !_hasUnsavedChanges,
            onPopInvokedWithResult: (didPop, result) {
              if (!didPop) _confirmDiscard();
            },
            child: child!,
          ),
          child: Scaffold(
            appBar: AppBar(title: Text(pageTitle)),
            body: Scrollbar(
              controller: _scrollController,
              child: SingleChildScrollView(
                controller: _scrollController,
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SectionHeader('Event details'),
                            const SizedBox(height: 14),
                            DropdownButtonFormField<String>(
                              initialValue: type,
                              decoration: const InputDecoration(
                                labelText: 'Event type',
                              ),
                              items: [
                                for (final t in types)
                                  DropdownMenuItem(
                                    value: t,
                                    child: Text(titleCase(t)),
                                  ),
                              ],
                              onChanged: (s) {
                                FocusManager.instance.primaryFocus?.unfocus();
                                HapticFeedback.selectionClick();
                                setState(() => type = s);
                              },
                            ),
                            for (final f in fields.entries) ...[
                              const SizedBox(height: 16),
                              TextField(
                                controller: f.value,
                                maxLines: f.key == 'description' ? 3 : 1,
                                keyboardType: _keyboardTypeFor(f.key),
                                autofillHints: _autofillHintsFor(f.key),
                                textInputAction: _inputActionFor(f.key),
                                autocorrect: f.key != 'timezone' &&
                                    f.key != 'capacity',
                                textCapitalization: switch (f.key) {
                                  'title' => TextCapitalization.sentences,
                                  'description' => TextCapitalization.sentences,
                                  'venue' => TextCapitalization.words,
                                  _ => TextCapitalization.none,
                                },
                                inputFormatters: f.key == 'capacity'
                                    ? [FilteringTextInputFormatter.digitsOnly]
                                    : null,
                                decoration: InputDecoration(
                                  labelText: f.key == 'timezone'
                                      ? 'Event time zone (e.g. Asia/Makassar)'
                                      : titleCase(f.key),
                                ),
                                onChanged: f.key == 'timezone'
                                    ? (_) => setState(() {})
                                    : null,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SectionHeader('Schedule & check-in window'),
                            const SizedBox(height: 8),
                            for (int i = 0; i < schedule.entries.length; i++) ...[
                              if (i > 0) const Divider(height: 1),
                              Builder(
                                builder: (context) {
                                  final d = schedule.entries.elementAt(i);
                                  final hasDate =
                                      dates[d.key] != null && hasValidZone;
                                  return ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: Text(d.value),
                                    subtitle: Text(
                                      hasDate
                                          ? dateLabel(
                                              dates[d.key]!.toIso8601String(),
                                              zone,
                                            )
                                          : 'Select date and time',
                                      style: TextStyle(
                                        color: hasDate
                                            ? colors.primary
                                            : colors.onSurfaceVariant,
                                        fontWeight: hasDate
                                            ? FontWeight.w600
                                            : FontWeight.normal,
                                      ),
                                    ),
                                    trailing: const Icon(
                                      Icons.calendar_month_outlined,
                                    ),
                                    onTap: () => pick(d.key),
                                  );
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    if (error != null) ...[
                      const SizedBox(height: 14),
                      InlineMessageBanner(message: error!),
                    ],
                  ],
                ),
              ),
            ),
            bottomNavigationBar: Container(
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
              child: FilledButton.icon(
                onPressed: busy ? null : save,
                icon: const Icon(Icons.save_outlined),
                label: Text(busy ? 'Saving…' : 'Save draft'),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
