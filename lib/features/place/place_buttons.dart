import 'package:material_ui/material_ui.dart';

import '../../app_services.dart';
import '../../core/location/countries.dart';
import '../../core/location/place.dart';
import '../../l10n/app_localizations.dart';
import '../qibla/qibla_screen.dart' show CountryPicker;

/// "Find my location" and "Pick your country", with the waiting and failed
/// states between them. Saves the place in the settings.
class PlaceButtons extends StatefulWidget {
  const PlaceButtons({
    super.key,
    required this.services,
    this.locateAtStart = false,
  });

  final AppServices services;

  /// Looks up the location as soon as it is shown.
  final bool locateAtStart;

  @override
  State<PlaceButtons> createState() => _PlaceButtonsState();
}

class _PlaceButtonsState extends State<PlaceButtons> {
  AppServices get services => widget.services;

  bool _locating = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    if (widget.locateAtStart) _findMe();
  }

  Future<void> _findMe() async {
    setState(() {
      _locating = true;
      _failed = false;
    });
    final pos = await services.location.current();
    if (!mounted) return;
    if (pos == null) {
      setState(() {
        _locating = false;
        _failed = true;
      });
      return;
    }
    final (lat, lng) = pos;
    final zone = await services.location.timeZone();
    if (!mounted) return;
    setState(() => _locating = false);
    services.settings.place = Place(
      latitude: lat,
      longitude: lng,
      countryCode: countryFor(
        countries,
        timeZoneCountries,
        lat,
        lng,
        zone,
      ).code,
      fromDevice: true,
    );
  }

  Future<void> _pickCountry() async {
    final country = await showModalBottomSheet<Country>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const CountryPicker(),
    );
    if (country == null || !mounted) return;
    setState(() => _failed = false);
    services.settings.place = Place(
      latitude: country.latitude,
      longitude: country.longitude,
      countryCode: country.code,
      fromDevice: false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_locating)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 12),
                Text(l10n.qiblaLocating, style: theme.textTheme.titleMedium),
              ],
            ),
          ),
        if (_failed && services.settings.place == null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              l10n.qiblaNoLocation,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
          ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _locating ? null : _findMe,
          icon: const Icon(Icons.my_location_rounded),
          label: Text(l10n.qiblaFindMe),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _pickCountry,
          icon: const Icon(Icons.public_rounded),
          label: Text(l10n.qiblaPickCountry),
        ),
      ],
    );
  }
}
