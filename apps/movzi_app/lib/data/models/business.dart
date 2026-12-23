import 'json_utils.dart';

/// The MOVZI Business models.
///
/// Every field comes from the API; nothing here is computed on the client that
/// the server also decides (prices, permissions, counts). The app shows what it
/// is told, which is why a dispatcher's phone cannot display a cost the server
/// did not send.

/// What a workspace switcher row is: the person's own account, or a company.
enum WorkspaceKind { personal, business }

class BusinessWorkspace {
  const BusinessWorkspace({
    required this.organizationId,
    required this.name,
    required this.role,
    required this.capabilities,
    this.category,
    this.status = 'active',
    this.verificationStatus = 'basic',
    this.logoPhotoId,
  });

  final String organizationId;
  final String name;

  /// owner, manager, dispatcher or accountant. The server's word, not a guess.
  final String role;
  final List<String> capabilities;
  final String? category;
  final String status;
  final String verificationStatus;
  final String? logoPhotoId;

  WorkspaceKind get kind => WorkspaceKind.business;

  bool can(String capability) => capabilities.contains(capability);

  bool get isOwner => role == 'owner';
  bool get seesMoney => can('shipments.costs');

  /// The two letters a company without a logo shows. Runewise, so an Arabic
  /// name is cut on a letter and never in the middle of a glyph.
  String get initials {
    // The letters a company without a logo shows. The Arabic definite article is
    // dropped first, so «السعداوي للأثاث» reads «سأ» and not the meaningless «ال».
    String bare(String w) => w.startsWith('ال') && w.runes.length > 2
        ? String.fromCharCodes(w.runes.skip(2))
        : w;
    final List<String> words = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((String w) => w.isNotEmpty)
        .map(bare)
        .where((String w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return '؟';
    String first(String w) => String.fromCharCodes(w.runes.take(1));
    if (words.length == 1) return String.fromCharCodes(words.first.runes.take(2));
    return '${first(words[0])}${first(words[1])}';
  }

  factory BusinessWorkspace.fromJson(Map<String, Object?> json) => BusinessWorkspace(
        organizationId: readString(json['organizationId'] ?? json['id']),
        name: readString(json['name']),
        // No invented role: a body without one is 'unknown' with no capabilities,
        // so every screen that gates on a capability hides rather than guesses.
        role: readString(json['role'], fallback: 'unknown'),
        capabilities: readStringList(json['capabilities']),
        category: readStringOrNull(json['category']),
        status: readString(json['status'], fallback: 'active'),
        verificationStatus: readString(json['verificationStatus'], fallback: 'basic'),
        logoPhotoId: readStringOrNull(json['logoPhotoId']),
      );
}

class WorkspaceList {
  const WorkspaceList({required this.personalName, required this.personalPhone, required this.businesses});

  final String personalName;
  final String personalPhone;
  final List<BusinessWorkspace> businesses;

  bool get hasBusinesses => businesses.isNotEmpty;

  factory WorkspaceList.fromJson(Map<String, Object?> json) {
    final Map<String, Object?> personal = readMap(json['personal']);
    return WorkspaceList(
      personalName: readString(personal['name']),
      personalPhone: readString(personal['phone']),
      businesses: readMapList(json['workspaces']).map(BusinessWorkspace.fromJson).toList(),
    );
  }
}

/// A branch, showroom or warehouse. Archived rows still arrive, because a
/// shipment points at one and its history has to keep reading.
class OrgBranch {
  const OrgBranch({
    required this.id,
    required this.name,
    required this.kind,
    required this.address,
    this.area,
    this.governorate,
    this.contactName,
    this.contactPhone,
    this.loadingInstructions,
    this.floor,
    this.accessNotes,
    this.isPreferred = false,
    this.archivedAt,
  });

  final String id;
  final String name;
  final String kind;
  final String address;
  final String? area;
  final String? governorate;
  final String? contactName;
  final String? contactPhone;
  final String? loadingInstructions;
  final String? floor;
  final String? accessNotes;
  final bool isPreferred;
  final DateTime? archivedAt;

  bool get isArchived => archivedAt != null;

  String get fullAddress => <String>[
        address,
        if (area != null && area!.isNotEmpty) area!,
        if (governorate != null && governorate!.isNotEmpty) governorate!,
      ].join('، ');

  factory OrgBranch.fromJson(Map<String, Object?> json) => OrgBranch(
        id: readString(json['id']),
        name: readString(json['name']),
        kind: readString(json['kind'], fallback: 'branch'),
        address: readString(json['address']),
        area: readStringOrNull(json['area']),
        governorate: readStringOrNull(json['governorate']),
        contactName: readStringOrNull(json['contactName']),
        contactPhone: readStringOrNull(json['contactPhone']),
        loadingInstructions: readStringOrNull(json['loadingInstructions']),
        floor: readStringOrNull(json['floor']),
        accessNotes: readStringOrNull(json['accessNotes']),
        isPreferred: readBool(json['isPreferred']),
        archivedAt: readDate(json['archivedAt']),
      );
}

class CustomerAddress {
  const CustomerAddress({
    required this.id,
    required this.area,
    required this.address,
    this.label,
    this.floor,
    this.hasElevator,
    this.instructions,
    this.isDefault = false,
  });

  final String id;
  final String area;
  final String address;
  final String? label;
  final String? floor;
  final bool? hasElevator;
  final String? instructions;
  final bool isDefault;

  factory CustomerAddress.fromJson(Map<String, Object?> json) => CustomerAddress(
        id: readString(json['id']),
        area: readString(json['area']),
        address: readString(json['address']),
        label: readStringOrNull(json['label']),
        floor: readStringOrNull(json['floor']),
        hasElevator: json['hasElevator'] == null ? null : readBool(json['hasElevator']),
        instructions: readStringOrNull(json['instructions']),
        isDefault: readBool(json['isDefault']),
      );
}

/// A recipient contact the company keeps. Not a MOVZI account (section 12).
class BusinessCustomer {
  const BusinessCustomer({
    required this.id,
    required this.name,
    required this.phone,
    required this.addresses,
    this.notes,
    this.archivedAt,
  });

  final String id;
  final String name;
  final String phone;
  final List<CustomerAddress> addresses;
  final String? notes;
  final DateTime? archivedAt;

  bool get isArchived => archivedAt != null;

  CustomerAddress? get defaultAddress {
    for (final CustomerAddress a in addresses) {
      if (a.isDefault) return a;
    }
    return addresses.isEmpty ? null : addresses.first;
  }

  factory BusinessCustomer.fromJson(Map<String, Object?> json) => BusinessCustomer(
        id: readString(json['id']),
        name: readString(json['name']),
        phone: readString(json['phone']),
        addresses: readMapList(json['addresses']).map(CustomerAddress.fromJson).toList(),
        notes: readStringOrNull(json['notes']),
        archivedAt: readDate(json['archivedAt']),
      );
}

class TemplateItem {
  const TemplateItem({
    required this.category,
    required this.quantity,
    this.label,
    this.lengthCm,
    this.widthCm,
    this.heightCm,
    this.weightKg,
  });

  final String category;
  final int quantity;
  final String? label;
  final double? lengthCm;
  final double? widthCm;
  final double? heightCm;
  final double? weightKg;

  Map<String, Object?> toJson() => <String, Object?>{
        'category': category,
        'quantity': quantity,
        if (label != null) 'label': label,
        if (lengthCm != null) 'lengthCm': lengthCm,
        if (widthCm != null) 'widthCm': widthCm,
        if (heightCm != null) 'heightCm': heightCm,
        if (weightKg != null) 'weightKg': weightKg,
      };

  factory TemplateItem.fromJson(Map<String, Object?> json) => TemplateItem(
        category: readString(json['category']),
        quantity: readInt(json['quantity'], fallback: 1),
        label: readStringOrNull(json['label']),
        lengthCm: readDoubleOrNull(json['lengthCm']),
        widthCm: readDoubleOrNull(json['widthCm']),
        heightCm: readDoubleOrNull(json['heightCm']),
        weightKg: readDoubleOrNull(json['weightKg']),
      );
}

class ShipmentTemplate {
  const ShipmentTemplate({
    required this.id,
    required this.name,
    required this.items,
    this.loadingHelp = false,
    this.vehicleCode,
    this.handlingNotes,
    this.preferredLocationId,
    this.archivedAt,
  });

  final String id;
  final String name;
  final List<TemplateItem> items;
  final bool loadingHelp;
  final String? vehicleCode;
  final String? handlingNotes;
  final String? preferredLocationId;
  final DateTime? archivedAt;

  int get pieces => items.fold(0, (int sum, TemplateItem i) => sum + i.quantity);

  factory ShipmentTemplate.fromJson(Map<String, Object?> json) => ShipmentTemplate(
        id: readString(json['id']),
        name: readString(json['name']),
        items: readMapList(json['items']).map(TemplateItem.fromJson).toList(),
        loadingHelp: readBool(json['loadingHelp']),
        vehicleCode: readStringOrNull(json['vehicleCode']),
        handlingNotes: readStringOrNull(json['handlingNotes']),
        preferredLocationId: readStringOrNull(json['preferredLocationId']),
        archivedAt: readDate(json['archivedAt']),
      );
}

/// One company shipment, as the business screens read it.
class BusinessShipment {
  const BusinessShipment({
    required this.id,
    required this.reference,
    required this.status,
    required this.createdAt,
    required this.scheduledAt,
    required this.receiverName,
    this.orderRef,
    this.branchName,
    this.driverName,
    this.pickupArea,
    this.dropoffArea,
    this.cost,
    this.quoteTotal,
    this.paymentResponsibility = 'recipient',
    this.createdByName,
    this.hasComplaint = false,
    this.appealEligible = false,
    this.driverInstructions,
    this.deliveredAt,
    this.receiverPhone,
    this.cancelReason,
    this.assignedEmployeeId,
    this.assignedEmployeeName,
    this.reassignmentRequired = false,
    this.confirmedByName,
    this.confirmedAt,
    this.recipientVerifiedAt,
  });

  final String id;
  final String reference;
  final String status;
  final DateTime createdAt;
  final DateTime scheduledAt;
  final String receiverName;
  final String? orderRef;
  final String? branchName;
  final String? driverName;
  final String? pickupArea;
  final String? dropoffArea;

  /// Null when the role cannot see money. Not zero: absent.
  final int? cost;

  /// The price of this booking, sent back only to the person who made it, and only
  /// when their role holds shipments.quote. Separate from [cost] on purpose: a
  /// dispatcher may see the quotation in front of them and never the company's
  /// spending history.
  final int? quoteTotal;
  final String paymentResponsibility;
  final String? createdByName;
  final bool hasComplaint;
  final bool appealEligible;
  final String? driverInstructions;

  /// When the driver marked it delivered. Null until then.
  final DateTime? deliveredAt;

  /// The recipient's number, as it was given on the booking.
  final String? receiverPhone;

  /// Why the company cancelled the move. Null unless the status is cancelled.
  final String? cancelReason;

  /// Who is responsible for this shipment right now. The creator is a different
  /// fact: it stays in the record for good, while this can move.
  final String? assignedEmployeeId;
  final String? assignedEmployeeName;
  final bool reassignmentRequired;
  final String? confirmedByName;
  final DateTime? confirmedAt;

  /// When the recipient verified the delivery code. Once set, the code is spent:
  /// the server stops sending the digits and there is nothing left to reveal.
  final DateTime? recipientVerifiedAt;

  bool get isActive => const <String>{
        'requested',
        'assigned',
        'en_route_pickup',
        'at_pickup',
        'loaded',
        'in_transit',
        'at_dropoff',
      }.contains(status);

  bool get isDone => const <String>{'delivered', 'completed'}.contains(status);

  factory BusinessShipment.fromJson(Map<String, Object?> json) {
    // Responsibility is its own block: who is answerable now, and who confirmed.
    final Object? assignee = readMap(json['responsibility'])['assignedEmployee'];
    final Object? confirmation = readMap(json['responsibility'])['confirmation'];
    final Map<String, Object?> pickup = readMap(json['pickup']);
    final Map<String, Object?> dropoff = readMap(json['dropoff']);
    final Map<String, Object?>? driver = json['driver'] == null ? null : readMap(json['driver']);
    final Map<String, Object?>? branch = json['branch'] == null ? null : readMap(json['branch']);
    final Map<String, Object?>? creator = json['createdBy'] == null ? null : readMap(json['createdBy']);
    final DateTime created = readDateOr(json['createdAt'], DateTime.now().toUtc());
    return BusinessShipment(
      id: readString(json['id']),
      reference: readString(json['reference']),
      status: readString(json['status']),
      createdAt: created,
      scheduledAt: readDateOr(json['scheduledAt'], created),
      receiverName: readString(readMap(json['receiver'])['name']),
      orderRef: readStringOrNull(json['orderRef']),
      branchName: branch == null ? null : readStringOrNull(branch['name']),
      driverName: driver == null ? null : readStringOrNull(driver['name']),
      pickupArea: readStringOrNull(pickup['zoneNameAr'] ?? pickup['zoneName'] ?? pickup['name']),
      dropoffArea: readStringOrNull(dropoff['zoneNameAr'] ?? dropoff['zoneName'] ?? dropoff['name']),
      cost: readIntOrNull(json['cost']),
      quoteTotal: readIntOrNull(json['quoteTotal']),
      paymentResponsibility: readString(json['paymentResponsibility'], fallback: 'recipient'),
      createdByName: creator == null ? null : readStringOrNull(creator['name']),
      appealEligible: json['appealEligible'] == true,
      hasComplaint: json['disputeFlagged'] != null && readBool(json['disputeFlagged']),
      driverInstructions: readStringOrNull(json['driverInstructions']),
      deliveredAt: DateTime.tryParse(readStringOrNull(json['deliveredAt']) ?? ''),
      receiverPhone: json['receiver'] is Map
          ? readStringOrNull((json['receiver'] as Map)['phone'])
          : null,
      cancelReason: readStringOrNull(json['cancelReason']),
      assignedEmployeeId: readStringOrNull(readMap(assignee)['id']),
      assignedEmployeeName: readStringOrNull(readMap(assignee)['name']),
      reassignmentRequired: readBool(readMap(json['responsibility'])['reassignmentRequired']),
      confirmedByName: readStringOrNull(readMap(confirmation)['actorName']),
      confirmedAt: readDate(readMap(confirmation)['at']),
      recipientVerifiedAt: readDate(readMap(json['responsibility'])['recipientVerifiedAt']),
    );
  }
}

class ShipmentPage {
  const ShipmentPage({required this.shipments, this.nextCursor});
  final List<BusinessShipment> shipments;
  final String? nextCursor;

  factory ShipmentPage.fromJson(Map<String, Object?> json) => ShipmentPage(
        shipments: readMapList(json['shipments']).map(BusinessShipment.fromJson).toList(),
        nextCursor: readStringOrNull(json['nextCursor']),
      );
}

class BusinessToday {
  const BusinessToday({
    required this.shipments,
    required this.inProgress,
    required this.delivered,
    this.spent,
    this.estimatedActiveCost,
    this.day,
  });

  final int shipments;
  final int inProgress;
  final int delivered;

  /// Completed transportation cost, today. Null when the role cannot see money.
  final int? spent;

  /// The estimate on live moves, kept separate from what was actually spent.
  final int? estimatedActiveCost;

  /// The start of the business day these counts belong to, in Cairo.
  final DateTime? day;

  factory BusinessToday.fromJson(Map<String, Object?> json) => BusinessToday(
        shipments: readInt(json['shipments']),
        inProgress: readInt(json['inProgress']),
        delivered: readInt(json['delivered']),
        spent: readIntOrNull(json['spent']),
        estimatedActiveCost: readIntOrNull(json['estimatedActiveCost']),
        day: DateTime.tryParse(readStringOrNull(json['day']) ?? ''),
      );
}

class AttentionItem {
  const AttentionItem({required this.kind, required this.shipmentId, required this.reference, this.detail});

  final String kind;
  final String shipmentId;
  final String reference;
  final String? detail;

  factory AttentionItem.fromJson(Map<String, Object?> json) => AttentionItem(
        kind: readString(json['kind']),
        shipmentId: readString(json['shipmentId']),
        reference: readString(json['reference']),
        detail: readStringOrNull(json['detail']),
      );
}

class BusinessDashboard {
  const BusinessDashboard({
    required this.today,
    required this.activeShipments,
    required this.attention,
    required this.isEmpty,
    this.branchId,
    this.reassignmentCount = 0,
    this.reassignmentIds = const <String>[],
  });

  final BusinessToday today;
  final List<BusinessShipment> activeShipments;
  final List<AttentionItem> attention;
  final bool isEmpty;
  final String? branchId;

  /// Active shipments whose responsible employee lost access. They are not
  /// cancelled and not lost: they are waiting for someone to be made responsible.
  final int reassignmentCount;
  final List<String> reassignmentIds;

  factory BusinessDashboard.fromJson(Map<String, Object?> json) => BusinessDashboard(
        today: BusinessToday.fromJson(readMap(json['today'])),
        activeShipments: readMapList(json['activeShipments']).map(BusinessShipment.fromJson).toList(),
        attention: readMapList(json['attention']).map(AttentionItem.fromJson).toList(),
        isEmpty: readBool(json['isEmpty']),
        branchId: readStringOrNull(json['branchId']),
        reassignmentCount: readInt(readMap(json['reassignment'])['count']),
        reassignmentIds: readMapList(readMap(json['reassignment'])['shipments'])
            .map((Map<String, Object?> row) => readString(row['shipmentId']))
            .toList(),
      );
}

class ReportTotals {
  const ReportTotals({
    required this.shipments,
    required this.completed,
    required this.active,
    required this.cancelled,
    required this.completionDenominator,
    this.other = 0,
    this.byStatus = const <String, int>{},
    this.completedCost,
    this.averageCompletedCost,
    this.completionRate,
  });

  final int shipments;
  final int completed;
  final int active;
  final int cancelled;

  /// Shipments in a state none of the three named buckets covers (requested with
  /// no driver yet, expired, delivered and waiting on the receipt). Counted, not
  /// dropped: the four buckets add up to [shipments] on every report.
  final int other;
  final Map<String, int> byStatus;
  final int completionDenominator;
  final int? completedCost;
  final int? averageCompletedCost;
  final double? completionRate;

  /// True when the four buckets account for every shipment in the range.
  bool get reconciles => completed + active + cancelled + other == shipments;

  factory ReportTotals.fromJson(Map<String, Object?> json) => ReportTotals(
        shipments: readInt(json['shipments']),
        completed: readInt(json['completed']),
        active: readInt(json['active']),
        cancelled: readInt(json['cancelled']),
        completionDenominator: readInt(json['completionDenominator']),
        other: readInt(json['other']),
        byStatus: readIntMap(json['byStatus']),
        completedCost: readIntOrNull(json['completedCost']),
        averageCompletedCost: readIntOrNull(json['averageCompletedCost']),
        completionRate: readDoubleOrNull(json['completionRate']),
      );
}

class ReportBranchRow {
  const ReportBranchRow({required this.branchId, required this.branchName, required this.count, this.cost});

  final String? branchId;
  final String branchName;
  final int count;
  final int? cost;

  factory ReportBranchRow.fromJson(Map<String, Object?> json) => ReportBranchRow(
        branchId: readStringOrNull(json['branchId']),
        branchName: readString(json['branchName'], fallback: '—'),
        count: readInt(json['count']),
        cost: readIntOrNull(json['cost']),
      );
}

class ReportDayRow {
  const ReportDayRow({required this.day, required this.count, required this.completed, this.cost});

  final String day;
  final int count;
  final int completed;
  final int? cost;

  factory ReportDayRow.fromJson(Map<String, Object?> json) => ReportDayRow(
        day: readString(json['day']),
        count: readInt(json['count']),
        completed: readInt(json['completed']),
        cost: readIntOrNull(json['cost']),
      );
}

class BusinessReport {
  const BusinessReport({
    required this.from,
    required this.to,
    required this.totals,
    required this.byBranch,
    required this.series,
    required this.canSeeFinancials,
  });

  final DateTime from;
  final DateTime to;
  final ReportTotals totals;
  final List<ReportBranchRow> byBranch;
  final List<ReportDayRow> series;
  final bool canSeeFinancials;

  factory BusinessReport.fromJson(Map<String, Object?> json) {
    final Map<String, Object?> range = readMap(json['range']);
    return BusinessReport(
      from: readDateOr(range['from'], DateTime.now().toUtc()),
      to: readDateOr(range['to'], DateTime.now().toUtc()),
      totals: ReportTotals.fromJson(readMap(json['totals'])),
      byBranch: readMapList(json['byBranch']).map(ReportBranchRow.fromJson).toList(),
      series: readMapList(json['series']).map(ReportDayRow.fromJson).toList(),
      canSeeFinancials: readBool(json['canSeeFinancials']),
    );
  }
}

class TeamMember {
  const TeamMember({
    required this.id,
    required this.userId,
    required this.name,
    required this.phone,
    required this.role,
    required this.status,
    this.isYou = false,
  });

  final String id;
  final String userId;
  final String name;
  final String phone;
  final String role;
  final String status;
  final bool isYou;

  factory TeamMember.fromJson(Map<String, Object?> json) => TeamMember(
        id: readString(json['id']),
        userId: readString(json['userId']),
        name: readString(json['name']),
        phone: readString(json['phone']),
        role: readString(json['role']),
        status: readString(json['status'], fallback: 'active'),
        isYou: readBool(json['isYou']),
      );
}

class PendingInvitation {
  const PendingInvitation({
    required this.id,
    required this.phone,
    required this.role,
    required this.expiresAt,
  });

  final String id;
  final String phone;
  final String role;
  final DateTime expiresAt;

  factory PendingInvitation.fromJson(Map<String, Object?> json) => PendingInvitation(
        id: readString(json['id']),
        phone: readString(json['phone']),
        role: readString(json['role']),
        expiresAt: readDateOr(json['expiresAt'], DateTime.now().toUtc()),
      );
}

class TeamView {
  const TeamView({required this.members, required this.invitations, required this.canManage});

  final List<TeamMember> members;
  final List<PendingInvitation> invitations;
  final bool canManage;

  factory TeamView.fromJson(Map<String, Object?> json) => TeamView(
        members: readMapList(json['members']).map(TeamMember.fromJson).toList(),
        invitations: readMapList(json['invitations']).map(PendingInvitation.fromJson).toList(),
        canManage: readBool(json['canManage']),
      );
}

/// An invitation addressed to this person's own number, waiting for an answer.
class MyInvitation {
  const MyInvitation({
    required this.id,
    required this.organizationName,
    required this.role,
    required this.expiresAt,
    this.expired = false,
  });

  final String id;
  final String organizationName;
  final String role;
  final DateTime expiresAt;
  final bool expired;

  factory MyInvitation.fromJson(Map<String, Object?> json) => MyInvitation(
        id: readString(json['id']),
        organizationName: readString(json['organizationName']),
        role: readString(json['role']),
        expiresAt: readDateOr(json['expiresAt'], DateTime.now().toUtc()),
        expired: readBool(json['expired']),
      );
}
