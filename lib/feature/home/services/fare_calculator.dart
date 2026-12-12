import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

/// Complete breakdown of an estimated ride fare based on distance, time,
/// dynamic surge, vehicle tier, minimum fare floor, fees/tolls, and
/// carpooling discount (80% of actual fare).
class FareBreakdown {
  final double distanceKm;
  final int durationMinutes;
  final String rideType;
  final String vehicleType;
  final double baseFare;
  final double distanceFare;
  final double timeFare;
  final double surgeMultiplier;
  final String? surgeLabel;
  final double minimumFare;
  final bool minimumFareApplied;
  final double platformFee;
  final double tollFee;

  /// Full fare before any carpooling discount (rounded to nearest BDT).
  final int actualFare;

  /// Final fare to pay (80% of [actualFare] for carpooling, else [actualFare]).
  final int finalFare;

  /// Savings when `rideType == 'carpooling'`.
  final int carpoolDiscount;

  const FareBreakdown({
    required this.distanceKm,
    required this.durationMinutes,
    required this.rideType,
    required this.vehicleType,
    required this.baseFare,
    required this.distanceFare,
    required this.timeFare,
    required this.surgeMultiplier,
    required this.surgeLabel,
    required this.minimumFare,
    required this.minimumFareApplied,
    required this.platformFee,
    required this.tollFee,
    required this.actualFare,
    required this.finalFare,
    required this.carpoolDiscount,
  });

  bool get isCarpooling => rideType == 'carpooling';
}

class _TierRates {
  final double baseFare;
  final double perKmRate;
  final double perMinRate;
  final double minimumFare;
  final double avgSpeedKmH;

  const _TierRates({
    required this.baseFare,
    required this.perKmRate,
    required this.perMinRate,
    required this.minimumFare,
    required this.avgSpeedKmH,
  });
}

/// Calculates ride fares for `ride_share`, `carpooling`, and `intercity`
/// in BDT (৳) using the five core pricing factors:
/// 1. Base fare
/// 2. Distance & time (accounting for Dhaka traffic speeds)
/// 3. Dynamic pricing / surge (rush hours & late night)
/// 4. Vehicle tier & minimum fare floor
/// 5. Tolls, platform fees & promos (carpooling = 80% of actual fare)
class FareCalculator {
  FareCalculator._();

  static const Distance _geoDistance = Distance();

  static const Map<String, _TierRates> _cityRates = {
    'bike': _TierRates(
      baseFare: 30,
      perKmRate: 12,
      perMinRate: 1.5,
      minimumFare: 50,
      avgSpeedKmH: 22,
    ),
    'cng': _TierRates(
      baseFare: 50,
      perKmRate: 18,
      perMinRate: 2.5,
      minimumFare: 80,
      avgSpeedKmH: 16,
    ),
    'car': _TierRates(
      baseFare: 80,
      perKmRate: 28,
      perMinRate: 3.5,
      minimumFare: 130,
      avgSpeedKmH: 14,
    ),
  };

  static const _TierRates _intercityCarRates = _TierRates(
    baseFare: 250,
    perKmRate: 22,
    perMinRate: 2.0,
    minimumFare: 500,
    avgSpeedKmH: 48,
  );

  /// Estimates road distance in km from two [LatLng] points.
  /// Multiplies straight-line Haversine distance by a road-winding factor.
  static double estimateRoadDistanceKm(
    LatLng pickup,
    LatLng dropoff, {
    required String rideType,
  }) {
    final straightKm = _geoDistance.as(LengthUnit.Kilometer, pickup, dropoff);
    final windingFactor = rideType == 'intercity' ? 1.20 : 1.28;
    return math.max(0.5, straightKm * windingFactor);
  }

  /// Calculates a full [FareBreakdown] from [pickup] and [dropoff] coordinates.
  static FareBreakdown calculateFromPoints({
    required LatLng pickup,
    required LatLng dropoff,
    required String rideType,
    required String vehicleType,
    TimeOfDay? pickupTime,
  }) {
    final distanceKm = estimateRoadDistanceKm(
      pickup,
      dropoff,
      rideType: rideType,
    );
    return calculateFromDistance(
      distanceKm: distanceKm,
      rideType: rideType,
      vehicleType: vehicleType,
      pickupTime: pickupTime,
    );
  }

  /// Calculates a full [FareBreakdown] for a given [distanceKm].
  static FareBreakdown calculateFromDistance({
    required double distanceKm,
    required String rideType,
    required String vehicleType,
    TimeOfDay? pickupTime,
  }) {
    final normalizedRideType = rideType.trim().toLowerCase();
    final normalizedVehicle = normalizedRideType == 'intercity'
        ? 'car'
        : vehicleType.trim().toLowerCase();

    final rates = normalizedRideType == 'intercity'
        ? _intercityCarRates
        : (_cityRates[normalizedVehicle] ?? _cityRates['car']!);

    // Dynamic pricing / surge based on rush hours or late night.
    final effectiveTime = pickupTime ?? TimeOfDay.now();
    final surge = _resolveSurge(effectiveTime, normalizedRideType);

    // Slow traffic in Dhaka pushes up the time component during rush hours.
    final trafficSpeedFactor = surge.multiplier > 1.1 ? 0.78 : 1.0;
    final effectiveSpeed = rates.avgSpeedKmH * trafficSpeedFactor;
    final durationMinutes =
        ((distanceKm / effectiveSpeed) * 60).round().clamp(5, 720);

    final baseFare = rates.baseFare;
    final distanceFare = distanceKm * rates.perKmRate;
    final timeFare = durationMinutes * rates.perMinRate;

    final rawTripCost = baseFare + distanceFare + timeFare;
    final minimumFareApplied = rawTripCost < rates.minimumFare;
    final subtotalBeforeSurge = math.max(rates.minimumFare, rawTripCost);

    final surgedSubtotal = subtotalBeforeSurge * surge.multiplier;

    // Tolls & platform fee.
    final platformFee = normalizedRideType == 'intercity' ? 25.0 : 10.0;
    final tollFee = normalizedRideType == 'intercity'
        ? 50.0
        : (distanceKm >= 20 ? 30.0 : 0.0);

    final actualFare = (surgedSubtotal + platformFee + tollFee).round();

    // Carpooling fare is 80% of the actual fare.
    final isCarpooling = normalizedRideType == 'carpooling';
    final finalFare =
        isCarpooling ? (actualFare * 0.80).round() : actualFare;
    final carpoolDiscount = isCarpooling ? (actualFare - finalFare) : 0;

    return FareBreakdown(
      distanceKm: distanceKm,
      durationMinutes: durationMinutes,
      rideType: normalizedRideType,
      vehicleType: normalizedVehicle,
      baseFare: baseFare,
      distanceFare: distanceFare,
      timeFare: timeFare,
      surgeMultiplier: surge.multiplier,
      surgeLabel: surge.label,
      minimumFare: rates.minimumFare,
      minimumFareApplied: minimumFareApplied,
      platformFee: platformFee,
      tollFee: tollFee,
      actualFare: actualFare,
      finalFare: finalFare,
      carpoolDiscount: carpoolDiscount,
    );
  }

  static ({double multiplier, String? label}) _resolveSurge(
    TimeOfDay time,
    String rideType,
  ) {
    final minutes = time.hour * 60 + time.minute;

    // Morning rush: 08:00 - 10:30
    if (minutes >= 8 * 60 && minutes <= 10 * 60 + 30) {
      return (multiplier: 1.20, label: 'Morning Rush (1.2x)');
    }
    // Evening rush: 17:00 - 20:30
    if (minutes >= 17 * 60 && minutes <= 20 * 60 + 30) {
      return (multiplier: 1.25, label: 'Evening Rush (1.25x)');
    }
    // Late night: 23:00 - 05:00
    if (minutes >= 23 * 60 || minutes < 5 * 60) {
      return (multiplier: 1.15, label: 'Late Night (1.15x)');
    }

    return (multiplier: 1.0, label: null);
  }
}
