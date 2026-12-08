import 'dart:async';
import 'dart:math';

import 'package:sensors_plus/sensors_plus.dart';

/// Which way the top of the phone points, in degrees clockwise from
/// magnetic north.
abstract class Compass {
  /// Headings while listened to. Emits an error, or nothing, on phones
  /// without a magnetic sensor.
  Stream<double> headings();
}

class NoCompass implements Compass {
  const NoCompass();

  @override
  Stream<double> headings() => const Stream.empty();
}

/// Heading from the accelerometer (which way is down) and the magnetometer
/// (which way is north), tilt-compensated, as Android's own compass does.
class SensorCompass implements Compass {
  @override
  Stream<double> headings() {
    late StreamController<double> out;
    StreamSubscription<AccelerometerEvent>? accSub;
    StreamSubscription<MagnetometerEvent>? magSub;
    List<double>? gravity, magnetic;
    // Smooths the shaky raw readings.
    List<double> smooth(List<double>? old, List<double> v) => old == null
        ? v
        : [for (var i = 0; i < 3; i++) old[i] + 0.15 * (v[i] - old[i])];

    void update() {
      final g = gravity, m = magnetic;
      if (g == null || m == null) return;
      final h = headingFrom(g, m);
      if (h != null) out.add(h);
    }

    out = StreamController<double>(
      onListen: () {
        accSub =
            accelerometerEventStream(samplingPeriod: SensorInterval.uiInterval)
                .listen(
                  (e) => gravity = smooth(gravity, [e.x, e.y, e.z]),
                  onError: out.addError,
                );
        magSub =
            magnetometerEventStream(samplingPeriod: SensorInterval.uiInterval)
                .listen((e) {
                  magnetic = smooth(magnetic, [e.x, e.y, e.z]);
                  update();
                }, onError: out.addError);
      },
      onCancel: () async {
        await accSub?.cancel();
        await magSub?.cancel();
      },
    );
    return out.stream;
  }
}

/// Heading in degrees (0..360) from gravity and magnetic field vectors in
/// the phone's axes (x right, y up the screen, z out of the screen).
/// Null when the readings can't give a direction (e.g. phone in free fall).
double? headingFrom(List<double> gravity, List<double> magnetic) {
  var (ax, ay, az) = (gravity[0], gravity[1], gravity[2]);
  final (ex, ey, ez) = (magnetic[0], magnetic[1], magnetic[2]);
  // East = magnetic × gravity.
  var hx = ey * az - ez * ay, hy = ez * ax - ex * az, hz = ex * ay - ey * ax;
  final normH = sqrt(hx * hx + hy * hy + hz * hz);
  final normA = sqrt(ax * ax + ay * ay + az * az);
  if (normH < 0.1 || normA < 0.1) return null;
  hx /= normH;
  hy /= normH;
  hz /= normH;
  ax /= normA;
  ay /= normA;
  az /= normA;
  // North = gravity × east.
  final my = az * hx - ax * hz;
  final deg = atan2(hy, my) * 180 / pi;
  return (deg + 360) % 360;
}
