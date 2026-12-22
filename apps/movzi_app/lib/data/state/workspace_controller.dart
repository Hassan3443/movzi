import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/business.dart';
import '../repositories/business_repository.dart';
import 'providers.dart';
import 'session_controller.dart';

/// Which workspace the person is working in.
///
/// The active workspace is a choice, not a fact about the account: a person may
/// be an owner in one company and a dispatcher in another, and the app has to
/// remember which one they last used. It is stored per phone number, so two
/// accounts on one device do not inherit each other's company.
class WorkspaceState {
  const WorkspaceState({
    this.status = WorkspaceStatus.booting,
    this.personalName = '',
    this.personalPhone = '',
    this.businesses = const <BusinessWorkspace>[],
    this.activeOrganizationId,
    this.invitations = const <MyInvitation>[],
    this.error,
  });

  final WorkspaceStatus status;
  final String personalName;
  final String personalPhone;
  final List<BusinessWorkspace> businesses;
  final String? activeOrganizationId;
  final List<MyInvitation> invitations;
  final Object? error;

  bool get isBusiness {
    if (activeOrganizationId == null) return false;
    return active != null;
  }

  BusinessWorkspace? get active {
    for (final BusinessWorkspace w in businesses) {
      if (w.organizationId == activeOrganizationId) return w;
    }
    return null;
  }

  bool get hasBusinesses => businesses.isNotEmpty;

  WorkspaceState copyWith({
    WorkspaceStatus? status,
    String? personalName,
    String? personalPhone,
    List<BusinessWorkspace>? businesses,
    String? activeOrganizationId,
    List<MyInvitation>? invitations,
    Object? error,
    bool clearActive = false,
    bool clearError = false,
  }) {
    return WorkspaceState(
      status: status ?? this.status,
      personalName: personalName ?? this.personalName,
      personalPhone: personalPhone ?? this.personalPhone,
      businesses: businesses ?? this.businesses,
      activeOrganizationId:
          clearActive ? null : (activeOrganizationId ?? this.activeOrganizationId),
      invitations: invitations ?? this.invitations,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

enum WorkspaceStatus { booting, ready, failed }

class WorkspaceController extends StateNotifier<WorkspaceState> {
  WorkspaceController({required BusinessRepository business, required this.ownerKey})
      : _business = business,
        super(const WorkspaceState());

  final BusinessRepository _business;

  /// The phone of the signed-in person: the key the chosen workspace is kept
  /// under, so switching accounts never carries a company across.
  final String ownerKey;

  String get _storageKey => 'movzi.workspace.$ownerKey';

  Future<void> load() async {
    state = state.copyWith(status: WorkspaceStatus.booting, clearError: true);
    try {
      final WorkspaceList list = await _business.workspaces();
      final MyInvitations mine = await _business.invitations();
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? stored = prefs.getString(_storageKey);
      // A stored company that this person is no longer in is dropped here rather
      // than shown and then refused by the server: a revoked membership must not
      // leave the app pointed at a company it cannot read.
      String? active = stored;
      if (active != null && !list.businesses.any((BusinessWorkspace w) => w.organizationId == active)) {
        active = null;
        await prefs.remove(_storageKey);
      }
      state = WorkspaceState(
        status: WorkspaceStatus.ready,
        personalName: list.personalName,
        personalPhone: list.personalPhone,
        businesses: list.businesses,
        activeOrganizationId: active,
        invitations: mine.items,
      );
    } catch (error) {
      state = state.copyWith(status: WorkspaceStatus.failed, error: error);
    }
  }

  /// Switch to a company, or back to the personal account with a null id.
  ///
  /// Everything the previous workspace put in memory is dropped by [load]: the
  /// screens key off the active organization id, so nothing from the company a
  /// person just left can be read while the next one loads.
  Future<void> select(String? organizationId) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    if (organizationId == null) {
      await prefs.remove(_storageKey);
      state = state.copyWith(clearActive: true);
      return;
    }
    if (!state.businesses.any((BusinessWorkspace w) => w.organizationId == organizationId)) {
      throw StateError('Not a workspace of this account');
    }
    await prefs.setString(_storageKey, organizationId);
    state = state.copyWith(activeOrganizationId: organizationId);
  }

  Future<BusinessWorkspace> createOrganization({
    required String name,
    required String category,
    String? governorate,
    String? area,
    String? address,
    String? branchName,
    String? contactName,
    String? contactPhone,
    String? email,
    String? monthlyVolume,
    List<String> cargoCategories = const <String>[],
    int? branchesDeclared,
  }) async {
    final BusinessWorkspace created = await _business.createOrganization(
      name: name,
      category: category,
      governorate: governorate,
      area: area,
      address: address,
      branchName: branchName,
      contactName: contactName,
      contactPhone: contactPhone,
      email: email,
      monthlyVolume: monthlyVolume,
      cargoCategories: cargoCategories,
      branchesDeclared: branchesDeclared,
    );
    await load();
    await select(created.organizationId);
    return created;
  }

  Future<void> acceptInvitation(String invitationId) async {
    final BusinessWorkspace joined = await _business.acceptInvitation(invitationId);
    await load();
    await select(joined.organizationId);
  }

  Future<void> rejectInvitation(String invitationId) async {
    await _business.rejectInvitation(invitationId);
    await load();
  }

  /// Refresh the list without touching the active choice: used when a company is
  /// renamed or a role changes underneath the person.
  Future<void> refresh() async {
    try {
      final WorkspaceList list = await _business.workspaces();
      state = state.copyWith(businesses: list.businesses);
    } catch (_) {
      // A refresh that fails leaves the last known answer in place: the screens
      // still show what the server last said rather than an empty workspace.
    }
  }
}

/// The controller for the signed-in person. Rebuilt when the account changes,
/// which is what keeps one person's workspace out of another's.
final workspaceControllerProvider =
    StateNotifierProvider<WorkspaceController, WorkspaceState>((Ref ref) {
  final controller = WorkspaceController(
    business: ref.watch(businessRepositoryProvider),
    ownerKey: ref.watch(activePhoneProvider),
  );
  unawaited(controller.load());
  return controller;
});

/// The signed-in person's phone, as a provider so the workspace key follows the
/// account without the controller reaching into the session itself.
final activePhoneProvider = Provider<String>((Ref ref) {
  final session = ref.watch(sessionProvider);
  return session.user?.phone ?? 'anonymous';
});
