import '../../core/formatting/move_reference.dart';
import 'json_utils.dart';
import 'proof.dart';
import 'rating.dart';

/// The job state machine, exactly as SPEC.md section 6 defines it.
enum JobStatus {
  draft,
  quoted,
  requested,
  assigned,
  enRoutePickup,
  atPickup,
  loaded,
  inTransit,
  atDropoff,
  delivered,
  completed,
  cancelled,
  expired,
  disputed,
}

JobStatus jobStatusFromWire(String? wire) {
  switch (wire) {
    case 'draft':
      return JobStatus.draft;
    case 'quoted':
      return JobStatus.quoted;
    case 'requested':
      return JobStatus.requested;
    case 'assigned':
      return JobStatus.assigned;
    case 'en_route_pickup':
      return JobStatus.enRoutePickup;
    case 'at_pickup':
      return JobStatus.atPickup;
    case 'loaded':
      return JobStatus.loaded;
    case 'in_transit':
      return JobStatus.inTransit;
    case 'at_dropoff':
      return JobStatus.atDropoff;
    case 'delivered':
      return JobStatus.delivered;
    case 'completed':
      return JobStatus.completed;
    case 'cancelled':
      return JobStatus.cancelled;
    case 'expired':
      return JobStatus.expired;
    case 'disputed':
      return JobStatus.disputed;
    case 'requested_for_driver':
      return JobStatus.requested;
    default:
      return JobStatus.draft;
  }
}

String jobStatusToWire(JobStatus status) {
  switch (status) {
    case JobStatus.draft:
      return 'draft';
    case JobStatus.quoted:
      return 'quoted';
    case JobStatus.requested:
      return 'requested';
    case JobStatus.assigned:
      return 'assigned';
    case JobStatus.enRoutePickup:
      return 'en_route_pickup';
    case JobStatus.atPickup:
      return 'at_pickup';
    case JobStatus.loaded:
      return 'loaded';
    case JobStatus.inTransit:
      return 'in_transit';
    case JobStatus.atDropoff:
      return 'at_dropoff';
    case JobStatus.delivered:
      return 'delivered';
    case JobStatus.completed:
      return 'completed';
    case JobStatus.cancelled:
      return 'cancelled';
    case JobStatus.expired:
      return 'expired';
    case JobStatus.disputed:
      return 'disputed';
  }
}

extension JobStatusX on JobStatus {
  /// States from which nothing more happens to the job.
  bool get isTerminal =>
      this == JobStatus.completed || this == JobStatus.cancelled || this == JobStatus.expired;

  /// States where the job is live and worth a map, a banner or a driver's
  /// attention.
  bool get isActive =>
      this == JobStatus.assigned ||
      this == JobStatus.enRoutePickup ||
      this == JobStatus.atPickup ||
      this == JobStatus.loaded ||
      this == JobStatus.inTransit ||
      this == JobStatus.atDropoff ||
      this == JobStatus.delivered ||
      // A disputed job is not finished and not his to advance: it stays on the
      // driver's screen with the shipper's words and no action, because a job
      // that silently disappears looks like a glitch, not like a review.
      this == JobStatus.disputed;

  /// True when the shipper may still cancel: any time before the dropoff.
  ///
  /// Past `loaded` the driver is already carrying the load, so the cancel is no
  /// longer free: it carries his compensation for the trip. That is a reason to
  /// say the number, not a reason to take the button away - a shipper whose load
  /// must not move needs a way out that the platform honours.
  bool get isCancellableByShipper =>
      this == JobStatus.requested ||
      this == JobStatus.assigned ||
      this == JobStatus.enRoutePickup ||
      this == JobStatus.atPickup ||
      this == JobStatus.loaded ||
      this == JobStatus.inTransit ||
      this == JobStatus.atDropoff;

  /// True once the load is on the van: the cancel now pays the driver his share
  /// of the trip, and the dialog has to name that number.
  bool get cancelCarriesDriverFee =>
      this == JobStatus.loaded ||
      this == JobStatus.inTransit ||
      this == JobStatus.atDropoff;

  /// The single next transport state the assigned driver may move to, or null
  /// when the next move is not a button (accept, proof of delivery).
  ///
  /// Mirrors `POST /jobs/:id/advance` in API.md: the five `to` values.
  JobStatus? get nextDriverState {
    switch (this) {
      case JobStatus.assigned:
        return JobStatus.enRoutePickup;
      case JobStatus.enRoutePickup:
        return JobStatus.atPickup;
      case JobStatus.atPickup:
        return JobStatus.loaded;
      case JobStatus.loaded:
        return JobStatus.inTransit;
      case JobStatus.inTransit:
        return JobStatus.atDropoff;
      case JobStatus.atDropoff:
        return JobStatus.delivered;
      default:
        return null;
    }
  }
}

/// The ordered happy path, for the timeline. Side states (cancelled, expired,
/// disputed) are not on it. A top-level constant rather than a static on the
/// extension: Dart extensions cannot declare static members.
const List<JobStatus> kJobHappyPath = <JobStatus>[
  JobStatus.requested,
  JobStatus.assigned,
  JobStatus.enRoutePickup,
  JobStatus.atPickup,
  JobStatus.loaded,
  JobStatus.inTransit,
  JobStatus.atDropoff,
  JobStatus.delivered,
  JobStatus.completed,
];

class JobEvent {
  const JobEvent({
    required this.status,
    required this.at,
    this.actorRole,
    this.note,
  });

  final JobStatus status;
  final DateTime at;
  final String? actorRole;
  final String? note;

  factory JobEvent.fromJson(Map<String, Object?> json) {
    return JobEvent(
      status: jobStatusFromWire(readStringOrNull(json['status'] ?? json['to'])),
      at: readDateOr(json['at'] ?? json['createdAt'], DateTime.now().toUtc()),
      actorRole: readStringOrNull(json['actorRole'] ?? json['actor']),
      note: readStringOrNull(json['note']),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'status': jobStatusToWire(status),
        'at': at.toUtc().toIso8601String(),
        'actorRole': actorRole,
        'note': note,
      };
}

/// One point on the driver's track. `at` is the device time of the ping, not
/// the time the server received it, so an offline burst keeps its order.
class JobLocation {
  const JobLocation({required this.lat, required this.lng, required this.at});

  final double lat;
  final double lng;
  final DateTime at;

  factory JobLocation.fromJson(Map<String, Object?> json) {
    return JobLocation(
      lat: readDouble(json['lat']),
      lng: readDouble(json['lng']),
      at: readDateOr(json['at'], DateTime.now().toUtc()),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'lat': lat,
        'lng': lng,
        'at': at.toUtc().toIso8601String(),
      };
}

class Job {
  const Job({
    required this.id,
    required this.status,
    required this.createdAt,
    required this.total,
    required this.paymentMethod,
    this.quoteId,
    this.hasCondition = false,
    this.pickupLat,
    this.pickupLng,
    this.dropoffLat,
    this.dropoffLng,
    this.pickupZoneId,
    this.dropoffZoneId,
    this.pickupZoneName,
    this.dropoffZoneName,
    this.pickupZoneNameAr,
    this.dropoffZoneNameAr,
    this.pickupAddress,
    this.dropoffAddress,
    this.scheduledAt,
    this.distanceKm,
    this.vehicleCode,
    this.driverId,
    this.driverName,
    this.driverPhone,
    this.trackingToken,
    this.receiptToken,
    this.driverRating,
    this.receiverName,
    this.receiverPhone,
    this.notes,
    this.commission,
    this.driverPayout,
    this.biddable = false,
    this.bidAmount,
    this.otpCode,
    this.podOtpVerified = false,
    this.needsLoadingHelp = false,
    this.stairsFloors = 0,
    this.events = const <JobEvent>[],
    this.proof,
    this.rating,
    this.dispute,
    this.cash,
    this.cancellation,
    this.cancelReason,
    this.shipperName,
    this.shipperPhone,
    this.cancelledAt,
    this.pickedUpAt,
    this.shipperConfirmedAt,
    this.items = const <JobItem>[],
  });

  final String id;
  final JobStatus status;
  final DateTime createdAt;
  final String? quoteId;

  final bool hasCondition;
  final double? pickupLat;
  final double? pickupLng;
  final double? dropoffLat;
  final double? dropoffLng;
  final String? pickupZoneId;
  final String? dropoffZoneId;

  /// Zone display names, when the server inlines them. The UI falls back to
  /// the zone catalogue when they are absent.
  final String? pickupZoneName;
  final String? dropoffZoneName;

  /// The same zones in Arabic. The API sends both, and an Arabic UI should use
  /// these rather than the Latin zone names.
  final String? pickupZoneNameAr;
  final String? dropoffZoneNameAr;

  /// Free text. The API withholds these from the driver until assignment,
  /// so they are nullable on an offered job.
  final String? pickupAddress;
  final String? dropoffAddress;

  final DateTime? scheduledAt;
  final double? distanceKm;
  final String? vehicleCode;

  final String? driverId;
  final String? driverName;
  final String? driverPhone;

  /// The job's tracking token: the credential for the public tracking link the
  /// receiver holds. Only the owning shipper and ops receive it.
  final String? trackingToken;

  /// The receipt's own credential. The tracking token goes to the receiver and
  /// gets forwarded, and a receipt names both parties and both addresses, so the
  /// two links are not the same link.
  final String? receiptToken;
  final double? driverRating;

  final String? receiverName;
  final String? receiverPhone;
  final String? notes;

  final int total;
  final int? commission;
  final int? driverPayout;
  final String paymentMethod;
  final bool biddable;
  final int? bidAmount;

  /// The receiver's 4-digit code. The API exposes it to the owning shipper
  /// and to ops; it is null everywhere else, including the driver app.
  final String? otpCode;
  final bool podOtpVerified;
  final bool needsLoadingHelp;
  final int stairsFloors;

  final List<JobEvent> events;
  final JobProof? proof;
  final JobRating? rating;

  /// What the shipper said went wrong, when he said it. Both sides read this:
  /// a job under dispute looks disputed to the driver as well as to the person
  /// who raised it, or he carries on as if nothing happened.
  final JobDispute? dispute;

  /// What the driver said they took at the door on a cash job. Null on a prepaid
  /// job and on a cash job whose collection nobody has confirmed yet, which is the
  /// difference between "no cash was due" and "the money was never recorded".
  final JobCash? cash;

  /// What the cancellation cost and who owes it, from the server. Null on a move
  /// that was not cancelled. The app used to decide all of this from the driver's
  /// share, a number every move has from booking, so a free cancellation looked
  /// like a paid one and a return looked like it existed when it did not.
  final JobCancellation? cancellation;

  /// The shipper's own words when he cancelled. The cancelled screen shows them
  /// back to him: a cancellation whose reason vanished reads like a glitch.
  final String? cancelReason;

  /// The customer's name and number, when the server shares them with the
  /// assigned driver. On a cancelled-after-pickup move this is the person the
  /// goods go back to.
  final String? shipperName;
  final String? shipperPhone;

  /// When the cancellation happened, from the server. The reason without a time
  /// leaves «when did this stop» unanswered on the one screen that has to say.
  final DateTime? cancelledAt;

  /// When the customer confirmed the goods arrived, from the server. Null until
  /// they do: the driver's POD closes the move, and this is the other party's
  /// own word that the delivery was accepted.
  final DateTime? shipperConfirmedAt;

  /// When the van was loaded, from the server. A cancellation before this point
  /// is free; after it, the driver is owed his share, and the screen says the
  /// fee only when there was a trip to be paid for.
  final DateTime? pickedUpAt;

  /// What was being moved, as booked. Re-booking a cancelled move starts from
  /// this list instead of an empty form: the customer already told us once.
  final List<JobItem> items;

  /// A cancelled job that still needs the driver's attention: he had loaded it,
  /// so he is owed his share, and he is holding goods that have to go back to
  /// the pickup. It stays on his screen for two days - long enough to read it
  /// and act, short enough that his list does not fill with old cancellations.
  bool get staysForCancelledDriver {
    if (status != JobStatus.cancelled) return false;
    final JobCancellation? terms = cancellation;
    if (terms == null) {
      // Older payloads: the amount is all there is to go on.
      return (driverPayout ?? 0) > 0 && DateTime.now().difference(createdAt).inHours < 48;
    }
    // A return still open keeps the move on his screen however old it is: the goods
    // are in his van until he takes them back. Once it is closed, the card stays for
    // two days - long enough to read it and act, short enough that the list does not
    // fill with old cancellations.
    if (terms.returnRequired && terms.returnedAt == null) return true;
    return DateTime.now().difference(createdAt).inHours < 48;
  }

  bool get isCashOnDelivery => paymentMethod == 'cod';
  bool get hasDriver => driverId != null && driverId!.isNotEmpty;

  /// The reference a person reads: `MVZ-2481` stays whole, a seeded id becomes
  /// its counter. One rule for the whole app - see [moveReferenceOf].
  String get shortRef => moveReferenceOf(id);

  /// Latest event time, used for "updated 2 minutes ago".
  DateTime get lastActivityAt {
    if (events.isEmpty) {
      return createdAt;
    }
    DateTime latest = events.first.at;
    for (final JobEvent event in events) {
      if (event.at.isAfter(latest)) {
        latest = event.at;
      }
    }
    return latest;
  }

  /// Reads the job as the API actually returns it: the zones, the price, the
  /// vehicle and the receiver are nested objects, not flat fields. The flat
  /// names are still accepted, because [toJson] writes them for the offline
  /// queue and older payloads used them - but reading only the flat names was
  /// why the app showed 0 for every price and blank zone names.
  factory Job.fromJson(Map<String, Object?> json) {
    final Map<String, Object?> quote = readMap(json['quote']);
    final Map<String, Object?> driver = readMap(json['driver']);
    final Map<String, Object?> pickup = readMap(json['pickup'] ?? json['pickupZone']);
    final Map<String, Object?> dropoff = readMap(json['dropoff'] ?? json['dropoffZone']);
    final Map<String, Object?> pricing = readMap(json['pricing']);
    final Map<String, Object?> vehicle = readMap(json['vehicle']);
    final Map<String, Object?> receiver = readMap(json['receiver']);

    return Job(
      id: readString(json['id']),
      status: jobStatusFromWire(readStringOrNull(json['status'])),
      createdAt: readDateOr(json['createdAt'], DateTime.now().toUtc()),
      trackingToken: readStringOrNull(json['trackingToken']),
      receiptToken: readStringOrNull(json['receiptToken']),
      quoteId: readStringOrNull(json['quoteId'] ?? quote['quoteId']),
      hasCondition: json['condition'] != null || json['hasCondition'] == true,
      pickupLat: readDoubleOrNull(pickup['lat'] ?? json['pickupLat']),
      pickupLng: readDoubleOrNull(pickup['lng'] ?? json['pickupLng']),
      dropoffLat: readDoubleOrNull(dropoff['lat'] ?? json['dropoffLat']),
      dropoffLng: readDoubleOrNull(dropoff['lng'] ?? json['dropoffLng']),
      pickupZoneId: readStringOrNull(json['pickupZoneId'] ?? pickup['zoneId'] ?? pickup['id']),
      dropoffZoneId: readStringOrNull(json['dropoffZoneId'] ?? dropoff['zoneId'] ?? dropoff['id']),
      pickupZoneName:
          readStringOrNull(json['pickupZoneName'] ?? pickup['zoneName'] ?? pickup['name']),
      dropoffZoneName:
          readStringOrNull(json['dropoffZoneName'] ?? dropoff['zoneName'] ?? dropoff['name']),
      pickupZoneNameAr:
          readStringOrNull(json['pickupZoneNameAr'] ?? pickup['zoneNameAr'] ?? pickup['nameAr']),
      dropoffZoneNameAr:
          readStringOrNull(json['dropoffZoneNameAr'] ?? dropoff['zoneNameAr'] ?? dropoff['nameAr']),
      pickupAddress: readStringOrNull(json['pickupAddress'] ?? pickup['address']),
      dropoffAddress: readStringOrNull(json['dropoffAddress'] ?? dropoff['address']),
      scheduledAt: readDate(json['scheduledAt'] ?? quote['scheduledAt']),
      cancelReason: readStringOrNull(json['cancelReason']),
      shipperName: readStringOrNull(readMap(json['shipper'])['name']),
      shipperPhone: readStringOrNull(readMap(json['shipper'])['phone']),
      cancelledAt: readDate(json['cancelledAt']),
      pickedUpAt: readDate(json['pickedUpAt']),
      items: readMapList(json['items']).map(JobItem.fromJson).toList(growable: false),
      distanceKm: readDoubleOrNull(json['distanceKm'] ?? quote['distanceKm']),
      vehicleCode: readStringOrNull(json['vehicleCode'] ?? vehicle['code'] ?? quote['vehicleCode']),
      driverId: readStringOrNull(json['driverId'] ?? driver['id']),
      driverName: readStringOrNull(json['driverName'] ?? driver['name']),
      driverPhone: readStringOrNull(json['driverPhone'] ?? driver['phone']),
      driverRating: readDoubleOrNull(json['driverRating'] ?? driver['rating']),
      receiverName: readStringOrNull(json['receiverName'] ?? receiver['name']),
      receiverPhone: readStringOrNull(json['receiverPhone'] ?? receiver['phone']),
      notes: readStringOrNull(json['notes']),
      total: readInt(json['total'] ?? pricing['total'] ?? quote['total']),
      commission: readIntOrNull(json['commission'] ?? pricing['commission'] ?? quote['commission']),
      driverPayout:
          readIntOrNull(json['driverPayout'] ?? pricing['driverPayout'] ?? quote['driverPayout']),
      paymentMethod: readString(json['paymentMethod'], fallback: 'cod'),
      biddable: readBool(json['biddable']),
      bidAmount: readIntOrNull(json['bidAmount']),
      podOtpVerified: json['podOtpVerified'] == true,
      needsLoadingHelp: json['needsLoadingHelp'] == true,
      stairsFloors: readIntOrNull(json['stairsFloors']) ?? 0,
      otpCode: readStringOrNull(json['podOtp'] ?? json['otpCode'] ?? json['podCode']),
      events: readMapList(json['events']).map(JobEvent.fromJson).toList(growable: false),
      proof: json['proof'] == null ? null : JobProof.fromJson(readMap(json['proof'])),
      rating: json['rating'] == null ? null : JobRating.fromJson(readMap(json['rating'])),
      dispute: json['dispute'] == null ? null : JobDispute.fromJson(readMap(json['dispute'])),
      cash: json['cash'] == null ? null : JobCash.fromJson(readMap(json['cash'])),
      shipperConfirmedAt: readDate(json['shipperConfirmedAt']),
      cancellation: json['cancellation'] == null
          ? null
          : JobCancellation.fromJson(readMap(json['cancellation'])),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'status': jobStatusToWire(status),
        'createdAt': createdAt.toUtc().toIso8601String(),
        'quoteId': quoteId,
        'hasCondition': hasCondition,
        'pickupLat': pickupLat,
        'pickupLng': pickupLng,
        'dropoffLat': dropoffLat,
        'dropoffLng': dropoffLng,
        'pickupZoneId': pickupZoneId,
        'dropoffZoneId': dropoffZoneId,
        'pickupZoneName': pickupZoneName,
        'dropoffZoneName': dropoffZoneName,
        'pickupZoneNameAr': pickupZoneNameAr,
        'dropoffZoneNameAr': dropoffZoneNameAr,
        'pickupAddress': pickupAddress,
        'dropoffAddress': dropoffAddress,
        'scheduledAt': scheduledAt?.toUtc().toIso8601String(),
        'cancellation': cancellation?.toJson(),
        'cancelReason': cancelReason,
        'cancelledAt': cancelledAt?.toIso8601String(),
        'pickedUpAt': pickedUpAt?.toIso8601String(),
        'distanceKm': distanceKm,
        'vehicleCode': vehicleCode,
        'driverId': driverId,
        'driverName': driverName,
        'driverPhone': driverPhone,
        'driverRating': driverRating,
        'receiverName': receiverName,
        'receiverPhone': receiverPhone,
        'notes': notes,
        'total': total,
        'commission': commission,
        'driverPayout': driverPayout,
        'paymentMethod': paymentMethod,
        'biddable': biddable,
        'bidAmount': bidAmount,
        'otpCode': otpCode,
        'podOtpVerified': podOtpVerified,
        'needsLoadingHelp': needsLoadingHelp,
        'stairsFloors': stairsFloors,
        if (shipperConfirmedAt != null)
          'shipperConfirmedAt': shipperConfirmedAt!.toUtc().toIso8601String(),
        'events': events.map((JobEvent e) => e.toJson()).toList(),
        if (proof != null) 'proof': proof!.toJson(),
        if (rating != null) 'rating': rating!.toJson(),
      };

  Job copyWith({
    JobStatus? status,
    String? driverId,
    String? driverName,
    String? driverPhone,
    double? driverRating,
    String? otpCode,
    List<JobEvent>? events,
    JobProof? proof,
    JobRating? rating,
    int? bidAmount,
  }) {
    return Job(
      id: id,
      status: status ?? this.status,
      createdAt: createdAt,
      quoteId: quoteId,
      hasCondition: hasCondition,
      pickupLat: pickupLat,
      pickupLng: pickupLng,
      dropoffLat: dropoffLat,
      dropoffLng: dropoffLng,
      pickupZoneId: pickupZoneId,
      dropoffZoneId: dropoffZoneId,
      pickupZoneName: pickupZoneName,
      dropoffZoneName: dropoffZoneName,
      pickupAddress: pickupAddress,
      dropoffAddress: dropoffAddress,
      scheduledAt: scheduledAt,
      distanceKm: distanceKm,
      vehicleCode: vehicleCode,
      driverId: driverId ?? this.driverId,
      driverName: driverName ?? this.driverName,
      driverPhone: driverPhone ?? this.driverPhone,
      trackingToken: trackingToken,
      receiptToken: receiptToken,
      driverRating: driverRating ?? this.driverRating,
      receiverName: receiverName,
      receiverPhone: receiverPhone,
      notes: notes,
      total: total,
      commission: commission,
      driverPayout: driverPayout,
      paymentMethod: paymentMethod,
      biddable: biddable,
      bidAmount: bidAmount ?? this.bidAmount,
      otpCode: otpCode ?? this.otpCode,
      podOtpVerified: podOtpVerified,
      needsLoadingHelp: needsLoadingHelp,
      stairsFloors: stairsFloors,
      dispute: dispute,
      cash: cash,
      items: items,
      cancelReason: cancelReason,
      shipperName: shipperName,
      shipperPhone: shipperPhone,
      cancelledAt: cancelledAt,
      pickedUpAt: pickedUpAt,
      shipperConfirmedAt: shipperConfirmedAt,
      events: events ?? this.events,
      proof: proof ?? this.proof,
      rating: rating ?? this.rating,
      cancellation: cancellation ?? this.cancellation,
    );
  }
}

/// The server's own answer to "what does this cancellation cost, and what is owed".
class JobCancellation {
  const JobCancellation({
    required this.charge,
    required this.compensation,
    required this.compensationStatus,
    required this.returnRequired,
    this.collectedAt,
    this.returnedAt,
    this.receiver,
    this.legacy = false,
  });

  /// What the shipper is charged for cancelling. Zero before a recorded pickup.
  final int charge;

  /// The driver's share of that charge.
  final int compensation;

  /// not_due, owed or collected: whether he has been handed it.
  final String compensationStatus;

  /// The goods were on the van: they go back to the sender.
  final bool returnRequired;

  final DateTime? collectedAt;

  /// When the return was recorded, or null while it is still open.
  final DateTime? returnedAt;

  final String? receiver;

  /// A cancellation recorded before the server kept this record; the numbers are
  /// derived from the move rather than from the cancellation itself.
  final bool legacy;

  bool get compensationOwed => compensationStatus == 'owed';
  bool get isCollected => compensationStatus == 'collected';
  bool get returnOpen => returnRequired && returnedAt == null;

  Map<String, Object?> toJson() => <String, Object?>{
        'charge': charge,
        'compensation': <String, Object?>{
          'amount': compensation,
          'status': compensationStatus,
          'collectedAt': collectedAt?.toIso8601String(),
        },
        'returnRequired': returnRequired,
        'return': returnedAt == null
            ? null
            : <String, Object?>{'recordedAt': returnedAt!.toIso8601String(), 'receiver': receiver},
        'legacy': legacy,
      };

  factory JobCancellation.fromJson(Map<String, Object?> json) {
    final Map<String, Object?> compensation = readMap(json['compensation']);
    final Map<String, Object?>? back = json['return'] == null ? null : readMap(json['return']);
    return JobCancellation(
      charge: readInt(json['charge']),
      compensation: readInt(compensation['amount']),
      compensationStatus: readStringOrNull(compensation['status']) ?? 'not_due',
      returnRequired: json['returnRequired'] == true,
      collectedAt: readDate(compensation['collectedAt']),
      returnedAt: back == null ? null : readDate(back['recordedAt']),
      receiver: back == null ? null : readStringOrNull(back['receiver']),
      legacy: json['legacy'] == true,
    );
  }
}

/// A dispute on a job: the shipper's sentence, the photos he attached, and what
/// MOVZI ops decided. The reason is required by the API, so it is never blank
/// here; the photos are optional, so the list can be empty.
/// The cash the driver recorded at the door: what was due, what was taken, and
/// whether it was a full collection or an exception ops has to settle.
class JobCash {
  const JobCash({
    required this.status,
    required this.amount,
    this.collectedAmount,
    this.note,
    this.confirmedAt,
    required this.outstanding,
  });

  /// collected | partial | refused | wrong_amount
  final String status;
  final int amount;
  final int? collectedAmount;
  final String? note;
  final DateTime? confirmedAt;
  final int outstanding;

  bool get isCollected => status == 'collected';
  bool get isException => !isCollected;

  factory JobCash.fromJson(Map<String, Object?> json) => JobCash(
        status: readString(json['status']),
        amount: readInt(json['amount']),
        collectedAmount:
            json['collectedAmount'] == null ? null : readInt(json['collectedAmount']),
        note: readStringOrNull(json['note']),
        confirmedAt: readDate(json['confirmedAt']),
        outstanding: readInt(json['outstanding']),
      );
}

class JobDispute {
  const JobDispute({
    required this.reason,
    this.category,
    this.photos = const <String>[],
    this.raisedAt,
    this.outcome,
    this.note,
    this.resolvedAt,
  });

  final String reason;

  /// The stable identifier of the problem type the customer picked, if they
  /// picked one. The app localises it; ops reads the same value either way.
  final String? category;

  final List<String> photos;
  final DateTime? raisedAt;
  final String? outcome;
  final String? note;
  final DateTime? resolvedAt;

  bool get isOpen => resolvedAt == null;

  factory JobDispute.fromJson(Map<String, Object?> json) => JobDispute(
        reason: readStringOrNull(json['reason']) ?? '',
        category: readStringOrNull(json['category']),
        photos: readStringList(json['photos']),
        raisedAt: readDate(json['raisedAt']),
        outcome: readStringOrNull(json['outcome']),
        note: readStringOrNull(json['note']),
        resolvedAt: readDate(json['resolvedAt']),
      );
}


/// One line of what the move was carrying, as the server stores it. Only what a
/// re-booking needs: the category the price came from, how many, and the size if
/// the customer gave one.
class JobItem {
  const JobItem({
    required this.category,
    required this.quantity,
    this.lengthCm,
    this.widthCm,
    this.heightCm,
    this.weightKg,
  });

  final String category;
  final int quantity;
  final double? lengthCm;
  final double? widthCm;
  final double? heightCm;
  final double? weightKg;

  factory JobItem.fromJson(Map<String, Object?> json) {
    return JobItem(
      category: readString(json['category']),
      quantity: readInt(json['quantity'] ?? 1),
      lengthCm: readDoubleOrNull(json['lengthCm']),
      widthCm: readDoubleOrNull(json['widthCm']),
      heightCm: readDoubleOrNull(json['heightCm']),
      weightKg: readDoubleOrNull(json['weightKg']),
    );
  }
}
