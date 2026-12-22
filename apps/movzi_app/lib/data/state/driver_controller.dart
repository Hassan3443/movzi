import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatting/cairo_date.dart';
import '../api/api_exception.dart';
import '../models/driver_areas.dart';
import '../models/driver_profile.dart';
import '../models/requests.dart';
import '../models/wallet.dart';
import '../models/zone.dart';
import '../repositories/driver_repository.dart';
import 'providers.dart';
import 'session_controller.dart';
import 'zones_controller.dart';

/// The driver's own profile: KYC state, vehicle, availability. Loaded once at
/// sign-in and kept, because the feed and the active job both depend on it.
class DriverProfileController extends StateNotifier<AsyncValue<DriverProfile>> {
  DriverProfileController(this._drivers) : super(const AsyncValue<DriverProfile>.loading()) {
    load();
  }

  final DriverRepository _drivers;

  Future<bool> load() async {
    if (!state.hasValue) {
      state = const AsyncValue<DriverProfile>.loading();
    }
    try {
      state = AsyncValue<DriverProfile>.data(await _drivers.profile());
      return true;
    } on ApiException catch (error, stack) {
      if (!state.hasValue) {
        state = AsyncValue<DriverProfile>.error(error, stack);
      }
      return false;
    }
  }

  Future<bool> setAvailability({required bool available, required String zoneId}) async {
    try {
      final DriverProfile updated =
          await _drivers.setAvailability(available: available, zoneId: zoneId);
      state = AsyncValue<DriverProfile>.data(updated);
      return true;
    } on ApiException {
      return false;
    }
  }

  Future<bool> updateProfile({String? vehicleCode, String? plate, String? photoUrl}) async {
    try {
      final DriverProfile updated = await _drivers.updateProfile(
        DriverProfilePatch(vehicleCode: vehicleCode, plate: plate, photoUrl: photoUrl),
      );
      state = AsyncValue<DriverProfile>.data(updated);
      return true;
    } on ApiException catch (error, stack) {
      state = AsyncValue<DriverProfile>.error(error, stack);
      return false;
    }
  }

  Future<bool> submitKyc({
    String? idFrontPath,
    String? idBackPath,
    String? licencePath,
    String? registrationPath,
    String? vehiclePhotoPath,
    required String vehicleCode,
    required String plate,
  }) async {
    try {
      final DriverProfile updated = await _drivers.submitKyc(
        idFrontPath: idFrontPath,
        idBackPath: idBackPath,
        licencePath: licencePath,
        registrationPath: registrationPath,
        vehiclePhotoPath: vehiclePhotoPath,
        vehicleCode: vehicleCode,
        plate: plate,
      );
      state = AsyncValue<DriverProfile>.data(updated);
      return true;
    } on ApiException {
      return false;
    }
  }
}

final StateNotifierProvider<DriverProfileController, AsyncValue<DriverProfile>>
    driverProfileProvider =
    StateNotifierProvider<DriverProfileController, AsyncValue<DriverProfile>>((Ref ref) {
  return DriverProfileController(ref.watch(driverRepositoryProvider));
});

/// The driver's working areas. A FutureProvider so the account screen can show
/// the current answer on its row and the preferences screen can edit it.
final FutureProvider<DriverAreas> driverAreasProvider = FutureProvider<DriverAreas>((Ref ref) async {
  return ref.watch(driverRepositoryProvider).areas();
});

final FutureProvider<PayoutInfo> payoutsProvider = FutureProvider<PayoutInfo>((Ref ref) async {
  return ref.watch(driverRepositoryProvider).payouts();
});

final FutureProvider<Wallet> walletProvider = FutureProvider<Wallet>((Ref ref) async {
  return ref.watch(driverRepositoryProvider).wallet();
});

enum EarningsPeriod { today, week, month }

extension EarningsPeriodX on EarningsPeriod {
  (DateTime, DateTime) range(DateTime now) {
    final DateTime end = now.toUtc();
    final local = CairoDate.toCairo(end);
    final today = DateTime.utc(local.year, local.month, local.day);
    final midnight = switch (this) {
      EarningsPeriod.today => today,
      EarningsPeriod.week => today.subtract(const Duration(days: 6)),
      EarningsPeriod.month => DateTime.utc(local.year, local.month),
    };
    // Probe before local midnight to use the correct side of a DST change.
    final hours = CairoDate.offsetHoursAt(midnight.subtract(const Duration(hours: 3)));
    return (midnight.subtract(Duration(hours: hours)), end);
  }
}

final StateProvider<EarningsPeriod> earningsPeriodProvider =
    StateProvider<EarningsPeriod>((Ref ref) => EarningsPeriod.week);

/// Today's earnings, on Cairo's own day boundary. The home summary reads this
/// rather than counting the moves it happens to have loaded: a driver who did
/// ten loads and can see three must still be told ten.
final FutureProvider<Earnings> todayEarningsProvider = FutureProvider<Earnings>((Ref ref) async {
  final (DateTime from, DateTime to) = EarningsPeriod.today.range(DateTime.now());
  return ref.watch(driverRepositoryProvider).earnings(from: from, to: to);
});

final FutureProvider<Earnings> earningsProvider = FutureProvider<Earnings>((Ref ref) async {
  final EarningsPeriod period = ref.watch(earningsPeriodProvider);
  final (DateTime from, DateTime to) = period.range(DateTime.now());
  return ref.watch(driverRepositoryProvider).earnings(from: from, to: to);
});

/// Convenience for the driver app's header: the zone name for the profile's
/// zoneId, resolved from the same zone list the pickers use.
final Provider<Zone?> driverZoneProvider = Provider<Zone?>((Ref ref) {
  final AsyncValue<List<Zone>> zones = ref.watch(zonesProvider);
  final DriverProfile? profile = ref.watch(driverProfileProvider).valueOrNull;
  final String? zoneId = profile?.zoneId;
  if (zoneId == null) {
    return null;
  }
  final List<Zone> list = zones.valueOrNull ?? const <Zone>[];
  for (final Zone zone in list) {
    if (zone.id == zoneId) {
      return zone;
    }
  }
  return null;
});

/// True when the signed-in driver may take loads. Everything in the driver
/// app that mutates hangs off this, so an unapproved driver sees the KYC
/// screen rather than a feed that would fail on every tap.
final Provider<bool> driverApprovedProvider = Provider<bool>((Ref ref) {
  final DriverProfile? profile = ref.watch(driverProfileProvider).valueOrNull;
  return profile?.canTakeJobs ?? false;
});

/// The signed-in user's phone, for the driver header when the profile has no
/// name yet.
final Provider<String> driverDisplayNameProvider = Provider<String>((Ref ref) {
  return ref.watch(currentUserProvider)?.displayName ?? '';
});
