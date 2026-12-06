import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

import '../dto/location_dto.dart';
import 'match_controller.dart';

class LocationController {
  Future<bool> requestMatchPermission() async {
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      return permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always;
    } catch (_) {
      return false;
    }
  }

  Future<LocationDTO?> getCurrentLocationData() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      final permission = await Geolocator.checkPermission();
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        return null;
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 4),
        ),
      );
      String? city;
      try {
        final places = await Geocoding()
            .placemarkFromCoordinates(position.latitude, position.longitude)
            .timeout(const Duration(seconds: 2));
        city = places.firstOrNull?.locality;
      } catch (_) {
        // A partida e suas coordenadas continuam disponíveis offline.
      }
      return LocationDTO(
        latitude: position.latitude,
        longitude: position.longitude,
        city: city,
        venueName: city ?? 'Local da partida',
      );
    } catch (_) {
      return null;
    }
  }

  Future<LocationDTO?> getLocationById(int matchId) async =>
      (await MatchController().getMatchById(matchId))?.location;

  Future<bool> openMatchLocationOnMaps(int matchId) async {
    final location = await getLocationById(matchId);
    if (location == null) return false;
    return launchUrl(
      Uri.https('www.google.com', '/maps/search/', {
        'api': '1',
        'query': '${location.latitude},${location.longitude}',
      }),
      mode: LaunchMode.externalApplication,
    );
  }
}
