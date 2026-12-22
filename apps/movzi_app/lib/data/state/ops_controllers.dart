import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../repositories/ops_repository.dart';
import 'providers.dart';

/// The three ops queues, each a future the screen can invalidate after a
/// decision. Kept out of the widgets so a refresh is one call and the screens
/// stay about layout.
/// The verification queue as one growing page. Same shape as the complaints
/// desk: the server owns the filter, the search and the count.
class OpsKycState {
  const OpsKycState({
    this.rows = const <KycSubmission>[],
    this.page = 0,
    this.total = 0,
    this.hasMore = false,
    this.loading = false,
    this.search = '',
    this.filter = 0,
    this.error,
  });

  final List<KycSubmission> rows;
  final int page;
  final int total;
  final bool hasMore;
  final bool loading;
  final String search;
  /// 0 all, 1 submitted, 2 approved, 3 rejected.
  final int filter;
  final Object? error;

  OpsKycState copyWith({
    List<KycSubmission>? rows,
    int? page,
    int? total,
    bool? hasMore,
    bool? loading,
    String? search,
    int? filter,
    Object? error,
    bool clearError = false,
  }) {
    return OpsKycState(
      rows: rows ?? this.rows,
      page: page ?? this.page,
      total: total ?? this.total,
      hasMore: hasMore ?? this.hasMore,
      loading: loading ?? this.loading,
      search: search ?? this.search,
      filter: filter ?? this.filter,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class OpsKycController extends StateNotifier<OpsKycState> {
  OpsKycController(this._ref) : super(const OpsKycState()) {
    load();
  }

  final Ref _ref;

  /// Rows per page. A desk sets this to 20, 50 or 100; a phone leaves it at 20
  /// and asks for more as it reads.
  int pageSize = 20;

  Future<void> setPageSize(int size) async {
    if (size == pageSize) return;
    pageSize = size;
    await load();
  }

  OpsRepository get _repo => _ref.read(opsRepositoryProvider);

  static String _statusFor(int filter) =>
      switch (filter) { 1 => 'submitted', 2 => 'approved', 3 => 'rejected', _ => 'all' };

  Future<void> load({String? search, int? filter}) async {
    final String nextSearch = search ?? state.search;
    final int nextFilter = filter ?? state.filter;
    state = state.copyWith(
      loading: true,
      search: nextSearch,
      filter: nextFilter,
      clearError: true,
    );
    try {
      final OpsPage<KycSubmission> page = await _repo.kycQueue(
        pageSize: pageSize,
        status: _statusFor(nextFilter),
        page: 1,
        search: nextSearch,
      );
      state = state.copyWith(
        rows: page.items,
        page: 1,
        total: page.total,
        hasMore: page.hasMore,
        loading: false,
      );
    } catch (error) {
      state = state.copyWith(loading: false, error: error);
    }
  }

  Future<void> loadMore() async {
    if (state.loading || !state.hasMore) return;
    state = state.copyWith(loading: true, clearError: true);
    try {
      final OpsPage<KycSubmission> next = await _repo.kycQueue(
        pageSize: pageSize,
        status: _statusFor(state.filter),
        page: state.page + 1,
        search: state.search,
      );
      state = state.copyWith(
        rows: <KycSubmission>[...state.rows, ...next.items],
        page: next.page,
        total: next.total,
        hasMore: next.hasMore,
        loading: false,
      );
    } catch (error) {
      state = state.copyWith(loading: false, error: error);
    }
  }
}

final StateNotifierProvider<OpsKycController, OpsKycState> opsKycProvider =
    StateNotifierProvider<OpsKycController, OpsKycState>((Ref ref) {
  return OpsKycController(ref);
});

/// The complaint queue as one growing page, filtered and searched on the server.
class OpsDisputesState {
  const OpsDisputesState({
    this.rows = const <DisputeRow>[],
    this.page = 0,
    this.total = 0,
    this.hasMore = false,
    this.loading = false,
    this.search = '',
    this.filter = 0,
    this.mine = 'all',
    this.error,
  });

  final List<DisputeRow> rows;
  final int page;
  final int total;
  final bool hasMore;
  final bool loading;
  final String search;
  /// 0 all, 1 open, 2 resolved.
  final int filter;

  /// all | mine | unassigned: whose cases the desk is looking at.
  final String mine;
  final Object? error;

  OpsDisputesState copyWith({
    List<DisputeRow>? rows,
    int? page,
    int? total,
    bool? hasMore,
    bool? loading,
    String? search,
    int? filter,
    String? mine,
    Object? error,
    bool clearError = false,
  }) {
    return OpsDisputesState(
      rows: rows ?? this.rows,
      page: page ?? this.page,
      total: total ?? this.total,
      hasMore: hasMore ?? this.hasMore,
      loading: loading ?? this.loading,
      search: search ?? this.search,
      filter: filter ?? this.filter,
      mine: mine ?? this.mine,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class OpsDisputesController extends StateNotifier<OpsDisputesState> {
  OpsDisputesController(this._ref) : super(const OpsDisputesState()) {
    load();
  }

  final Ref _ref;

  /// Rows per page. A desk sets this to 20, 50 or 100; a phone leaves it at 20
  /// and asks for more as it reads.
  int pageSize = 20;

  Future<void> setPageSize(int size) async {
    if (size == pageSize) return;
    pageSize = size;
    await load();
  }

  OpsRepository get _repo => _ref.read(opsRepositoryProvider);

  static String _stateFor(int filter) =>
      switch (filter) { 1 => 'open', 2 => 'resolved', _ => 'all' };

  Future<void> load({String? search, int? filter, String? mine}) async {
    final String nextSearch = search ?? state.search;
    final int nextFilter = filter ?? state.filter;
    final String nextMine = mine ?? state.mine;
    state = state.copyWith(
      loading: true,
      search: nextSearch,
      filter: nextFilter,
      mine: nextMine,
      clearError: true,
    );
    try {
      final OpsPage<DisputeRow> page = await _repo.disputes(
        pageSize: pageSize,
        state: _stateFor(nextFilter),
        page: 1,
        search: nextSearch,
        mine: nextMine,
      );
      state = state.copyWith(
        rows: page.items,
        page: 1,
        total: page.total,
        hasMore: page.hasMore,
        loading: false,
      );
    } catch (error) {
      state = state.copyWith(loading: false, error: error);
    }
  }

  Future<void> loadMore() async {
    if (state.loading || !state.hasMore) return;
    state = state.copyWith(loading: true, clearError: true);
    try {
      final OpsPage<DisputeRow> next = await _repo.disputes(
        pageSize: pageSize,
        state: _stateFor(state.filter),
        page: state.page + 1,
        search: state.search,
      );
      state = state.copyWith(
        rows: <DisputeRow>[...state.rows, ...next.items],
        page: next.page,
        total: next.total,
        hasMore: next.hasMore,
        loading: false,
      );
    } catch (error) {
      state = state.copyWith(loading: false, error: error);
    }
  }
}

final StateNotifierProvider<OpsDisputesController, OpsDisputesState> opsDisputesProvider =
    StateNotifierProvider<OpsDisputesController, OpsDisputesState>((Ref ref) {
  return OpsDisputesController(ref);
});

/// The returns board as one growing page, with the waiting/back counts the
/// server keeps for the whole board.
class OpsReturnsState {
  const OpsReturnsState({
    this.rows = const <ReturnRow>[],
    this.page = 0,
    this.total = 0,
    this.open = 0,
    this.closed = 0,
    this.hasMore = false,
    this.loading = false,
    this.search = '',
    this.filter = 0,
    this.error,
  });

  final List<ReturnRow> rows;
  final int page;
  final int total;
  final int open;
  final int closed;
  final bool hasMore;
  final bool loading;
  final String search;
  /// 0 all, 1 waiting, 2 returned.
  final int filter;
  final Object? error;

  OpsReturnsState copyWith({
    List<ReturnRow>? rows,
    int? page,
    int? total,
    int? open,
    int? closed,
    bool? hasMore,
    bool? loading,
    String? search,
    int? filter,
    Object? error,
    bool clearError = false,
  }) {
    return OpsReturnsState(
      rows: rows ?? this.rows,
      page: page ?? this.page,
      total: total ?? this.total,
      open: open ?? this.open,
      closed: closed ?? this.closed,
      hasMore: hasMore ?? this.hasMore,
      loading: loading ?? this.loading,
      search: search ?? this.search,
      filter: filter ?? this.filter,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class OpsReturnsController extends StateNotifier<OpsReturnsState> {
  OpsReturnsController(this._ref) : super(const OpsReturnsState()) {
    load();
  }

  final Ref _ref;

  /// Rows per page. A desk sets this to 20, 50 or 100; a phone leaves it at 20
  /// and asks for more as it reads.
  int pageSize = 20;

  Future<void> setPageSize(int size) async {
    if (size == pageSize) return;
    pageSize = size;
    await load();
  }

  OpsRepository get _repo => _ref.read(opsRepositoryProvider);

  static String _statusFor(int filter) =>
      switch (filter) { 1 => 'open', 2 => 'closed', _ => 'all' };

  Future<void> load({String? search, int? filter}) async {
    final String nextSearch = search ?? state.search;
    final int nextFilter = filter ?? state.filter;
    state = state.copyWith(
      loading: true,
      search: nextSearch,
      filter: nextFilter,
      clearError: true,
    );
    try {
      final OpsPage<ReturnRow> page = await _repo.returns(
        pageSize: pageSize,
        status: _statusFor(nextFilter),
        page: 1,
        search: nextSearch,
      );
      state = state.copyWith(
        rows: page.items,
        page: 1,
        total: page.total,
        open: page.counts['open'] ?? 0,
        closed: page.counts['closed'] ?? 0,
        hasMore: page.hasMore,
        loading: false,
      );
    } catch (error) {
      state = state.copyWith(loading: false, error: error);
    }
  }

  Future<void> loadMore() async {
    if (state.loading || !state.hasMore) return;
    state = state.copyWith(loading: true, clearError: true);
    try {
      final OpsPage<ReturnRow> next = await _repo.returns(
        pageSize: pageSize,
        status: _statusFor(state.filter),
        page: state.page + 1,
        search: state.search,
      );
      state = state.copyWith(
        rows: <ReturnRow>[...state.rows, ...next.items],
        page: next.page,
        total: next.total,
        open: next.counts['open'] ?? state.open,
        closed: next.counts['closed'] ?? state.closed,
        hasMore: next.hasMore,
        loading: false,
      );
    } catch (error) {
      state = state.copyWith(loading: false, error: error);
    }
  }
}

final StateNotifierProvider<OpsReturnsController, OpsReturnsState> opsReturnsProvider =
    StateNotifierProvider<OpsReturnsController, OpsReturnsState>((Ref ref) {
  return OpsReturnsController(ref);
});

/// The appeal queue as one growing page: the desk loads twenty, then twenty
/// more, and the counts it shows are the server's own.
class OpsAppealsState {
  const OpsAppealsState({
    this.rows = const <OpsAppeal>[],
    this.page = 0,
    this.total = 0,
    this.hasMore = false,
    this.loading = false,
    this.search = '',
    this.status = 'open',
    this.error,
  });

  final List<OpsAppeal> rows;
  final int page;
  final int total;
  final bool hasMore;
  final bool loading;
  final String search;
  final String status;
  final Object? error;

  OpsAppealsState copyWith({
    List<OpsAppeal>? rows,
    int? page,
    int? total,
    bool? hasMore,
    bool? loading,
    String? search,
    String? status,
    Object? error,
    bool clearError = false,
  }) {
    return OpsAppealsState(
      rows: rows ?? this.rows,
      page: page ?? this.page,
      total: total ?? this.total,
      hasMore: hasMore ?? this.hasMore,
      loading: loading ?? this.loading,
      search: search ?? this.search,
      status: status ?? this.status,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class OpsAppealsController extends StateNotifier<OpsAppealsState> {
  OpsAppealsController(this._ref) : super(const OpsAppealsState()) {
    load();
  }

  final Ref _ref;

  /// Rows per page. A desk sets this to 20, 50 or 100; a phone leaves it at 20
  /// and asks for more as it reads.
  int pageSize = 20;

  Future<void> setPageSize(int size) async {
    if (size == pageSize) return;
    pageSize = size;
    await load();
  }

  OpsRepository get _repo => _ref.read(opsRepositoryProvider);

  /// First page, and the one a new search or filter starts from.
  Future<void> load({String? search, String? status}) async {
    final String nextSearch = search ?? state.search;
    final String nextStatus = status ?? state.status;
    state = state.copyWith(
      loading: true,
      search: nextSearch,
      status: nextStatus,
      clearError: true,
    );
    try {
      final OpsPage<OpsAppeal> page = await _repo.appeals(
        pageSize: pageSize,
        status: nextStatus,
        page: 1,
        search: nextSearch,
      );
      state = state.copyWith(
        rows: page.items,
        page: 1,
        total: page.total,
        hasMore: page.hasMore,
        loading: false,
      );
    } catch (error) {
      state = state.copyWith(loading: false, error: error);
    }
  }

  /// The next twenty, appended. A load-more that quietly replaced the list
  /// would lose what the desk had already read.
  Future<void> loadMore() async {
    if (state.loading || !state.hasMore) return;
    state = state.copyWith(loading: true, clearError: true);
    try {
      final OpsPage<OpsAppeal> next = await _repo.appeals(
        pageSize: pageSize,
        status: state.status,
        page: state.page + 1,
        search: state.search,
      );
      final OpsPage<OpsAppeal> merged = OpsPage<OpsAppeal>(
        items: state.rows,
        page: state.page,
        pageSize: next.pageSize,
        total: state.total,
        pages: next.pages,
        hasMore: state.hasMore,
      ).append(next);
      state = state.copyWith(
        rows: merged.items,
        page: merged.page,
        total: merged.total,
        hasMore: merged.hasMore,
        loading: false,
      );
    } catch (error) {
      state = state.copyWith(loading: false, error: error);
    }
  }
}

final StateNotifierProvider<OpsAppealsController, OpsAppealsState> opsAppealsProvider =
    StateNotifierProvider<OpsAppealsController, OpsAppealsState>((Ref ref) {
  return OpsAppealsController(ref);
});
