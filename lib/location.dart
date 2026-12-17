import 'package:geolocator/geolocator.dart';

import 'store.dart';

/// Reads GPS and stores it for prayer times. [ask] = may show the permission prompt.
Future<String> updateLocation({bool ask = true}) async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) return 'Location is turned off on the phone';
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied && ask) p = await Geolocator.requestPermission();
    if (p == LocationPermission.denied || p == LocationPermission.deniedForever) {
      return 'Location permission not given';
    }
    Position? pos = await Geolocator.getLastKnownPosition();
    if (pos == null || ask) {
      pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.low, timeLimit: Duration(seconds: 20)),
      );
    }
    final s = AppStore.I;
    s.settings['lat'] = pos.latitude;
    s.settings['lng'] = pos.longitude;
    s.settings['locName'] = 'GPS ${pos.latitude.toStringAsFixed(3)}, ${pos.longitude.toStringAsFixed(3)}';
    s.changed();
    return 'Location updated';
  } catch (e) {
    return 'Could not read location';
  }
}
