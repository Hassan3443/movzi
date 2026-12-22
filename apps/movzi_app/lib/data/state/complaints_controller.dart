import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/complaint.dart';
import '../repositories/complaint_repository.dart';
import 'providers.dart';

/// The customer's complaint list, filtered on the server.
///
/// The filter and the counts are the server's answer, not something the screen
/// works out from the page it happens to hold: a chip that counts what the app
/// has loaded would tell a customer they have two complaints when they have nine.
class ComplaintsState {
  const ComplaintsState({
    this.items = const <Complaint>[],
    this.counts = const ComplaintCounts(),
    this.filter = 'all',
    this.loading = false,
    this.hasMore = false,
    this.page = 1,
    this.error,
  });

  final List<Complaint> items;
  final ComplaintCounts counts;

  /// all | open | resolved | appealed
  final String filter;
  final bool loading;
  final bool hasMore;
  final int page;
  final Object? error;

  ComplaintsState copyWith({
    List<Complaint>? items,
    ComplaintCounts? counts,
    String? filter,
    bool? loading,
    bool? hasMore,
    int? page,
    Object? error,
    bool clearError = false,
  }) {
    return ComplaintsState(
      items: items ?? this.items,
      counts: counts ?? this.counts,
      filter: filter ?? this.filter,
      loading: loading ?? this.loading,
      hasMore: hasMore ?? this.hasMore,
      page: page ?? this.page,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class ComplaintsController extends StateNotifier<ComplaintsState> {
  ComplaintsController(this._repo) : super(const ComplaintsState()) {
    load();
  }

  final ComplaintRepository _repo;

  Future<void> load({String? filter}) async {
    final String next = filter ?? state.filter;
    state = state.copyWith(filter: next, loading: true, clearError: true);
    try {
      final ComplaintPage page = await _repo.list(state: next);
      if (!mounted) return;
      state = state.copyWith(
        items: page.items,
        counts: page.counts,
        loading: false,
        hasMore: page.hasMore,
        page: page.page,
      );
    } catch (error) {
      if (!mounted) return;
      state = state.copyWith(loading: false, error: error);
    }
  }

  Future<void> loadMore() async {
    if (!state.hasMore || state.loading) return;
    state = state.copyWith(loading: true);
    try {
      final ComplaintPage page = await _repo.list(state: state.filter, page: state.page + 1);
      if (!mounted) return;
      state = state.copyWith(
        items: <Complaint>[...state.items, ...page.items],
        counts: page.counts,
        loading: false,
        hasMore: page.hasMore,
        page: page.page,
      );
    } catch (error) {
      if (!mounted) return;
      state = state.copyWith(loading: false, error: error);
    }
  }
}

final StateNotifierProvider<ComplaintsController, ComplaintsState> complaintsProvider =
    StateNotifierProvider<ComplaintsController, ComplaintsState>(
  (Ref ref) => ComplaintsController(ref.watch(complaintRepositoryProvider)),
);

/// One complaint for the tracking screen. `autoDispose` so opening a case twice
/// reads it twice: a customer who comes back from an appeal sees the appeal.
final AutoDisposeFutureProviderFamily<ComplaintDetail, String> complaintDetailProvider =
    FutureProvider.autoDispose.family<ComplaintDetail, String>(
  (Ref ref, String jobId) => ref.watch(complaintRepositoryProvider).detail(jobId),
);
