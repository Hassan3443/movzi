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
  reversal,
  adjustment,
  cancellationFee,
  bonus,
}

WalletEntryKind walletEntryKindFromWire(String? wire) {
  switch (wire) {
    case 'commission':
      return WalletEntryKind.commission;
    case 'cash_commission_owed':
      return WalletEntryKind.cashCommissionOwed;
    case 'payout':
      return WalletEntryKind.payout;
    case 'payout_settled':
      return WalletEntryKind.payoutSettled;
    case 'deduction':
      return WalletEntryKind.deduction;
    case 'remittance':
      return WalletEntryKind.remittance;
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
  });

  final String id;
  final WalletEntryKind kind;

  /// Signed, in whole EGP. A commission row is negative to the driver, a
  /// payout row positive. The UI prints the sign, never recomputes it.
  final int amount;
  final DateTime at;
  final String? jobId;
  final String? label;

  factory WalletEntry.fromJson(Map<String, Object?> json) {
    return WalletEntry(
      id: readString(json['id']),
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
  });

  final String jobId;
  final DateTime at;
  final int gross;
  final int commission;
  final int payout;
  final String? vehicleCode;

  factory EarningsRow.fromJson(Map<String, Object?> json) {
    return EarningsRow(
      jobId: readString(json['jobId'] ?? json['id']),
      at: readDateOr(json['at'] ?? json['completedAt'], DateTime.now().toUtc()),
      gross: readInt(json['gross'] ?? json['total']),
      commission: readInt(json['commission']),
      payout: readInt(json['payout'] ?? json['driverPayout']),
      vehicleCode: readStringOrNull(json['vehicleCode']),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'jobId': jobId,
        'at': at.toUtc().toIso8601String(),
        'gross': gross,
        'commission': commission,
        'payout': payout,
        'vehicleCode': vehicleCode,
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
    return Earnings(
      total: readInt(json['total'] ?? json['payout']),
      commission: readInt(json['commission']),
      jobs: readInt(json['jobs'] ?? json['jobCount']),
      rows: readMapList(json['rows'] ?? json['jobs_list'])
          .map(EarningsRow.fromJson)
          .toList(growable: false),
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
