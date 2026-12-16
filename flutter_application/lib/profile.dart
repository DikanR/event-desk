import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'account.dart';
import 'api.dart';
import 'common.dart';

const String _appVersion = '1.0.0 (2)';

String _initials(String? name, String? email, bool organizer) {
  if (name != null) {
    final parts = name
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.length >= 2) {
      return (String.fromCharCode(parts.first.runes.first) +
              String.fromCharCode(parts.last.runes.first))
          .toUpperCase();
    }
    if (parts.isNotEmpty) {
      return String.fromCharCode(parts.first.runes.first).toUpperCase();
    }
  }
  if (email != null) {
    return String.fromCharCode(email.runes.first).toUpperCase();
  }
  return organizer ? 'O' : 'A';
}

int _extractTotal(Json response) {
  final total = response['total'];
  if (total is int) return total;
  if (total is num) return total.toInt();
  final data = response['data'];
  if (data is List) return data.length;
  return 0;
}

class _ProfileSummary {
  final int registeredCount;
  final int? managedCount;

  const _ProfileSummary({required this.registeredCount, this.managedCount});
}

/// Displays the current user's account identity, activity counts, and sign-out
/// controls, or a sign-in prompt when browsing as a guest.
class Profile extends StatefulWidget {
  final AttendanceApi api;
  final ScrollController? scrollController;
  final VoidCallback? onOpenMyEvents;
  final VoidCallback? onOpenManage;

  const Profile(
    this.api, {
    this.scrollController,
    this.onOpenMyEvents,
    this.onOpenManage,
    super.key,
  });

  @override
  State<Profile> createState() => _ProfileState();
}

class _ProfileState extends State<Profile> {
  ScrollController? _ownedScrollController;
  Future<_ProfileSummary>? _summary;
  bool _lastSignedIn = false;
  bool _lastOrganizer = false;
  dynamic _lastUserId;
  bool _signingOut = false;

  ScrollController _resolveController(BuildContext context) {
    if (widget.scrollController != null) return widget.scrollController!;
    final primary = PrimaryScrollController.maybeOf(context);
    if (primary != null) return primary;
    return _ownedScrollController ??= ScrollController();
  }

  @override
  void initState() {
    super.initState();
    _syncSessionState(forceLoad: true);
    widget.api.addListener(_onApiChanged);
  }

  @override
  void didUpdateWidget(covariant Profile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.api != widget.api) {
      oldWidget.api.removeListener(_onApiChanged);
      widget.api.addListener(_onApiChanged);
      _syncSessionState(forceLoad: true);
    }
  }

  @override
  void dispose() {
    widget.api.removeListener(_onApiChanged);
    _ownedScrollController?.dispose();
    super.dispose();
  }

  void _onApiChanged() {
    if (!mounted) return;
    _syncSessionState();
  }

  void _syncSessionState({bool forceLoad = false}) {
    final signedIn = widget.api.signedIn;
    final organizer = widget.api.organizer;
    final userId = widget.api.session?['user']?['id'];
    final changed =
        signedIn != _lastSignedIn ||
        organizer != _lastOrganizer ||
        userId != _lastUserId;
    if (!forceLoad && !changed) return;

    _lastSignedIn = signedIn;
    _lastOrganizer = organizer;
    _lastUserId = userId;
    final nextSummary = signedIn ? _fetchSummary(organizer) : null;
    if (forceLoad) {
      _summary = nextSummary;
    } else {
      setState(() {
        _summary = nextSummary;
      });
    }
  }

  Future<_ProfileSummary> _fetchSummary(bool organizer) async {
    final requests = <Future<Json>>[
      widget.api.call('me/registrations', query: {'page': '1'}),
      if (organizer) widget.api.call('organizer/events', query: {'page': '1'}),
    ];
    final results = await Future.wait(requests);
    return _ProfileSummary(
      registeredCount: _extractTotal(results[0]),
      managedCount: organizer ? _extractTotal(results[1]) : null,
    );
  }

  void _reload() {
    if (!widget.api.signedIn) return;
    setState(() {
      _summary = _fetchSummary(widget.api.organizer);
    });
  }

  Future<void> _refresh() async {
    if (!widget.api.signedIn) return;
    final future = _fetchSummary(widget.api.organizer);
    setState(() {
      _summary = future;
    });
    try {
      await future;
    } catch (_) {
      // Handled visually by FutureBuilder's Retry widget.
    }
  }

  Future<void> _confirmSignOut() async {
    if (_signingOut) return;
    FocusManager.instance.primaryFocus?.unfocus();
    HapticFeedback.selectionClick();
    final organizer = widget.api.organizer;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('Sign out?'),
        content: Text(
          'You will need to sign in again to view your passes${organizer ? ' and manage your events' : ''}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _signingOut = true);
    try {
      await widget.api.logout();
      HapticFeedback.lightImpact();
    } catch (e) {
      if (mounted) notice(context, e);
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _resolveController(context);
    if (!widget.api.signedIn) {
      return _GuestProfileView(
        scrollController: controller,
        onSignIn: () => open(context, AccountPage(widget.api)),
      );
    }

    final rawUser = widget.api.session?['user'];
    final Map<dynamic, dynamic>? user = rawUser is Map ? rawUser : null;
    final organizer = widget.api.organizer;
    final name = usableValue(user?['name']);
    final email = usableValue(user?['email']);
    final displayName =
        name ?? (organizer ? 'Organizer account' : 'Attendee account');
    final displayEmail = email ?? 'Email unavailable';
    final initials = _initials(name, email, organizer);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return RefreshIndicator(
      onRefresh: _refresh,
      child: Scrollbar(
        controller: controller,
        child: ListView(
          controller: controller,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            16,
            12,
            16,
            BottomPadding.of(context, minimum: 24),
          ),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Builder(
                  builder: (context) {
                    final largeText =
                        MediaQuery.textScalerOf(context).scale(16) >= 24;
                    final avatar = ExcludeSemantics(
                      child: CircleAvatar(
                        radius: 28,
                        backgroundColor: colors.primaryContainer,
                        foregroundColor: colors.onPrimaryContainer,
                        child: Text(
                          initials,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    );
                    final identityColumn = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          displayName,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          displayEmail,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _RoleBadge(organizer: organizer),
                      ],
                    );
                    if (largeText) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          avatar,
                          const SizedBox(height: 12),
                          identityColumn,
                        ],
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        avatar,
                        const SizedBox(width: 16),
                        Expanded(child: identityColumn),
                      ],
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 20),
            const SectionHeader('Activity'),
            const SizedBox(height: 8),
            Card(
              clipBehavior: Clip.antiAlias,
              child: FutureBuilder<_ProfileSummary>(
                future: _summary,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Padding(
                      padding: EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          LinearProgressIndicator(),
                          SizedBox(height: 12),
                          Text(
                            'Loading your activity…',
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    );
                  }
                  if (snapshot.hasError) {
                    return Padding(
                      padding: const EdgeInsets.all(16),
                      child: Retry(snapshot.error!, _reload),
                    );
                  }
                  final data = snapshot.requireData;
                  return Column(
                    children: [
                      _ActivityRow(
                        icon: Icons.confirmation_number_outlined,
                        title: 'Registered events',
                        subtitle: 'View passes in My Events',
                        countLabel: data.registeredCount.humanizedCount(),
                        semanticHint: 'Open My Events',
                        onTap: widget.onOpenMyEvents == null
                            ? null
                            : () {
                                HapticFeedback.selectionClick();
                                widget.onOpenMyEvents!();
                              },
                      ),
                      if (organizer && data.managedCount != null) ...[
                        const Divider(height: 1),
                        _ActivityRow(
                          icon: Icons.event_note,
                          title: 'Managed events',
                          subtitle: 'Open drafts and rosters in Manage Events',
                          countLabel: data.managedCount!.humanizedCount(),
                          semanticHint: 'Open Manage Events',
                          onTap: widget.onOpenManage == null
                              ? null
                              : () {
                                  HapticFeedback.selectionClick();
                                  widget.onOpenManage!();
                                },
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: 20),
            const SectionHeader('Account & app'),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.badge_outlined),
                    title: const Text('Account role'),
                    subtitle: Text(
                      organizer
                          ? 'Organizer · Create events, manage rosters, and check in arrivals.'
                          : 'Attendee · Discover events, reserve seats, and present passes.',
                    ),
                  ),
                  const Divider(height: 1),
                  const ListTile(
                    leading: Icon(Icons.verified_user_outlined),
                    title: Text('Session status'),
                    subtitle: Text('Signed in on this device'),
                  ),
                  const Divider(height: 1),
                  const ListTile(
                    leading: Icon(Icons.info_outline),
                    title: Text('Event Desk'),
                    subtitle: Text('Version $_appVersion'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(double.infinity, 48),
                foregroundColor: colors.error,
                side: BorderSide(color: colors.outline.withValues(alpha: 0.7)),
              ),
              onPressed: _signingOut ? null : _confirmSignOut,
              icon: const Icon(Icons.logout),
              label: Text(_signingOut ? 'Signing out…' : 'Sign out'),
            ),
          ],
        ),
      ),
    );
  }
}

class _GuestProfileView extends StatelessWidget {
  final ScrollController scrollController;
  final VoidCallback onSignIn;

  const _GuestProfileView({
    required this.scrollController,
    required this.onSignIn,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Scrollbar(
      controller: scrollController,
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          controller: scrollController,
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
                constraints: const BoxConstraints(maxWidth: 420),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ExcludeSemantics(
                          child: CircleAvatar(
                            radius: 36,
                            backgroundColor: colors.primaryContainer,
                            foregroundColor: colors.onPrimaryContainer,
                            child: const Icon(
                              Icons.account_circle_outlined,
                              size: 40,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Sign in to view your profile',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'View your account role, track your event activity, and manage your session.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 24),
                        FilledButton.icon(
                          onPressed: onSignIn,
                          icon: const Icon(Icons.login),
                          label: const Text('Sign in or create account'),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Event Desk $_appVersion',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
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
}

class _RoleBadge extends StatelessWidget {
  final bool organizer;
  const _RoleBadge({required this.organizer});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final bg = organizer ? colors.primaryContainer : colors.secondaryContainer;
    final fg = organizer
        ? colors.onPrimaryContainer
        : colors.onSecondaryContainer;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            organizer ? Icons.event_available_outlined : Icons.person_outline,
            size: 16,
            color: fg,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              organizer ? 'Organizer' : 'Attendee',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: fg,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActivityRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String countLabel;
  final String semanticHint;
  final VoidCallback? onTap;

  const _ActivityRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.countLabel,
    required this.semanticHint,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final largeText = MediaQuery.textScalerOf(context).scale(16) >= 24;
    final countWidget = Text(
      countLabel,
      style: theme.textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.bold,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    return Semantics(
      button: onTap != null,
      hint: onTap != null ? semanticHint : null,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Icon(icon, color: colors.primary),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: theme.textTheme.titleMedium),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      if (largeText) ...[
                        const SizedBox(height: 6),
                        countWidget,
                      ],
                    ],
                  ),
                ),
                if (!largeText) ...[const SizedBox(width: 12), countWidget],
                if (onTap != null) ...[
                  const SizedBox(width: 4),
                  Icon(Icons.chevron_right, color: colors.onSurfaceVariant),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
