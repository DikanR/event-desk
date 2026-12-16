import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest.dart' as tz;

import 'account.dart';
import 'api.dart';
import 'attendee.dart';
import 'common.dart';
import 'manage.dart';
import 'profile.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  tz.initializeTimeZones();
  await initializeDateFormatting();
  ErrorWidget.builder = (FlutterErrorDetails details) =>
      FriendlyErrorView(details: details);
  runApp(MainApp(api: AttendanceApi()));
}

class FriendlyErrorView extends StatelessWidget {
  final FlutterErrorDetails details;
  const FriendlyErrorView({required this.details, super.key});

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Material(
        color: const Color(0xfff6f8f4),
        child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xffd7dfd8)),
              ),
              child: const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    size: 40,
                    color: Color(0xff27594c),
                  ),
                  SizedBox(height: 12),
                  Text(
                    'Something went wrong',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: Color(0xff17211d),
                    ),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Please try reopening this screen or refreshing the page.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14, color: Color(0xff4c5952)),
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

class _NoTransitionsBuilder extends PageTransitionsBuilder {
  const _NoTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => child;
}

class MainApp extends StatelessWidget {
  final AttendanceApi api;
  const MainApp({required this.api, super.key});

  @override
  Widget build(BuildContext context) {
    final baseScheme = ColorScheme.fromSeed(
      seedColor: const Color(0xff27594c),
      surface: const Color(0xfff6f8f4),
    );
    final baseTheme = ThemeData(
      colorScheme: baseScheme,
      useMaterial3: true,
    );
    const brandGreen = Color(0xff27594c);
    final borderSide = BorderSide(
      color: baseScheme.outlineVariant.withValues(alpha: 0.75),
    );

    return MaterialApp(
      title: 'Event Desk',
      debugShowCheckedModeBanner: false,
      builder: (context, child) {
        final media = MediaQuery.of(context);
        final clampedScaler = media.textScaler.clamp(
          minScaleFactor: 1.0,
          maxScaleFactor: 2.0,
        );
        return MediaQuery(
          data: media.copyWith(textScaler: clampedScaler),
          child: child ?? const SizedBox.shrink(),
        );
      },
      theme: ThemeData(
        colorScheme: baseScheme,
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xfff6f8f4),
        textSelectionTheme: TextSelectionThemeData(
          cursorColor: brandGreen,
          selectionColor: brandGreen.withValues(alpha: 0.22),
          selectionHandleColor: brandGreen,
        ),
        pageTransitionsTheme: PageTransitionsTheme(
          builders: kIsWeb
              ? const {
                  TargetPlatform.android: _NoTransitionsBuilder(),
                  TargetPlatform.iOS: _NoTransitionsBuilder(),
                  TargetPlatform.windows: _NoTransitionsBuilder(),
                  TargetPlatform.macOS: _NoTransitionsBuilder(),
                  TargetPlatform.linux: _NoTransitionsBuilder(),
                  TargetPlatform.fuchsia: _NoTransitionsBuilder(),
                }
              : const {
                  TargetPlatform.windows: _NoTransitionsBuilder(),
                  TargetPlatform.macOS: _NoTransitionsBuilder(),
                  TargetPlatform.linux: _NoTransitionsBuilder(),
                },
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: const Color(0xfff6f8f4),
          foregroundColor: baseScheme.onSurface,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0.5,
          titleTextStyle: baseTheme.textTheme.titleLarge?.copyWith(
            fontSize: 21,
            fontWeight: FontWeight.w700,
            color: baseScheme.onSurface,
            letterSpacing: -0.2,
          ),
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          margin: EdgeInsets.zero,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: borderSide,
          ),
        ),
        dividerTheme: DividerThemeData(
          color: baseScheme.outlineVariant.withValues(alpha: 0.6),
          thickness: 1,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size(48, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            textStyle: baseTheme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w600,
              fontSize: 15,
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(48, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            side: BorderSide(color: baseScheme.outline.withValues(alpha: 0.6)),
            textStyle: baseTheme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w600,
              fontSize: 15,
            ),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            minimumSize: const Size(48, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          constraints: const BoxConstraints(minHeight: 52),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 14,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: borderSide,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: borderSide,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: brandGreen, width: 1.8),
          ),
        ),
        chipTheme: ChipThemeData(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
          side: borderSide,
          backgroundColor: Colors.white,
          selectedColor: baseScheme.primaryContainer,
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          indicatorColor: baseScheme.primaryContainer,
          labelTextStyle: WidgetStateProperty.resolveWith((states) {
            final selected = states.contains(WidgetState.selected);
            return baseTheme.textTheme.labelMedium?.copyWith(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? baseScheme.primary : baseScheme.onSurfaceVariant,
            );
          }),
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
        ),
        snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      home: Home(api),
    );
  }
}

enum _HomeTab { explore, myEvents, manage, profile }

class Home extends StatefulWidget {
  final AttendanceApi api;
  const Home(this.api, {super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  late Future<void> ready = widget.api.restore();
  _HomeTab tab = _HomeTab.explore;
  bool signingOut = false;
  late final Map<_HomeTab, ScrollController> _scrollControllers = {
    for (final t in _HomeTab.values) t: ScrollController(),
  };

  @override
  void dispose() {
    for (final controller in _scrollControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _scrollTabToTop(_HomeTab activeTab) {
    final controller = _scrollControllers[activeTab];
    if (controller == null || !controller.hasClients) return;
    controller.animateTo(
      0,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
    future: ready,
    builder: (context, s) {
      if (s.hasError) {
        return Title(
          title: 'Event Desk',
          color: const Color(0xff27594c),
          child: Scaffold(
            body: Center(
              child: Retry(
                'Unable to restore your session.',
                () => setState(() {
                  ready = widget.api.restore();
                }),
              ),
            ),
          ),
        );
      }
      if (s.connectionState != ConnectionState.done) {
        return Title(
          title: 'Event Desk',
          color: const Color(0xff27594c),
          child: const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          ),
        );
      }
      return ListenableBuilder(
        listenable: widget.api,
        builder: (context, _) {
          final api = widget.api;
          final tabs = [
            _HomeTab.explore,
            _HomeTab.myEvents,
            if (api.organizer) _HomeTab.manage,
            _HomeTab.profile,
          ];
          final activeTab = (!api.organizer && tab == _HomeTab.manage)
              ? _HomeTab.explore
              : tab;
          final index = tabs.indexOf(activeTab);
          final pageTitle = switch (activeTab) {
            _HomeTab.explore => 'Explore',
            _HomeTab.myEvents => 'My Events',
            _HomeTab.manage => 'Manage Events',
            _HomeTab.profile => 'Profile',
          };
          final activeScroll = _scrollControllers[activeTab]!;

          return PrimaryScrollController(
            controller: activeScroll,
            child: Title(
              title: '$pageTitle · Event Desk',
              color: const Color(0xff27594c),
              child: Scaffold(
                appBar: AppBar(
                  title: Text(pageTitle),
                  actions: [
                    IconButton(
                      tooltip: api.signedIn ? 'Sign out' : 'Sign in',
                      icon: Icon(
                        api.signedIn ? Icons.logout : Icons.person_outline,
                      ),
                      onPressed: signingOut
                          ? null
                          : () async {
                              HapticFeedback.selectionClick();
                              if (!api.signedIn) {
                                await open(context, AccountPage(api));
                                return;
                              }
                              setState(() => signingOut = true);
                              try {
                                await api.logout();
                                if (mounted) {
                                  setState(() => tab = _HomeTab.explore);
                                }
                              } catch (e) {
                                if (context.mounted) notice(context, e);
                              } finally {
                                if (mounted) setState(() => signingOut = false);
                              }
                            },
                    ),
                  ],
                ),
                body: switch (activeTab) {
                  _HomeTab.explore => Explore(
                    api,
                    scrollController: _scrollControllers[_HomeTab.explore],
                  ),
                  _HomeTab.myEvents => MyEvents(
                    api,
                    scrollController: _scrollControllers[_HomeTab.myEvents],
                  ),
                  _HomeTab.manage => Manage(
                    api,
                    scrollController: _scrollControllers[_HomeTab.manage],
                  ),
                  _HomeTab.profile => Profile(
                    api,
                    scrollController: _scrollControllers[_HomeTab.profile],
                    onOpenMyEvents: () =>
                        setState(() => tab = _HomeTab.myEvents),
                    onOpenManage: () => setState(() => tab = _HomeTab.manage),
                  ),
                },
                bottomNavigationBar: Container(
                  decoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(
                        color: Theme.of(
                          context,
                        ).colorScheme.outlineVariant.withValues(alpha: 0.65),
                      ),
                    ),
                  ),
                  child: NavigationBar(
                    selectedIndex: index,
                    onDestinationSelected: (i) {
                      HapticFeedback.selectionClick();
                      final tapped = tabs[i];
                      if (tapped == activeTab) {
                        _scrollTabToTop(activeTab);
                        return;
                      }
                      setState(() => tab = tapped);
                    },
                    destinations: [
                      const NavigationDestination(
                        icon: Icon(Icons.explore_outlined),
                        selectedIcon: Icon(Icons.explore),
                        label: 'Explore',
                      ),
                      const NavigationDestination(
                        icon: Icon(Icons.confirmation_number_outlined),
                        selectedIcon: Icon(Icons.confirmation_number),
                        label: 'My Events',
                      ),
                      if (api.organizer)
                        const NavigationDestination(
                          icon: Icon(Icons.event_note_outlined),
                          selectedIcon: Icon(Icons.event_note),
                          label: 'Manage',
                        ),
                      const NavigationDestination(
                        icon: Icon(Icons.account_circle_outlined),
                        selectedIcon: Icon(Icons.account_circle),
                        label: 'Profile',
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      );
    },
  );
}
