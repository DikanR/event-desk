import 'package:flutter/material.dart';
import 'package:timezone/data/latest.dart' as tz;

import 'account.dart';
import 'api.dart';
import 'attendee.dart';
import 'common.dart';
import 'manage.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  tz.initializeTimeZones();
  runApp(MainApp(api: AttendanceApi()));
}

class MainApp extends StatelessWidget {
  final AttendanceApi api;
  const MainApp({required this.api, super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Event Desk',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff27594c)),
      useMaterial3: true,
      scaffoldBackgroundColor: const Color(0xfff8f9f5),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
        constraints: BoxConstraints(minHeight: 52),
      ),
    ),
    home: Home(api),
  );
}

class Home extends StatefulWidget {
  final AttendanceApi api;
  const Home(this.api, {super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  late Future<void> ready = widget.api.restore();
  int tab = 0;
  bool signingOut = false;
  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
    future: ready,
    builder: (context, s) {
      if (s.hasError) {
        return Scaffold(
          body: Center(
            child: Retry(
              'Unable to restore your session.',
              () => setState(() {
                ready = widget.api.restore();
              }),
            ),
          ),
        );
      }
      if (s.connectionState != ConnectionState.done) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      return ListenableBuilder(
        listenable: widget.api,
        builder: (context, _) {
          final api = widget.api;
          final index = tab == 2 && !api.organizer ? 0 : tab;
          return Scaffold(
            appBar: AppBar(
              title: Text(['Explore', 'My Events', 'Manage Events'][index]),
              actions: [
                IconButton(
                  tooltip: api.signedIn ? 'Sign out' : 'Sign in',
                  icon: Icon(
                    api.signedIn ? Icons.logout : Icons.person_outline,
                  ),
                  onPressed: signingOut
                      ? null
                      : () async {
                          if (!api.signedIn) {
                            await open(context, AccountPage(api));
                            return;
                          }
                          setState(() => signingOut = true);
                          try {
                            await api.logout();
                            if (mounted) setState(() => tab = 0);
                          } catch (e) {
                            if (context.mounted) notice(context, e);
                          } finally {
                            if (mounted) setState(() => signingOut = false);
                          }
                        },
                ),
              ],
            ),
            body: SafeArea(
              child: switch (index) {
                0 => Explore(api),
                1 => MyEvents(api),
                _ => Manage(api),
              },
            ),
            bottomNavigationBar: NavigationBar(
              selectedIndex: index,
              onDestinationSelected: (i) => setState(() => tab = i),
              destinations: [
                const NavigationDestination(
                  icon: Icon(Icons.explore_outlined),
                  label: 'Explore',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.confirmation_number_outlined),
                  label: 'My Events',
                ),
                if (api.organizer)
                  const NavigationDestination(
                    icon: Icon(Icons.event_note),
                    label: 'Manage',
                  ),
              ],
            ),
          );
        },
      );
    },
  );
}
