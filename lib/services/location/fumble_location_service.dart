import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

import 'package:fumble/utils/constant.dart';
import 'package:fumble/view/screens/setting_screen/components/setting_actions.dart';

/// Lat/lng captured for a fumble (meeting place).
class FumbleLocation {
  const FumbleLocation({
    required this.latitude,
    required this.longitude,
  });

  final double latitude;
  final double longitude;

  GeoPoint toGeoPoint() => GeoPoint(latitude, longitude);

  Map<String, double> toMap() => {
        'latitude': latitude,
        'longitude': longitude,
      };

  factory FumbleLocation.fromGeoPoint(GeoPoint point) {
    return FumbleLocation(
      latitude: point.latitude,
      longitude: point.longitude,
    );
  }

  static FumbleLocation? fromFirestore(dynamic value) {
    if (value is GeoPoint) return FumbleLocation.fromGeoPoint(value);
    if (value is Map) {
      final lat = value['latitude'];
      final lng = value['longitude'];
      if (lat is num && lng is num) {
        return FumbleLocation(
          latitude: lat.toDouble(),
          longitude: lng.toDouble(),
        );
      }
    }
    return null;
  }

  factory FumbleLocation.fromPosition(Position position) {
    return FumbleLocation(
      latitude: position.latitude,
      longitude: position.longitude,
    );
  }
}

/// Location permission + GPS helpers for onboarding country + fumble place.
abstract final class FumbleLocationService {
  /// Requests location when needed. Opens Settings if permanently denied.
  ///
  /// On iOS, system Location Services being off is reported as
  /// permanentlyDenied *before* any prompt — opening the app Settings page
  /// then shows no Location row. Always enable services first, then request.
  static Future<bool> ensurePermission(BuildContext context) async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      if (!context.mounted) return false;
      final servicesOn = await ensureLocationServices(context);
      if (!servicesOn) return false;
    }

    var status = await Permission.locationWhenInUse.status;
    if (status.isGranted) return true;

    // notDetermined maps to denied — request the system dialog so iOS also
    // registers Fumble under Settings → Location.
    if (!status.isPermanentlyDenied && !status.isRestricted) {
      status = await Permission.locationWhenInUse.request();
      if (status.isGranted) return true;
    }

    if (status.isPermanentlyDenied || status.isDenied) {
      if (!context.mounted) return false;
      await _showPermissionSettingsSheet(context);
      return (await Permission.locationWhenInUse.status).isGranted;
    }
    return false;
  }

  static Future<void> _showPermissionSettingsSheet(BuildContext context) {
    return SettingActions.showConfirmSheet(
      context: context,
      title: AppConstant.locationPermissionTitle,
      description: AppConstant.locationPermissionSettings,
      primaryCta: AppConstant.openSettings,
      destructive: false,
      onPrimaryTap: openAppSettings,
    );
  }

  /// Opens the platform screen where location can be turned on.
  /// Android → location settings. iOS → app settings (Location appears after
  /// a permission request; Privacy → Location Services is not deep-linkable).
  static Future<bool> openDeviceLocationSettings() {
    if (Platform.isAndroid) {
      return Geolocator.openLocationSettings();
    }
    return openAppSettings();
  }

  /// Prompts to enable the system Location toggle when services are off.
  static Future<bool> ensureLocationServices(BuildContext context) async {
    if (await Geolocator.isLocationServiceEnabled()) return true;
    if (!context.mounted) return false;
    await SettingActions.showConfirmSheet(
      context: context,
      title: AppConstant.locationServicesTitle,
      description: Platform.isIOS
          ? AppConstant.locationServicesSettingsIos
          : AppConstant.locationServicesSettings,
      primaryCta: AppConstant.openSettings,
      destructive: false,
      onPrimaryTap: openDeviceLocationSettings,
    );
    return Geolocator.isLocationServiceEnabled();
  }

  static Future<bool> hasPermission() async {
    return Permission.locationWhenInUse.isGranted;
  }

  /// Current coordinates when permission + services allow; otherwise null.
  static Future<FumbleLocation?> currentLocation() async {
    try {
      final permitted = await hasPermission();
      if (!permitted) {
        debugPrint('[FumbleLocation] currentLocation: permission denied');
        return null;
      }
      final servicesOn = await Geolocator.isLocationServiceEnabled();
      if (!servicesOn) {
        debugPrint(
          '[FumbleLocation] currentLocation: permission ok but GPS/services OFF',
        );
        return null;
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 10),
        ),
      );
      debugPrint(
        '[FumbleLocation] currentLocation: ok '
        '(${position.latitude}, ${position.longitude})',
      );
      return FumbleLocation.fromPosition(position);
    } catch (e) {
      debugPrint('[FumbleLocation] currentLocation: failed → $e');
      return null;
    }
  }

  /// Request permission (if needed) then return current coordinates.
  static Future<FumbleLocation?> capture(
    BuildContext context, {
    bool promptIfDenied = true,
  }) async {
    if (!context.mounted) return null;
    final allowed = promptIfDenied
        // ignore: use_build_context_synchronously — guarded by mounted above
        ? await ensurePermission(context)
        : await hasPermission();
    if (!allowed) return null;
    if (!context.mounted) return null;
    if (promptIfDenied) {
      final servicesOn = await ensureLocationServices(context);
      if (!servicesOn) return null;
    }
    return currentLocation();
  }

  /// Forward-geocodes a place label to coordinates. Null when offline
  /// or the platform geocoder has no result.
  static Future<FumbleLocation?> fromAddress(String address) async {
    final query = address.trim();
    if (query.isEmpty || query == AppConstant.enterFumbleLocation) {
      return null;
    }
    try {
      final marks = await Geocoding().locationFromAddress(query);
      if (marks.isEmpty) return null;
      final first = marks.first;
      return FumbleLocation(
        latitude: first.latitude,
        longitude: first.longitude,
      );
    } catch (_) {
      return null;
    }
  }

  /// Reverse-geocodes coordinates to a street/city label. Null when offline
  /// or the platform geocoder has no result.
  static Future<String?> placeLabel(FumbleLocation location) async {
    try {
      final marks = await Geocoding().placemarkFromCoordinates(
        location.latitude,
        location.longitude,
      );
      if (marks.isEmpty) return null;
      return labelFromPlacemark(marks.first);
    } catch (_) {
      return null;
    }
  }

  /// Builds "street, city, region" from a platform placemark.
  static String? labelFromPlacemark(Placemark p) {
    final streetParts = [
      p.subThoroughfare?.trim(),
      p.thoroughfare?.trim(),
    ].whereType<String>().where((s) => s.isNotEmpty);
    var street = streetParts.join(' ');
    if (street.isEmpty) {
      final fallback = (p.street?.trim().isNotEmpty ?? false)
          ? p.street!.trim()
          : (p.name?.trim() ?? '');
      if (fallback.isNotEmpty &&
          fallback != p.locality?.trim() &&
          !RegExp(r'^-?\d+(\.\d+)?$').hasMatch(fallback)) {
        street = fallback;
      }
    }
    final city = (p.locality?.trim().isNotEmpty ?? false)
        ? p.locality!.trim()
        : (p.subAdministrativeArea?.trim() ?? '');
    final region = p.administrativeArea?.trim() ?? '';
    final label = [
      if (street.isNotEmpty) street,
      if (city.isNotEmpty) city,
      if (region.isNotEmpty && region != city) region,
    ].join(', ');
    return label.isEmpty ? null : label;
  }
}

