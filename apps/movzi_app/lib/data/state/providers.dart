import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/env.dart';
import '../api/api_client.dart';
import '../local/location_service.dart';
import '../local/offline_queue.dart';
import '../local/session_store.dart';
import '../repositories/auth_repository.dart';
import '../repositories/driver_repository.dart';
import '../repositories/ops_repository.dart';
import '../repositories/complaint_repository.dart';
import '../repositories/job_repository.dart';
import '../repositories/quote_repository.dart';
import '../repositories/business_repository.dart';
import 'sync_service.dart';

/// Holds the bearer token for [ApiClient]. A mutable box rather than provider
/// state, because the client must read the *current* token on every request
/// without the whole widget tree rebuilding at sign-in.
class TokenHolder {
  String? token;
  void set(String? value) => token = value;
  void clear() => token = null;
}

final Provider<TokenHolder> tokenHolderProvider = Provider<TokenHolder>((Ref ref) => TokenHolder());

final Provider<SessionStore> sessionStoreProvider =
    Provider<SessionStore>((Ref ref) => SessionStore());

final unreachableProvider = StateProvider<bool>((ref) => false);

final Provider<ApiClient> apiClientProvider = Provider<ApiClient>((Ref ref) {
  final TokenHolder holder = ref.watch(tokenHolderProvider);
  final offline = ref.read(unreachableProvider.notifier);
  final ApiClient client = ApiClient(
    onConnection: (reachable) => offline.state = !reachable,
    baseUrl: Env.apiBaseUrl,
    token: () => holder.token,
  );
  ref.onDispose(client.close);
  return client;
});

final Provider<AuthRepository> authRepositoryProvider = Provider<AuthRepository>(
  (Ref ref) => AuthRepository(ref.watch(apiClientProvider)),
);

final Provider<QuoteRepository> quoteRepositoryProvider =
    Provider<QuoteRepository>((Ref ref) => QuoteRepository(ref.watch(apiClientProvider)));

final Provider<JobRepository> jobRepositoryProvider =
    Provider<JobRepository>((Ref ref) => JobRepository(ref.watch(apiClientProvider)));

final Provider<ComplaintRepository> complaintRepositoryProvider =
    Provider<ComplaintRepository>((Ref ref) => ComplaintRepository(ref.watch(apiClientProvider)));

final Provider<BusinessRepository> businessRepositoryProvider =
    Provider<BusinessRepository>((Ref ref) => BusinessRepository(ref.watch(apiClientProvider)));

final Provider<OpsRepository> opsRepositoryProvider =
    Provider<OpsRepository>((Ref ref) => OpsRepository(ref.watch(apiClientProvider)));

final Provider<DriverRepository> driverRepositoryProvider =
    Provider<DriverRepository>((Ref ref) => DriverRepository(ref.watch(apiClientProvider)));

final Provider<OfflineQueue> offlineQueueProvider =
    Provider<OfflineQueue>((Ref ref) => OfflineQueue());

final Provider<LocationService> locationServiceProvider =
    Provider<LocationService>((Ref ref) => const LocationService());

final Provider<SyncService> syncServiceProvider = Provider<SyncService>((Ref ref) {
  return SyncService(
    jobs: ref.watch(jobRepositoryProvider),
    queue: ref.watch(offlineQueueProvider),
  );
});

/// The chosen UI language. `null` means "follow the device", which the app
/// resolves to Arabic because Arabic is the default locale.
class LocaleController extends StateNotifier<Locale?> {
  LocaleController(this._store) : super(null) {
    _restore();
  }

  final SessionStore _store;

  Future<void> _restore() async {
    final String? code = await _store.loadLocale();
    if (code == null || code.isEmpty) {
      return;
    }
    state = Locale(code);
  }

  Future<void> setLanguage(String languageCode) async {
    state = Locale(languageCode);
    await _store.saveLocale(languageCode);
  }

  Future<void> followDevice() async {
    state = null;
    await _store.saveLocale('');
  }
}

final StateNotifierProvider<LocaleController, Locale?> localeProvider =
    StateNotifierProvider<LocaleController, Locale?>(
  (Ref ref) => LocaleController(ref.watch(sessionStoreProvider)),
);
