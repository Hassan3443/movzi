import '../../core/formatting/cairo_date.dart';
import 'json_utils.dart';

/// The ledger kinds the API actually returns. It used to know four of them, so
/// everything else - cash commission owed, a deduction out of a payout, a
/// remittance, the settlement marker, a reversal, a cancellation fee - fell into
/// `adjustment` and printed the server's English note instead of a label.
enum WalletEntryKind {
  commission,
  cashCommissionOwed,
  payout,
  payoutSettled,
  deduction,
  remittance,
  payoutWithdrawal,
  reversal,
  adjustment,
  cancellationFee,
  bonus,
}

WalletEntryKind walletEntryKindFromWire(String? wire) {
  switch (wire) {
    case 'commission':
      return WalletEntryKind.commission;
    case 'cashCommissionOwed':
    case 'cash_commission_owed':
      return WalletEntryKind.cashCommissionOwed;
    case 'payout':
      return WalletEntryKind.payout;
    case 'payoutSettled':
    case 'payout_settled':
      return WalletEntryKind.payoutSettled;
    case 'deduction':
      return WalletEntryKind.deduction;
    case 'remittance':
      return WalletEntryKind.remittance;
    // What the server writes when ops records the transfer to the driver's
    // InstaPay or wallet. Without this case it fell to `adjustment`, which is a
    // credit: a withdrawal of 100 EGP printed as +100 in green.
    case 'payoutWithdrawal':
    case 'payout_withdrawal':
      return WalletEntryKind.payoutWithdrawal;
    case 'reversal':
      return WalletEntryKind.reversal;
    case 'cancellation_fee':
      return WalletEntryKind.cancellationFee;
    case 'bonus':
      return WalletEntryKind.bonus;
    default:
      return WalletEntryKind.adjustment;
  }
}

class WalletEntry {
  const WalletEntry({
    required this.id,
    required this.kind,
    required this.amount,
    required this.at,
    this.jobId,
    this.label,
    this.channel,
    this.status,
  });

  final String id;
  final WalletEntryKind kind;
  final String? channel;
  final String? status;

  /// The platform ledger uses positive magnitudes even for money owed.
  int get driverAmount => switch (kind) {
        WalletEntryKind.commission ||
        WalletEntryKind.cashCommissionOwed ||
        WalletEntryKind.deduction ||
        WalletEntryKind.remittance ||
        WalletEntryKind.payoutWithdrawal =>
          -amount.abs(),
        WalletEntryKind.payoutSettled => 0,
        _ => amount,
      };

  /// Original platform amount in whole EGP. Use driverAmount for display.
  final int amount;
  final DateTime at;
  final String? jobId;
  final String? label;

  factory WalletEntry.fromJson(Map<String, Object?> json) {
    return WalletEntry(
      id: readString(json['id']),
      channel: readStringOrNull(json['channel']),
      status: readStringOrNull(json['status']),
      kind: walletEntryKindFromWire(readStringOrNull(json['kind'] ?? json['type'])),
      amount: readInt(json['amount']),
      at: readDateOr(json['at'] ?? json['createdAt'], DateTime.now().toUtc()),
      jobId: readStringOrNull(json['jobId']),
      label: readStringOrNull(json['label'] ?? json['note']),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'kind': kind.name,
        'channel': channel,
        'status': status,
        'amount': amount,
        'at': at.toUtc().toIso8601String(),
        'jobId': jobId,
        'label': label,
      };
}

class Wallet {
  const Wallet({
    required this.balance,
    required this.pendingPayout,
    required this.commissionOwed,
    required this.entries,
    this.commissionCap,
  });

  final int balance;
  final int pendingPayout;
  final int commissionOwed;
  final List<WalletEntry> entries;

  /// The cap after which the API stops accepting jobs for this driver, when
  /// it is sent. The wallet warns before the driver hits it.
  final int? commissionCap;

  bool get nearCommissionCap =>
      commissionCap != null && commissionOwed >= (commissionCap! * 0.8).round();

  factory Wallet.fromJson(Map<String, Object?> json) {
    return Wallet(
      balance: readInt(json['balance']),
      pendingPayout: readInt(json['pendingPayout']),
      commissionOwed: readInt(json['commissionOwed']),
      entries: readMapList(json['entries']).map(WalletEntry.fromJson).toList(growable: false),
      commissionCap: readIntOrNull(json['commissionCap']),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'balance': balance,
        'pendingPayout': pendingPayout,
        'commissionOwed': commissionOwed,
        'entries': entries.map((WalletEntry e) => e.toJson()).toList(),
        'commissionCap': commissionCap,
      };
}

/// One job's contribution to a period, for the per-load earnings table.
class EarningsRow {
  const EarningsRow({
    required this.jobId,
    required this.at,
    required this.gross,
    required this.commission,
    required this.payout,
    this.vehicleCode,
    this.paymentMethod,
  });

  final String jobId;
  final DateTime at;
  final int gross;
  final int commission;
  final int payout;
  final String? vehicleCode;

  /// How the move was paid. Cash means the driver already holds that money, so
  /// it is earnings but not wallet balance, and the screen has to say which.
  final String? paymentMethod;

  factory EarningsRow.fromJson(Map<String, Object?> json) {
    return EarningsRow(
      jobId: readString(json['jobId'] ?? json['id']),
      at: readDateOr(json['at'] ?? json['completedAt'], DateTime.now().toUtc()),
      gross: readInt(json['gross'] ?? json['total']),
      commission: readInt(json['commission']),
      payout: readInt(json['payout'] ?? json['driverPayout']),
      vehicleCode: readStringOrNull(json['vehicleCode']),
      paymentMethod: readStringOrNull(json['paymentMethod']),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'jobId': jobId,
        'at': at.toUtc().toIso8601String(),
        'gross': gross,
        'commission': commission,
        'payout': payout,
        'vehicleCode': vehicleCode,
        'paymentMethod': paymentMethod,
      };
}

class Earnings {
  const Earnings({
    required this.total,
    required this.commission,
    required this.jobs,
    required this.rows,
    this.from,
    this.to,
  });

  final int total;
  final int commission;
  final int jobs;
  final List<EarningsRow> rows;
  final DateTime? from;
  final DateTime? to;

  factory Earnings.fromJson(Map<String, Object?> json) {
    final totals = readMap(json['totals']);
    final trips = json['jobs'];
    final rows = readMapList(trips is List ? trips : json['rows'] ?? json['jobs_list'])
        .map(EarningsRow.fromJson)
        .toList(growable: false);
    return Earnings(
      total: readInt(totals['payout'] ?? json['total'] ?? json['payout']),
      commission: readInt(totals['commission'] ?? json['commission']),
      jobs: readInt(totals['jobs'] ?? (trips is num ? trips : json['jobCount'] ?? rows.length)),
      rows: rows,
      from: readDate(json['from']),
      to: readDate(json['to']),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'total': total,
        'commission': commission,
        'jobs': jobs,
        'rows': rows.map((EarningsRow e) => e.toJson()).toList(),
        'from': from?.toUtc().toIso8601String(),
        'to': to?.toUtc().toIso8601String(),
      };
}


/// A driver asking for their balance, and the terms they are asking under.
/// The terms come from the server so the screen never states a rule the payout
/// run does not follow.
class PayoutRequest {
  const PayoutRequest({
    required this.id,
    required this.amount,
    required this.channel,
    required this.status,
    required this.requestedAt,
    this.paidAt,
    this.destination,
    this.reference,
    this.failureReason,
  });

  final String id;
  final int amount;
  final String channel;
  final String status;
  final DateTime requestedAt;
  final DateTime? paidAt;
  final String? destination;

  /// The transfer reference ops recorded when the money went out.
  final String? reference;

  /// Why a rejected transfer did not go through, in the ops user's words.
  final String? failureReason;

  bool get isOpen => status == 'requested' || status == 'processing';
  bool get isFailed => status == 'failed';

  factory PayoutRequest.fromJson(Map<String, Object?> json) {
    return PayoutRequest(
      id: readString(json['id']),
      amount: readInt(json['amount']),
      channel: readString(json['channel']),
      status: readString(json['status']),
      // createdAt is what the fixture used to send; the API sends requestedAt.
      // The fallback is the pinned clock, not the wall clock: a missing
      // timestamp used to print as "requested today, just now".
      requestedAt: readDateOr(
          json['requestedAt'] ?? json['createdAt'], CairoDate.now.toUtc()),
      paidAt: json['paidAt'] == null ? null : readDateOr(json['paidAt'], DateTime.now().toUtc()),
      destination: readStringOrNull(json['destination']),
      reference: readStringOrNull(json['reference']),
      failureReason: readStringOrNull(json['failureReason']),
    );
  }
}

class PayoutInfo {
  const PayoutInfo({
    required this.minAmount,
    required this.fee,
    required this.balance,
    required this.canRequest,
    required this.requests,
    this.available = true,
    this.unavailableReason,
    this.reserved = 0,
    this.availableToWithdraw = 0,
    this.channels = const <String>['instapay', 'wallet', 'bank'],
  });

  final int minAmount;
  final int fee;
  final int balance;
  final bool canRequest;
  final List<PayoutRequest> requests;

  /// Whether the platform is taking payout requests at all. False while the payout
  /// route is unfinished (audit page 10): the balance is still shown, the ask is not.
  final bool available;

  /// The server's own sentence for why the ask is closed, when it is.
  final String? unavailableReason;

  /// Money held for a request that has not been paid or failed yet, and what is left to
  /// ask for. The balance does not move when a request is made; the reservation does.
  final int reserved;
  final int availableToWithdraw;

  /// InstaPay, mobile wallet, bank transfer - whatever the server says it pays on.
  final List<String> channels;

  factory PayoutInfo.fromJson(Map<String, Object?> json) {
    final Map<String, Object?> terms = readMap(json['terms']);
    return PayoutInfo(
      minAmount: readInt(terms['minAmount']),
      fee: readInt(terms['fee']),
      balance: readInt(json['balance']),
      canRequest: json['canRequest'] == true,
      available: json['payoutAvailable'] != false,
      unavailableReason: readStringOrNull(json['unavailableReason']),
      reserved: readIntOrNull(json['reserved']) ?? 0,
      availableToWithdraw: readIntOrNull(json['available']) ?? readInt(json['balance']),
      channels: (terms['channels'] as List<Object?>? ?? const <Object?>['instapay', 'wallet', 'bank'])
          .map((Object? c) => '$c')
          .toList(growable: false),
      requests: readMapList(json['requests'])
          .map(PayoutRequest.fromJson)
          .toList(growable: false),
    );
  }
}
