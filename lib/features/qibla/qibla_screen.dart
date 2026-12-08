import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app_services.dart';
import '../../core/location/countries.dart';
import '../../core/location/place.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../l10n/app_localizations.dart';

/// Points the way to the Kaaba: a dial that turns with the phone, from the
/// phone's location or a picked country.
class QiblaScreen extends StatefulWidget {
  const QiblaScreen({super.key, required this.services});

  final AppServices services;

  @override
  State<QiblaScreen> createState() => _QiblaScreenState();
}

class _QiblaScreenState extends State<QiblaScreen> {
  AppServices get services => widget.services;

  bool _locating = false;
  bool _locationFailed = false;
  StreamSubscription<double>? _compass;
  double? _heading;
  bool _noCompass = false;
  Timer? _compassTimeout;
  bool _wasFacing = false;

  @override
  void initState() {
    super.initState();
    if (services.settings.place == null) _findMe();
    _compass = services.compass.headings().listen(
      (h) {
        _compassTimeout?.cancel();
        setState(() => _heading = h);
      },
      onError: (_) => setState(() => _noCompass = true),
      onDone: () {
        if (_heading == null) setState(() => _noCompass = true);
      },
    );
    // No reading at all after a few seconds: the phone has no compass.
    _compassTimeout = Timer(const Duration(seconds: 3), () {
      if (mounted && _heading == null) setState(() => _noCompass = true);
    });
  }

  @override
  void dispose() {
    _compass?.cancel();
    _compassTimeout?.cancel();
    super.dispose();
  }

  Future<void> _findMe() async {
    setState(() {
      _locating = true;
      _locationFailed = false;
    });
    final pos = await services.location.current();
    if (!mounted) return;
    setState(() => _locating = false);
    if (pos == null) {
      setState(() => _locationFailed = true);
      return;
    }
    final (lat, lng) = pos;
    final zone = await services.location.timeZone();
    if (!mounted) return;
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
    if (country == null) return;
    services.settings.place = Place(
      latitude: country.latitude,
      longitude: country.longitude,
      countryCode: country.code,
      fromDevice: false,
    );
    setState(() => _locationFailed = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.qiblaTitle)),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: services.settings,
          builder: (context, _) {
            final place = services.settings.place;
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              children: [
                if (place != null) ..._compassView(context, place),
                if (_locating)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        const CircularProgressIndicator(),
                        const SizedBox(height: 12),
                        Text(
                          l10n.qiblaLocating,
                          style: theme.textTheme.titleMedium,
                        ),
                      ],
                    ),
                  ),
                if (_locationFailed && place == null)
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
          },
        ),
      ),
    );
  }

  List<Widget> _compassView(BuildContext context, Place place) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final country = countries.firstWhere(
      (c) => c.code == place.countryCode,
      orElse: () => countries.first,
    );
    final qibla = place.qibla;
    final heading = _noCompass ? 0.0 : _heading;
    // How far to turn, -180..180; positive means clockwise (to the right).
    final turn = heading == null ? null : (qibla - heading + 540) % 360 - 180;
    final facing = !_noCompass && turn != null && turn.abs() <= 5;
    if (facing && !_wasFacing) HapticFeedback.mediumImpact();
    _wasFacing = facing;

    final String status;
    if (_noCompass) {
      status = l10n.qiblaNoCompass;
    } else if (turn == null) {
      status = l10n.qiblaHoldFlat;
    } else if (facing) {
      status = l10n.qiblaFacing;
    } else {
      status = turn > 0 ? l10n.qiblaTurnRight : l10n.qiblaTurnLeft;
    }

    return [
      Text(
        place.fromDevice
            ? l10n.qiblaPlaceDevice(country.nameAr)
            : l10n.qiblaPlaceCountry(country.nameAr),
        textAlign: TextAlign.center,
        style: theme.textTheme.titleMedium,
      ),
      const SizedBox(height: 16),
      Center(
        child: SizedBox.square(
          dimension: min(MediaQuery.sizeOf(context).width - 48, 340),
          child: QiblaDial(heading: heading ?? 0, qibla: qibla, facing: facing),
        ),
      ),
      const SizedBox(height: 20),
      Text(
        status,
        key: const Key('qiblaStatus'),
        textAlign: TextAlign.center,
        style: theme.textTheme.headlineSmall?.copyWith(
          color: facing ? Colors.green.shade700 : null,
          fontWeight: facing ? FontWeight.bold : null,
        ),
      ),
      const SizedBox(height: 12),
      Text(
        l10n.qiblaDegrees(arabicNumber(qibla.round())),
        textAlign: TextAlign.center,
        style: theme.textTheme.titleMedium,
      ),
      Text(
        l10n.qiblaDistance(arabicNumber(place.kmToMakkah.round())),
        textAlign: TextAlign.center,
        style: theme.textTheme.bodyLarge,
      ),
      if (!_noCompass) ...[
        const SizedBox(height: 12),
        Text(
          l10n.qiblaCalibrate,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium,
        ),
      ],
    ];
  }
}

/// A compass card turned so its north points north, with the Kaaba on its
/// rim at the Qibla bearing. The fixed marker at the top is where the phone
/// points; when the Kaaba reaches it, the phone faces the Qibla.
class QiblaDial extends StatelessWidget {
  const QiblaDial({
    super.key,
    required this.heading,
    required this.qibla,
    required this.facing,
  });

  final double heading;
  final double qibla;
  final bool facing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Stack(
      alignment: Alignment.center,
      children: [
        AnimatedRotation(
          turns: -heading / 360,
          duration: const Duration(milliseconds: 250),
          child: CustomPaint(
            size: Size.infinite,
            painter: _DialPainter(
              qibla: qibla,
              ring: facing ? Colors.green.shade600 : theme.colorScheme.primary,
              text: theme.colorScheme.onSurface,
              letters: const ['ش', 'ق', 'ج', 'غ'],
            ),
          ),
        ),
        Align(
          alignment: Alignment.topCenter,
          child: Icon(
            Icons.arrow_drop_down_rounded,
            size: 56,
            color: facing ? Colors.green.shade700 : theme.colorScheme.error,
          ),
        ),
      ],
    );
  }
}

class _DialPainter extends CustomPainter {
  _DialPainter({
    required this.qibla,
    required this.ring,
    required this.text,
    required this.letters,
  });

  final double qibla;
  final Color ring;
  final Color text;
  final List<String> letters;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 30;
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..color = ring,
    );
    // Ticks every 30°.
    final tick = Paint()
      ..color = text.withValues(alpha: 0.5)
      ..strokeWidth = 2;
    for (var d = 0; d < 360; d += 30) {
      final a = d * pi / 180;
      final dir = Offset(sin(a), -cos(a));
      canvas.drawLine(c + dir * (r - 14), c + dir * (r - 4), tick);
    }
    // North, east, south, west (Arabic initials).
    for (var i = 0; i < 4; i++) {
      final a = i * pi / 2;
      final tp = TextPainter(
        text: TextSpan(
          text: letters[i],
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.bold,
            color: i == 0 ? Colors.red.shade700 : text,
          ),
        ),
        textDirection: TextDirection.rtl,
      )..layout();
      final p = c + Offset(sin(a), -cos(a)) * (r - 34);
      tp.paint(canvas, p - Offset(tp.width / 2, tp.height / 2));
    }
    // Line from the centre to the Kaaba.
    final q = qibla * pi / 180;
    final qdir = Offset(sin(q), -cos(q));
    canvas.drawLine(
      c,
      c + qdir * (r - 6),
      Paint()
        ..color = ring
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(c, 8, Paint()..color = ring);
    // The Kaaba: a black cube with a gold band, sitting on the rim.
    final k = c + qdir * r;
    canvas.save();
    canvas.translate(k.dx, k.dy);
    canvas.rotate(q);
    const s = 34.0;
    final rect = Rect.fromCenter(center: Offset.zero, width: s, height: s);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(4)),
      Paint()..color = const Color(0xFF151515),
    );
    canvas.drawRect(
      Rect.fromLTWH(-s / 2, -s / 2 + 8, s, 5),
      Paint()..color = const Color(0xFFE8C268),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DialPainter old) =>
      old.qibla != qibla || old.ring != ring || old.text != text;
}

/// Searchable list of countries, Arabic or English names.
class CountryPicker extends StatefulWidget {
  const CountryPicker({super.key});

  @override
  State<CountryPicker> createState() => _CountryPickerState();
}

class _CountryPickerState extends State<CountryPicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final q = _query.trim().toLowerCase();
    final list = [
      for (final c in countries)
        if (q.isEmpty ||
            c.nameAr.contains(q) ||
            c.nameEn.toLowerCase().contains(q))
          c,
    ];
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      builder: (context, scroll) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              autofocus: false,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search_rounded),
                labelText: l10n.qiblaSearchCountry,
                border: const OutlineInputBorder(),
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: ListView(
              controller: scroll,
              padding: EdgeInsets.only(
                bottom: 16 + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                for (final c in list)
                  ListTile(
                    title: Text(
                      c.nameAr,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    onTap: () => Navigator.pop(context, c),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
