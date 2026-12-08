import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app_services.dart';
import '../../core/location/place.dart';
import '../../core/prayer/prayer_alerts.dart';
import '../../core/prayer/prayer_times.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../l10n/app_localizations.dart';
import '../place/place_buttons.dart';
import 'prayer_settings_tiles.dart';

/// Today's prayer times for the saved place, the next prayer, and the
/// reminder switch.
class PrayerScreen extends StatefulWidget {
  const PrayerScreen({super.key, required this.services, this.clock});

  final AppServices services;

  /// The current time (replaced in tests).
  final DateTime Function()? clock;

  @override
  State<PrayerScreen> createState() => _PrayerScreenState();
}

class _PrayerScreenState extends State<PrayerScreen> {
  AppServices get services => widget.services;
  DateTime _now() => (widget.clock ?? DateTime.now)();

  late final Timer _tick;

  @override
  void initState() {
    super.initState();
    // Keeps the countdown and the next prayer current.
    _tick = Timer.periodic(const Duration(seconds: 30), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.prayerTitle)),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: services.settings,
          builder: (context, _) {
            final place = services.settings.place;
            return ListView(
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                32 + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                if (place == null)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      l10n.prayerNoPlace,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  )
                else
                  ..._times(context, place),
                PlaceButtons(
                  key: const ValueKey('placeButtons'),
                  services: services,
                  locateAtStart: place == null,
                ),
                const SizedBox(height: 16),
                const Divider(),
                PrayerSettingsTiles(
                  settings: services.settings,
                  alerts: services.prayerAlerts,
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  List<Widget> _times(BuildContext context, Place place) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final now = _now();
    final method = prayerMethodFor(place, services.settings.prayerMethod);
    final today = prayerTimesOn(now, place, method);
    final (next, nextAt) = upcomingPrayers(now, place, method).first;
    final left = nextAt.difference(now);
    // Round up so "in 0 minutes" never shows before the time.
    final minutes = (left.inSeconds / 60).ceil();
    final country = countryOf(place);
    String time(DateTime t) => TimeOfDay.fromDateTime(t).format(context);

    return [
      Card(
        color: theme.colorScheme.primaryContainer,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Text(
                l10n.prayerNext(prayerName(l10n, next)),
                key: const Key('nextPrayer'),
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                minutes >= 60
                    ? l10n.prayerInHours(
                        arabicNumber(minutes ~/ 60),
                        arabicNumber(minutes % 60),
                      )
                    : l10n.prayerInMinutes(arabicNumber(minutes)),
                style: theme.textTheme.titleLarge,
              ),
              Text(time(nextAt), style: theme.textTheme.titleLarge),
            ],
          ),
        ),
      ),
      const SizedBox(height: 8),
      Text(
        place.fromDevice
            ? l10n.qiblaPlaceDevice(country.nameAr)
            : l10n.qiblaPlaceCountry(country.nameAr),
        textAlign: TextAlign.center,
        style: theme.textTheme.titleMedium,
      ),
      Text(
        l10n.prayerMethodLine(methodName(l10n, method)),
        textAlign: TextAlign.center,
        style: theme.textTheme.bodyMedium,
      ),
      const SizedBox(height: 8),
      for (final p in Prayer.values)
        Card(
          color: p == next && nextAt.day == now.day
              ? theme.colorScheme.secondaryContainer
              : null,
          child: ListTile(
            leading: Icon(
              p.isPrayer ? Icons.mosque_rounded : Icons.wb_sunny_rounded,
              size: 30,
            ),
            title: Text(prayerName(l10n, p), style: theme.textTheme.titleLarge),
            trailing: Text(
              time(today[p]!),
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
    ];
  }
}
