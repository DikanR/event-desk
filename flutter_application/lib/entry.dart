import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

enum _OutcomeAction { close, scanNext, lookup, backToRoster }

class _AdmissionState extends State<Admission> {
  final ScrollController _scrollController = ScrollController();
  Json? request, result;
  Object? failure;
  bool busy = false;
  bool _outcomeDialogOpen = false;

  @override
  void initState() {
    super.initState();
    if (widget.booking != null) {
      request = {'method': 'manual', 'registration_id': widget.booking!['id']};
      submit();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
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
      final outcome = data['outcome'];
      if (outcome == 'accepted') {
        HapticFeedback.lightImpact();
      } else {
        HapticFeedback.heavyImpact();
      }
      final shouldShowDialog =
          outcome == 'window_closed' ||
          outcome == 'already_admitted' ||
          outcome == 'invalid_for_event';
      if (mounted) {
        setState(() {
          result = data;
          busy = false;
          _outcomeDialogOpen = shouldShowDialog;
        });
        if (shouldShowDialog) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _showOutcomeDialog(data);
          });
        }
      }
    } catch (e) {
      HapticFeedback.mediumImpact();
      if (mounted) {
        setState(() {
          failure = e;
          busy = false;
        });
      }
    }
  }

  Future<void> _showOutcomeDialog(Json data) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final outcome = data['outcome'];
    final zone = usableValue(widget.event['timezone']) ?? 'UTC';
    late final String title;
    late final String message;
    if (outcome == 'window_closed') {
      final windowState = checkInWindowState(widget.event);
      title = windowState == CheckInWindowState.notOpenYet
          ? 'Check-in not open yet'
          : 'Check-in window closed';
      message = checkInWindowDetails(widget.event, windowState);
    } else if (outcome == 'already_admitted') {
      final attendeeLabel = usableValue(data['name']) ?? 'This attendee';
      final methodLabel = data['method'] == 'qr' ? 'QR scan' : 'manual lookup';
      final admittedAt = usableValue(data['admitted_at']) != null
          ? dateLabel(data['admitted_at'], zone)
          : 'an earlier check-in';
      title = 'Pass already checked in';
      message =
          '$attendeeLabel already checked in on $admittedAt using $methodLabel.';
    } else {
      final eventTitle = usableValue(widget.event['title']) ?? 'this event';
      title = 'Invalid pass for this event';
      message =
          'This pass does not match a registration for "$eventTitle". Ask the attendee to verify their pass or search the roster.';
    }

    final action = await showDialog<_OutcomeAction>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, _OutcomeAction.close),
            child: const Text('Close'),
          ),
          if (widget.booking == null) ...[
            TextButton(
              onPressed: () => Navigator.pop(ctx, _OutcomeAction.lookup),
              child: const Text('Look up attendee'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, _OutcomeAction.scanNext),
              child: const Text('Scan next pass'),
            ),
          ] else
            FilledButton(
              onPressed: () => Navigator.pop(ctx, _OutcomeAction.backToRoster),
              child: const Text('Back to roster'),
            ),
        ],
      ),
    );
    if (!mounted) return;
    switch (action) {
      case _OutcomeAction.scanNext:
        setState(() {
          _outcomeDialogOpen = false;
          request = null;
          result = null;
          failure = null;
        });
      case _OutcomeAction.lookup:
        _outcomeDialogOpen = false;
        Navigator.pop(context, true);
      case _OutcomeAction.backToRoster:
        _outcomeDialogOpen = false;
        Navigator.pop(context);
      case _OutcomeAction.close || null:
        setState(() {
          _outcomeDialogOpen = false;
        });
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
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final scanning = request == null;
    final outcome = result?['outcome'];
    final eventTitle = displayText(widget.event['title'], 'Check-in');

    final text = switch (outcome) {
      'accepted' => 'Admission confirmed',
      'already_admitted' => 'Already admitted',
      'invalid_for_event' => 'Invalid pass for this event',
      'window_closed' => 'Check-in window closed',
      _ =>
        failure != null
            ? (failure is ApiError && (failure as ApiError).uncertain
                  ? 'Confirmation pending. $failure'
                  : displayText(failure, 'Check-in failed.'))
            : 'Checking booking…',
    };

    final Color badgeBg;
    final Color badgeFg;
    final IconData statusIcon;
    if (outcome == 'accepted') {
      badgeBg = const Color(0xffe4f3ec);
      badgeFg = const Color(0xff145943);
      statusIcon = Icons.check_circle_rounded;
    } else if (outcome == 'already_admitted') {
      badgeBg = const Color(0xfffaf0e4);
      badgeFg = const Color(0xff8c4f19);
      statusIcon = Icons.history_rounded;
    } else if (outcome == 'invalid_for_event' ||
        outcome == 'window_closed' ||
        (failure != null &&
            !(failure is ApiError && (failure as ApiError).uncertain))) {
      badgeBg = colors.errorContainer;
      badgeFg = colors.onErrorContainer;
      statusIcon = Icons.error_outline_rounded;
    } else {
      badgeBg = colors.surfaceContainerHighest;
      badgeFg = colors.onSurfaceVariant;
      statusIcon = Icons.info_outline_rounded;
    }

    return PrimaryScrollController(
      controller: _scrollController,
      child: Title(
        title: '$eventTitle · Check-in · Event Desk',
        color: colors.primary,
        child: Scaffold(
          appBar: AppBar(title: Text(eventTitle)),
          body: Column(
            children: [
              Expanded(
                child: scanning
                    ? ClipRect(child: QrCamera(onDetect: detect))
                    : Scrollbar(
                        controller: _scrollController,
                        child: Center(
                          child: SingleChildScrollView(
                            controller: _scrollController,
                            padding: const EdgeInsets.all(20),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 420),
                              child: Semantics(
                                liveRegion: true,
                                child: Card(
                                  child: Padding(
                                    padding: const EdgeInsets.all(24),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (busy)
                                          const Padding(
                                            padding: EdgeInsets.all(12),
                                            child: CircularProgressIndicator(),
                                          )
                                        else
                                          ExcludeSemantics(
                                            child: CircleAvatar(
                                              radius: 34,
                                              backgroundColor: badgeBg,
                                              foregroundColor: badgeFg,
                                              child: Icon(statusIcon, size: 36),
                                            ),
                                          ),
                                        const SizedBox(height: 16),
                                        Text(
                                          text,
                                          textAlign: TextAlign.center,
                                          style: theme.textTheme.headlineSmall
                                              ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                        if (usableValue(result?['name']) !=
                                            null) ...[
                                          const SizedBox(height: 8),
                                          Text(
                                            usableValue(result?['name'])!,
                                            textAlign: TextAlign.center,
                                            style: theme.textTheme.titleMedium
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w600,
                                                ),
                                          ),
                                        ],
                                        if (usableValue(
                                              result?['admitted_at'],
                                            ) !=
                                            null) ...[
                                          const SizedBox(height: 4),
                                          Text(
                                            '${dateLabel(result!['admitted_at'], widget.event['timezone'])} · ${displayText(result!['method'], 'entry')}',
                                            textAlign: TextAlign.center,
                                            style: theme.textTheme.bodyMedium
                                                ?.copyWith(
                                                  color:
                                                      colors.onSurfaceVariant,
                                                  fontFeatures: const [
                                                    FontFeature.tabularFigures(),
                                                  ],
                                                ),
                                          ),
                                        ],
                                        if (failure != null) ...[
                                          const SizedBox(height: 18),
                                          FilledButton(
                                            onPressed: submit,
                                            child: const Text('Retry check-in'),
                                          ),
                                        ],
                                        if (!busy &&
                                            widget.booking == null &&
                                            !_outcomeDialogOpen) ...[
                                          const SizedBox(height: 18),
                                          FilledButton.tonal(
                                            onPressed: () {
                                              HapticFeedback.selectionClick();
                                              setState(() {
                                                request = null;
                                                result = null;
                                                failure = null;
                                              });
                                            },
                                            child: const Text('Scan next pass'),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
              ),
              if (widget.booking == null && !_outcomeDialogOpen)
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    8,
                    16,
                    BottomPadding.of(context, minimum: 12),
                  ),
                  child: TextButton.icon(
                    onPressed: busy
                        ? null
                        : () {
                            HapticFeedback.selectionClick();
                            Navigator.pop(context, true);
                          },
                    icon: const Icon(Icons.person_search),
                    label: const Text('Look up attendee'),
                  ),
                )
              else if (widget.booking != null && !_outcomeDialogOpen)
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    8,
                    16,
                    BottomPadding.of(context, minimum: 12),
                  ),
                  child: TextButton(
                    onPressed: busy ? null : () => Navigator.pop(context),
                    child: const Text('Back to roster'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScanGuideOverlay extends StatelessWidget {
  const _ScanGuideOverlay();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = (constraints.biggest.shortestSide * 0.62).clamp(
          120.0,
          240.0,
        );
        return Stack(
          children: [
            Center(
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.55),
                    width: 2,
                  ),
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 20, left: 16, right: 16),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'Align QR pass inside the frame',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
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
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return MobileScanner(
      controller: camera,
      onDetect: widget.onDetect,
      overlayBuilder: (context, constraints) => const IgnorePointer(
        child: _ScanGuideOverlay(),
      ),
      errorBuilder: (context, error) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ExcludeSemantics(
                      child: CircleAvatar(
                        radius: 28,
                        backgroundColor: colors.errorContainer,
                        foregroundColor: colors.onErrorContainer,
                        child: const Icon(Icons.no_photography_outlined),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Camera unavailable. Allow camera access in Settings or look up the attendee below.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
