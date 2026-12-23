import '../api/api_client.dart';
import '../models/business.dart';
import '../models/json_utils.dart';

/// The MOVZI Business API, one method per endpoint.
///
/// The organization id is always in the path and never in the body: the server
/// answers 404 for a company the caller is not in, so a wrong id cannot become a
/// wrong company. Nothing here decides a permission; it only carries what the
/// server said.
class BusinessRepository {
  BusinessRepository(this._api);

  final ApiClient _api;

  static const String _base = '/business';

  Future<WorkspaceList> workspaces() async =>
      WorkspaceList.fromJson(await _api.get('$_base/workspaces'));

  Future<MyInvitations> invitations() async => MyInvitations.fromJson(
        await _api.get('$_base/invitations'),
      );

  Future<BusinessWorkspace> acceptInvitation(String invitationId) async {
    final Map<String, Object?> json =
        await _api.post('$_base/invitations/$invitationId/accept');
    return BusinessWorkspace.fromJson(readMap(json['organization']));
  }

  Future<void> rejectInvitation(String invitationId) async {
    await _api.post('$_base/invitations/$invitationId/reject');
  }

  /// Business onboarding: one request, one transaction on the server, and the
  /// same company back if the person taps twice.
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
    final Map<String, Object?> json = await _api.post(
      '$_base/organizations',
      idempotencyKey: ApiClient.newIdempotencyKey(),
      body: withoutNulls(<String, Object?>{
        'name': name,
        'category': category,
        if (governorate?.trim().isNotEmpty == true) 'governorate': governorate!.trim(),
        if (area?.trim().isNotEmpty == true) 'area': area!.trim(),
        if (address?.trim().isNotEmpty == true) 'address': address!.trim(),
        if (branchName?.trim().isNotEmpty == true) 'branchName': branchName!.trim(),
        if (contactName?.trim().isNotEmpty == true) 'contactName': contactName!.trim(),
        if (contactPhone?.trim().isNotEmpty == true) 'contactPhone': contactPhone!.trim(),
        if (email?.trim().isNotEmpty == true) 'email': email!.trim(),
        if (monthlyVolume?.trim().isNotEmpty == true) 'monthlyVolume': monthlyVolume!.trim(),
        'cargoCategories': cargoCategories.isEmpty ? null : cargoCategories,
        'branchesDeclared': branchesDeclared,
      }),
    );
    return BusinessWorkspace.fromJson(readMap(json['organization']));
  }

  Future<BusinessWorkspace> organization(String orgId) async {
    final Map<String, Object?> json = await _api.get('$_base/organizations/$orgId');
    return BusinessWorkspace.fromJson(readMap(json['organization']));
  }

  Future<List<OrgBranch>> branches(String orgId, {bool includeArchived = false}) async {
    final Map<String, Object?> json = await _api.get(
      '$_base/organizations/$orgId/branches',
      query: <String, String>{if (includeArchived) 'includeArchived': 'true'},
    );
    return readMapList(json['branches']).map(OrgBranch.fromJson).toList();
  }

  Future<OrgBranch> addBranch(String orgId, Map<String, Object?> body) async {
    final Map<String, Object?> json =
        await _api.post('$_base/organizations/$orgId/branches', body: body);
    return OrgBranch.fromJson(readMap(json['branch']));
  }

  Future<OrgBranch> updateBranch(String orgId, String branchId, Map<String, Object?> body) async {
    final Map<String, Object?> json =
        await _api.patch('$_base/organizations/$orgId/branches/$branchId', body: body);
    return OrgBranch.fromJson(readMap(json['branch']));
  }

  Future<OrgBranch> archiveBranch(String orgId, String branchId) async {
    final Map<String, Object?> json = await _api
        .post('$_base/organizations/$orgId/branches/$branchId/archive');
    return OrgBranch.fromJson(readMap(json['branch']));
  }

  Future<OrgBranch> preferBranch(String orgId, String branchId) async {
    final Map<String, Object?> json =
        await _api.post('$_base/organizations/$orgId/branches/$branchId/prefer');
    return OrgBranch.fromJson(readMap(json['branch']));
  }

  Future<List<BusinessCustomer>> customers(String orgId, {String? search}) async {
    final Map<String, Object?> json = await _api.get(
      '$_base/organizations/$orgId/customers',
      query: <String, String>{if (search != null && search.isNotEmpty) 'q': search},
    );
    return readMapList(json['customers']).map(BusinessCustomer.fromJson).toList();
  }

  Future<BusinessCustomer> addCustomer(String orgId, Map<String, Object?> body) async {
    final Map<String, Object?> json =
        await _api.post('$_base/organizations/$orgId/customers', body: body);
    return BusinessCustomer.fromJson(readMap(json['customer']));
  }

  Future<BusinessCustomer> archiveCustomer(String orgId, String customerId) async {
    final Map<String, Object?> json =
        await _api.post('$_base/organizations/$orgId/customers/$customerId/archive');
    return BusinessCustomer.fromJson(readMap(json['customer']));
  }

  Future<List<ShipmentTemplate>> templates(String orgId) async {
    final Map<String, Object?> json = await _api.get('$_base/organizations/$orgId/templates');
    return readMapList(json['templates']).map(ShipmentTemplate.fromJson).toList();
  }

  Future<ShipmentTemplate> addTemplate(String orgId, Map<String, Object?> body) async {
    final Map<String, Object?> json =
        await _api.post('$_base/organizations/$orgId/templates', body: body);
    return ShipmentTemplate.fromJson(readMap(json['template']));
  }

  Future<ShipmentTemplate> duplicateTemplate(String orgId, String templateId) async {
    final Map<String, Object?> json =
        await _api.post('$_base/organizations/$orgId/templates/$templateId/duplicate');
    return ShipmentTemplate.fromJson(readMap(json['template']));
  }

  Future<ShipmentTemplate> archiveTemplate(String orgId, String templateId) async {
    final Map<String, Object?> json =
        await _api.post('$_base/organizations/$orgId/templates/$templateId/archive');
    return ShipmentTemplate.fromJson(readMap(json['template']));
  }

  Future<ShipmentTemplate> templateFromShipment(
    String orgId,
    String jobId,
    String name,
  ) async {
    final Map<String, Object?> json = await _api.post(
      '$_base/organizations/$orgId/templates/from-shipment/$jobId',
      body: <String, Object?>{'name': name},
    );
    return ShipmentTemplate.fromJson(readMap(json['template']));
  }

  Future<ShipmentPage> shipments(
    String orgId, {
    String? status,
    String? from,
    String? to,
    String? branchId,
    String? createdBy,
    String? search,
    String? cursor,
    int limit = 20,
  }) async {
    final Map<String, Object?> json = await _api.get(
      '$_base/organizations/$orgId/shipments',
      query: <String, String>{
        'limit': '$limit',
        if (status != null && status.isNotEmpty) 'status': status,
        if (from != null) 'from': from,
        if (to != null) 'to': to,
        if (branchId != null && branchId.isNotEmpty) 'branchId': branchId,
        if (createdBy != null && createdBy.isNotEmpty) 'createdBy': createdBy,
        if (search != null && search.isNotEmpty) 'q': search,
        if (cursor != null && cursor.isNotEmpty) 'cursor': cursor,
      },
    );
    return ShipmentPage.fromJson(json);
  }

  Future<BusinessShipment> shipment(String orgId, String jobId) async {
    final Map<String, Object?> json =
        await _api.get('$_base/organizations/$orgId/shipments/$jobId');
    return BusinessShipment.fromJson(readMap(json['shipment']));
  }

  Future<BusinessShipment> book(
    String orgId, {
    required String quoteId,
    required String locationId,
    required String receiverName,
    required String receiverPhone,
    String paymentMethod = 'online',
    String paymentResponsibility = 'recipient',
    String? orderRef,
    String? driverInstructions,
    String? internalNotes,
    String? customerId,
    bool saveCustomer = false,
    String? saveAsTemplateName,
  }) async {
    final Map<String, Object?> json = await _api.post(
      '$_base/organizations/$orgId/shipments',
      idempotencyKey: ApiClient.newIdempotencyKey(),
      body: withoutNulls(<String, Object?>{
        'quoteId': quoteId,
        'locationId': locationId,
        'receiverName': receiverName,
        'receiverPhone': receiverPhone,
        'paymentMethod': paymentMethod,
        'paymentResponsibility': paymentResponsibility,
        'orderRef': orderRef,
        'driverInstructions': driverInstructions,
        'internalNotes': internalNotes,
        'customerId': customerId,
        'saveCustomer': saveCustomer,
        'saveAsTemplate': saveAsTemplateName == null
            ? null
            : <String, Object?>{'name': saveAsTemplateName},
      }),
    );
    return BusinessShipment.fromJson(readMap(json['shipment']));
  }

  Future<Map<String, Object?>> cancellationPreview(String orgId, String jobId) =>
      _api.get('$_base/organizations/$orgId/shipments/$jobId/cancel-preview');

  Future<BusinessShipment> cancel(String orgId, String jobId, String reason) =>
      cancelQuoted(orgId, jobId, reason, null);

  Future<BusinessShipment> cancelQuoted(String orgId, String jobId, String reason, String? revision) async {
    final Map<String, Object?> json = await _api.post(
      '$_base/organizations/$orgId/shipments/$jobId/cancel',
      body: <String, Object?>{'reason': reason, if (revision != null) 'revision': revision},
    );
    return BusinessShipment.fromJson(readMap(json['shipment']));
  }

  /// The delivery code, for an employee acting as the operational fallback. The
  /// server refuses before the delivery stage and for a role that may not read it;
  /// the error carries the reason.
  /// The delivery code, or the fact that it has already been used.
  ///
  /// The server stops sending the digits once the recipient has verified them: the
  /// answer is then `verified` with no code, and the sheet shows that state instead
  /// of a reveal button that would return nothing.
  Future<DeliveryCodeResult> deliveryCode(String orgId, String jobId) async {
    final Map<String, Object?> json =
        await _api.get('$_base/organizations/$orgId/shipments/$jobId/delivery-code');
    return DeliveryCodeResult(
      code: readStringOrNull(json['code']),
      verifiedAt: readDate(json['recipientVerifiedAt']),
      state: readString(json['state'], fallback: 'available'),
    );
  }

  /// Move responsibility for a shipment to another active employee.
  Future<BusinessShipment> reassign(String orgId, String jobId, String employeeId) async {
    final Map<String, Object?> json = await _api.post(
      '$_base/organizations/$orgId/shipments/$jobId/assignee',
      body: <String, Object?>{'employeeId': employeeId},
    );
    return BusinessShipment.fromJson(readMap(json['shipment']));
  }

  /// The company confirming the goods arrived, on its own behalf.
  Future<BusinessShipment> confirmReceipt(String orgId, String jobId) async {
    final Map<String, Object?> json = await _api.post(
      '$_base/organizations/$orgId/shipments/$jobId/confirm-receipt',
    );
    return BusinessShipment.fromJson(readMap(json['shipment']));
  }

  Future<BusinessDashboard> dashboard(String orgId, {String? branchId}) async {
    final Map<String, Object?> json = await _api.get(
      '$_base/organizations/$orgId/dashboard',
      query: <String, String>{if (branchId != null && branchId.isNotEmpty) 'branchId': branchId},
    );
    return BusinessDashboard.fromJson(json);
  }

  Future<BusinessReport> report(
    String orgId, {
    required DateTime from,
    required DateTime to,
    String? branchId,
    String? status,
  }) async {
    final Map<String, Object?> json = await _api.get(
      '$_base/organizations/$orgId/reports',
      query: <String, String>{
        'from': from.toUtc().toIso8601String(),
        'to': to.toUtc().toIso8601String(),
        if (branchId != null && branchId.isNotEmpty) 'branchId': branchId,
        if (status != null && status.isNotEmpty) 'status': status,
      },
    );
    return BusinessReport.fromJson(json);
  }

  Future<TeamView> team(String orgId) async =>
      TeamView.fromJson(await _api.get('$_base/organizations/$orgId/team'));

  Future<PendingInvitation> invite(String orgId, String phone, String role) async {
    final Map<String, Object?> json = await _api.post(
      '$_base/organizations/$orgId/team/invitations',
      body: <String, Object?>{'phone': phone, 'role': role},
    );
    return PendingInvitation.fromJson(readMap(json['invitation']));
  }

  Future<void> revokeInvitation(String orgId, String invitationId) async {
    await _api.post('$_base/organizations/$orgId/team/invitations/$invitationId/revoke');
  }

  Future<void> changeRole(String orgId, String memberId, String role) async {
    await _api.patch(
      '$_base/organizations/$orgId/team/$memberId',
      body: <String, Object?>{'role': role},
    );
  }

  /// A company's complaint about one of its own shipments.
  ///
  /// The organization route checks whether
  /// this person may file, from their membership and, for a dispatcher, from
  /// whether the shipment is theirs. The complaint belongs to the organization.
  Future<void> fileComplaint(
    String jobId, {
    required String orgId,
    required String reason,
    String? category,
  }) async {
    await _api.postMultipart(
      '$_base/organizations/$orgId/shipments/$jobId/dispute',
      fields: <String, String>{
        'reason': reason,
        if (category != null && category.isNotEmpty) 'category': category,
      },
    );
  }

  Future<void> appealShipment(String orgId, String jobId, String reason) async {
    await _api.post('$_base/organizations/$orgId/shipments/$jobId/appeal',
        body: <String, Object?>{'reason': reason});
  }

  Future<void> removeMember(String orgId, String memberId) async {
    await _api.delete('$_base/organizations/$orgId/team/$memberId');
  }

  Future<void> suspendMember(String orgId, String memberId) async {
    await _api.post('$_base/organizations/$orgId/team/$memberId/suspend');
  }

  Future<void> restoreMember(String orgId, String memberId) async {
    await _api.post('$_base/organizations/$orgId/team/$memberId/restore');
  }
}

/// The invitations waiting for this person, in any company.
class MyInvitations {
  const MyInvitations(this.items);
  final List<MyInvitation> items;

  bool get isEmpty => items.isEmpty;

  factory MyInvitations.fromJson(Map<String, Object?> json) => MyInvitations(
        readMapList(json['invitations']).map(MyInvitation.fromJson).toList(),
      );
}

/// What the delivery-code endpoint answers: the digits while they exist, and the
/// verified state once they do not.
class DeliveryCodeResult {
  const DeliveryCodeResult({required this.code, required this.state, this.verifiedAt});

  final String? code;
  final String state;
  final DateTime? verifiedAt;

  bool get isVerified => state == 'verified' || code == null;
}
