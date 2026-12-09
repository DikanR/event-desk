import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'api.dart';
import 'common.dart';

class Admission extends StatefulWidget {
  final AttendanceApi api;
  final Json event;
  final Json? booking;
  const Admission(this.api, this.event, {this.booking, super.key});
  @override
  State<Admission> createState() => _AdmissionState();
}

class _AdmissionState extends State<Admission> {
  Json? request, result;
  Object? failure;
  bool busy = false;
  @override
  void initState() {
    super.initState();
    if (widget.booking != null) {
      request = {'method': 'manual', 'registration_id': widget.booking!['id']};
      submit();
    }
  }

  Future<void> submit() async {
    if (busy) return;
    setState(() {
      busy = true;
      failure = null;
    });
    try {
      final data = await widget.api.call(
        'organizer/events/${widget.event['id']}/check-ins',
        method: 'POST',
        body: request,
      );
      if (mounted) setState(() => result = data);
    } catch (e) {
      if (mounted) setState(() => failure = e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void detect(BarcodeCapture capture) {
    if (request != null || capture.barcodes.isEmpty) return;
    final code = capture.barcodes.first.rawValue;
    if (code == null || code.isEmpty) return;
    request = {'method': 'qr', 'qr_payload': code};
    submit();
  }

  @override
  Widget build(BuildContext context) {
    final scanning = request == null;
    final outcome = result?['outcome'];
    final text = switch (outcome) {
      'accepted' => 'Admission confirmed',
      'already_admitted' => 'Already admitted',
      'invalid_for_event' => 'Invalid pass for this event',
      'window_closed' => 'Check-in window closed',
      _ =>
        failure != null
            ? (failure is ApiError && (failure as ApiError).uncertain
                  ? 'Confirmation pending. $failure'
                  : '$failure')
            : 'Checking booking…',
    };
    return Scaffold(
      appBar: AppBar(title: Text(widget.event['title'])),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: scanning
                  ? ClipRect(child: QrCamera(onDetect: detect))
                  : Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(20),
                        child: Semantics(
                          liveRegion: true,
                          child: Column(
                            children: [
                              if (busy)
                                const CircularProgressIndicator()
                              else
                                Icon(
                                  outcome == 'accepted'
                                      ? Icons.check_circle
                                      : outcome == 'already_admitted'
                                      ? Icons.history
                                      : Icons.info_outline,
                                  size: 56,
                                ),
                              Text(
                                text,
                                textAlign: TextAlign.center,
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineSmall,
                              ),
                              if (result?['name'] != null)
                                Text(result!['name']),
                              if (result?['admitted_at'] != null)
                                Text(
                                  '${dateLabel(result!['admitted_at'], widget.event['timezone'])} · ${result!['method']}',
                                ),
                              if (failure != null)
                                FilledButton(
                                  onPressed: submit,
                                  child: const Text('Retry check-in'),
                                ),
                              if (!busy && widget.booking == null)
                                FilledButton.tonal(
                                  onPressed: () => setState(() {
                                    request = null;
                                    result = null;
                                    failure = null;
                                  }),
                                  child: const Text('Scan next pass'),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
            ),
            if (widget.booking == null)
              TextButton.icon(
                onPressed: busy ? null : () => Navigator.pop(context, true),
                icon: const Icon(Icons.person_search),
                label: const Text('Look up attendee'),
              )
            else
              TextButton(
                onPressed: busy ? null : () => Navigator.pop(context),
                child: const Text('Back to roster'),
              ),
          ],
        ),
      ),
    );
  }
}

class QrCamera extends StatefulWidget {
  final void Function(BarcodeCapture) onDetect;
  const QrCamera({required this.onDetect, super.key});
  @override
  State<QrCamera> createState() => _QrCameraState();
}

class _QrCameraState extends State<QrCamera> {
  final camera = MobileScannerController(formats: [BarcodeFormat.qrCode]);
  @override
  void dispose() {
    camera.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MobileScanner(
    controller: camera,
    onDetect: widget.onDetect,
    errorBuilder: (context, error) => Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          'Camera unavailable. Allow camera access in Settings or look up the attendee below.',
          textAlign: TextAlign.center,
        ),
      ),
    ),
  );
}
