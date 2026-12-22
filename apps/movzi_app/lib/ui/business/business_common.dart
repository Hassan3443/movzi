import 'package:movzi_app/core/material.dart';

import '../../core/theme/tokens.dart';
import '../../data/models/business.dart';
import '../../l10n/app_localizations.dart';
import '../shared/money_text.dart';

/// Two radii, kept together so every business surface rounds the same way.
const double _radiusCard = 14;
const double _radiusChip = 8;

/// Shared pieces of the MOVZI Business surfaces: the words for a role and a
/// status, the small badge a company row carries, and the money row that knows
/// whether this person is allowed to see an amount at all.

String businessRoleLabel(AppLocalizations l10n, String role) {
  switch (role) {
    case 'owner':
      return l10n.bizRoleOwner;
    case 'manager':
      return l10n.bizRoleManager;
    case 'accountant':
      return l10n.bizRoleAccountant;
    case 'dispatcher':
      return l10n.bizRoleDispatcher;
    default:
      // Never a real role's name as a fallback. If the server's role word is
      // missing or new, the honest answer is that the app does not know it, and
      // an unknown role is treated as holding no capability at all.
      return l10n.bizRoleUnknown;
  }
}

String businessCategoryLabel(AppLocalizations l10n, String? category) {
  switch (category) {
    case 'furniture':
      return l10n.bizCatFurniture;
    case 'appliances':
      return l10n.bizCatAppliances;
    case 'wholesale':
      return l10n.bizCatWholesale;
    case 'ecommerce':
      return l10n.bizCatEcommerce;
    case 'factory':
      return l10n.bizCatFactory;
    case 'warehouse':
      return l10n.bizCatWarehouse;
    case 'equipment':
      return l10n.bizCatEquipment;
    default:
      return l10n.bizCatOther;
  }
}

/// The status of a shipment in the company's words. The driver's own vocabulary
/// is deliberately different ("استلمت" vs "في الطريق للتحميل"), because a
/// dispatcher reads a queue and a driver reads the next thing to do.
String businessStatusLabel(AppLocalizations l10n, String status) {
  switch (status) {
    case 'quoted':
      return l10n.bizStatusQuoted;
    case 'requested':
      return l10n.bizStatusRequested;
    case 'assigned':
      return l10n.bizStatusAssigned;
    case 'en_route_pickup':
      return l10n.bizStatusEnRoute;
    case 'at_pickup':
      return l10n.bizStatusAtPickup;
    case 'loaded':
      return l10n.bizStatusLoaded;
    case 'in_transit':
      return l10n.bizStatusInTransit;
    case 'at_dropoff':
      return l10n.bizStatusAtDropoff;
    case 'delivered':
      return l10n.bizStatusDelivered;
    case 'completed':
      return l10n.bizStatusCompleted;
    case 'cancelled':
      return l10n.bizStatusCancelled;
    case 'expired':
      return l10n.bizStatusExpired;
    case 'disputed':
      return l10n.bizStatusDisputed;
    default:
      return status;
  }
}

/// The colour a status carries. Live moves are green, a finished one is quiet,
/// a cancelled one is grey, and anything waiting on a person is amber.
Color businessStatusColor(String status) {
  switch (status) {
    case 'requested':
    case 'at_dropoff':
    case 'delivered':
      return AppColors.warning;
    case 'assigned':
    case 'en_route_pickup':
    case 'at_pickup':
    case 'loaded':
    case 'in_transit':
      return AppColors.deepGreen;
    case 'completed':
      return AppColors.greenTint;
    case 'cancelled':
    case 'expired':
      return AppColors.inkMuted;
    default:
      return AppColors.inkMuted;
  }
}

/// What kind of thing a count is counting.
enum BusinessCount { branches, customers, templates, members, shipments, pieces }

/// A count with its noun, in the shape the language actually uses.
///
/// Arabic does not say "3 فروع" by appending a suffix: it has a dual, a plural for
/// three to ten and a singular-accusative for eleven and up. A screen that prints a
/// bare "3" makes the reader guess what the three are, which is exactly the
/// complaint on the branches page. The forms live in the catalogue so the glyph and
/// numeral checks still see them.
String businessCountLabel(AppLocalizations l10n, BusinessCount kind, int n) {
  if (n == 0) {
    switch (kind) {
      case BusinessCount.branches:
        return l10n.bizCountBranchesZero;
      case BusinessCount.customers:
        return l10n.bizCountCustomersZero;
      case BusinessCount.templates:
        return l10n.bizCountTemplatesZero;
      case BusinessCount.members:
        return l10n.bizCountMembersZero;
      case BusinessCount.shipments:
        return l10n.bizCountShipmentsZero;
      case BusinessCount.pieces:
        return l10n.bizCountPiecesZero;
    }
  }
  if (n == 1) {
    switch (kind) {
      case BusinessCount.branches:
        return l10n.bizCountBranchesOne;
      case BusinessCount.customers:
        return l10n.bizCountCustomersOne;
      case BusinessCount.templates:
        return l10n.bizCountTemplatesOne;
      case BusinessCount.members:
        return l10n.bizCountMembersOne;
      case BusinessCount.shipments:
        return l10n.bizCountShipmentsOne;
      case BusinessCount.pieces:
        return l10n.bizCountPiecesOne;
    }
  }
  if (n == 2) {
    switch (kind) {
      case BusinessCount.branches:
        return l10n.bizCountBranchesTwo;
      case BusinessCount.customers:
        return l10n.bizCountCustomersTwo;
      case BusinessCount.templates:
        return l10n.bizCountTemplatesTwo;
      case BusinessCount.members:
        return l10n.bizCountMembersTwo;
      case BusinessCount.shipments:
        return l10n.bizCountShipmentsTwo;
      case BusinessCount.pieces:
        return l10n.bizCountPiecesTwo;
    }
  }
  // Three to ten takes the plural, eleven and up the singular. English collapses
  // both into the same plural, which the catalogue already does.
  final bool few = n >= 3 && n <= 10;
  switch (kind) {
    case BusinessCount.branches:
      return few ? l10n.bizCountBranchesFew('$n') : l10n.bizCountBranchesMany('$n');
    case BusinessCount.customers:
      return few ? l10n.bizCountCustomersFew('$n') : l10n.bizCountCustomersMany('$n');
    case BusinessCount.templates:
      return few ? l10n.bizCountTemplatesFew('$n') : l10n.bizCountTemplatesMany('$n');
    case BusinessCount.members:
      return few ? l10n.bizCountMembersFew('$n') : l10n.bizCountMembersMany('$n');
    case BusinessCount.shipments:
      return few ? l10n.bizCountShipmentsFew('$n') : l10n.bizCountShipmentsMany('$n');
    case BusinessCount.pieces:
      return few ? l10n.bizCountPiecesFew('$n') : l10n.bizCountPiecesMany('$n');
  }
}

/// A date the way a person says it: «15 ديسمبر», not «12-15».
///
/// The app is in Cairo and reads Arabic; a bare month-day pair in the middle of an
/// Arabic sentence is a number to decode, not a date to read. The digits stay
/// Latin, like every other number in the product.
String businessDate(AppLocalizations l10n, DateTime at) {
  final DateTime local = at.toLocal();
  final String month = <String>[
    l10n.bizMonth1,
    l10n.bizMonth2,
    l10n.bizMonth3,
    l10n.bizMonth4,
    l10n.bizMonth5,
    l10n.bizMonth6,
    l10n.bizMonth7,
    l10n.bizMonth8,
    l10n.bizMonth9,
    l10n.bizMonth10,
    l10n.bizMonth11,
    l10n.bizMonth12,
  ][local.month - 1];
  return '${local.day} $month';
}

/// The hour a pickup is due, without the date.
String businessTime(AppLocalizations l10n, DateTime at) {
  final DateTime local = at.toLocal();
  final int hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final String minute = local.minute.toString().padLeft(2, '0');
  final String suffix = local.hour < 12 ? l10n.bizTimeAm : l10n.bizTimePm;
  return '$hour12:$minute $suffix';
}

/// A date and the hour it is due, for a scheduled pickup.
String businessDateTime(AppLocalizations l10n, DateTime at) {
  final DateTime local = at.toLocal();
  final int hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final String minute = local.minute.toString().padLeft(2, '0');
  final String suffix = local.hour < 12 ? l10n.bizTimeAm : l10n.bizTimePm;
  return '${businessDate(l10n, local)} · $hour12:$minute $suffix';
}

/// A phone number that reads left to right inside an Arabic sentence.
///
/// In an RTL paragraph a bare "+201112223334" is laid out from the wrong end and
/// the plus lands after the last digit. The isolate markers keep the number LTR
/// without flipping the words around it, and the groups make it readable.
String businessPhone(String raw) {
  final String digits = raw.replaceAll(RegExp(r'[^0-9+]'), '');
  if (digits.isEmpty) return raw;
  String grouped = digits;
  final bool international = digits.startsWith('+20') && digits.length == 13;
  if (international) {
    grouped = '+20 ${digits.substring(3, 6)} ${digits.substring(6, 9)} ${digits.substring(9)}';
  } else if (digits.startsWith('+') && digits.length > 6) {
    grouped = '${digits.substring(0, 3)} ${digits.substring(3, 6)} ${digits.substring(6)}';
  } else if (digits.length == 11) {
    grouped = '${digits.substring(0, 4)} ${digits.substring(4, 7)} ${digits.substring(7)}';
  }
  return '\u2066$grouped\u2069';
}

class BusinessStatusChip extends StatelessWidget {
  const BusinessStatusChip({required this.status, super.key});

  final String status;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final Color tone = businessStatusColor(status);
    final bool quiet = status == 'completed';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: 2),
      decoration: BoxDecoration(
        color: quiet ? AppColors.greenTint : tone.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(_radiusChip),
        border: Border.all(color: quiet ? AppColors.greenTint : tone.withValues(alpha: 0.25)),
      ),
      child: Text(
        businessStatusLabel(l10n, status),
        style: Theme.of(context)
            .textTheme
            .labelSmall
            ?.copyWith(color: quiet ? AppColors.deepGreen : tone, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// A company's mark: its logo when it has one, its initials when it does not.
class BusinessAvatar extends StatelessWidget {
  const BusinessAvatar({required this.workspace, this.size = 44, super.key});

  final BusinessWorkspace workspace;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.deepGreen,
        borderRadius: BorderRadius.circular(size / 3.2),
      ),
      child: Text(
        workspace.initials,
        // The face comes from the theme, never from a bare TextStyle: an unnamed
        // family falls back to one without Arabic and draws boxes.
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: AppColors.lime,
              fontWeight: FontWeight.w700,
              fontSize: size * 0.34,
            ),
        textAlign: TextAlign.center,
      ),
    );
  }
}

/// An amount, or the honest absence of one.
///
/// A dispatcher's screen does not print a zero where the server sent nothing:
/// "no access to cost" and "costs nothing" are different facts, and a zero would
/// teach a dispatcher that the company paid nothing for a move.
class BusinessMoney extends StatelessWidget {
  const BusinessMoney({required this.amount, this.style, this.compact = false, super.key});

  final int? amount;
  final TextStyle? style;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool arabic = Localizations.localeOf(context).languageCode == 'ar';
    if (amount == null) {
      return Text(
        l10n.bizCostHidden,
        style: (style ?? Theme.of(context).textTheme.bodySmall)
            ?.copyWith(color: AppColors.inkMuted),
      );
    }
    return MoneyText(amount!, arabic: arabic, style: style, compact: compact);
  }
}

/// One metric on the business home: a label, a number, and at most one line of
/// context. The cards are deliberately the same height so the row reads as a
/// row rather than as four boxes of different sizes.
class BusinessMetric extends StatelessWidget {
  const BusinessMetric({
    required this.label,
    this.value,
    this.note,
    this.tone = AppColors.deepGreen,
    this.money,
    this.icon,
    super.key,
  });

  final String label;

  /// The tile's mark: a distinct icon per metric so the row is readable at a
  /// glance instead of four boxes that differ only in their label.
  final IconData? icon;

  /// The number as text. Null when the card shows money instead.
  final String? value;
  final String? note;
  final Color tone;
  final int? money;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 92),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(_radiusCard),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Row(
            children: <Widget>[
              if (icon != null) ...<Widget>[
                Icon(icon, size: 16, color: tone.withValues(alpha: 0.9)),
                const SizedBox(width: 4),
              ],
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
                  maxLines: 2,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          if (money != null)
            BusinessMoney(
              amount: money,
              style: theme.textTheme.titleLarge?.copyWith(color: tone, fontWeight: FontWeight.w700),
            )
          else
            Text(
              value ?? '—',
              style: theme.textTheme.titleLarge?.copyWith(color: tone, fontWeight: FontWeight.w700),
            ),
          if (note != null) ...<Widget>[
            const SizedBox(height: 2),
            Text(
              note!,
              style: theme.textTheme.labelSmall?.copyWith(color: AppColors.inkMuted),
              maxLines: 2,
            ),
          ],
        ],
      ),
    );
  }
}

/// The green card that carries a company's name on its own screens.
class BusinessHeaderCard extends StatelessWidget {
  const BusinessHeaderCard({
    required this.workspace,
    required this.onSwitch,
    this.branchLabel,
    this.trailing,
    super.key,
  });

  final BusinessWorkspace workspace;
  final VoidCallback onSwitch;
  final String? branchLabel;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.screen, vertical: AppSpacing.xs),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.deepGreen,
        borderRadius: BorderRadius.circular(_radiusCard),
      ),
      child: Row(
        children: <Widget>[
          BusinessAvatar(workspace: workspace, size: 48),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  workspace.name,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  <String>[
                    businessRoleLabel(l10n, workspace.role),
                    if (branchLabel != null) branchLabel!,
                  ].join(' · '),
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: AppColors.limeTint),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if (trailing != null) trailing!,
          IconButton(
            onPressed: onSwitch,
            tooltip: l10n.bizWorkspaceTitle,
            icon: const Icon(Icons.swap_horiz_rounded, color: AppColors.lime),
          ),
        ],
      ),
    );
  }
}

/// The white surface a list of rows sits on.
///
/// Every management page is the same shape: one card, rows divided by hairlines,
/// 16 of padding inside. Without it the rows float on the page background and the
/// screen reads as unfinished, which is what the branches page looked like.
class BusinessListCard extends StatelessWidget {
  const BusinessListCard({required this.children, this.padding, super.key});

  final List<Widget> children;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final List<Widget> spaced = <Widget>[];
    for (int i = 0; i < children.length; i++) {
      if (i > 0) {
        spaced.add(const Divider(height: 1, thickness: 1, color: AppColors.divider));
      }
      spaced.add(children[i]);
    }
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.screen, vertical: AppSpacing.xs),
      padding: padding ?? EdgeInsets.zero,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(_radiusCard),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(children: spaced),
    );
  }
}

/// One row inside [BusinessListCard]: a tinted icon, a name, the facts under it,
/// and whatever the row is for on the far side.
class BusinessRow extends StatelessWidget {
  const BusinessRow({
    required this.icon,
    required this.title,
    this.subtitle,
    this.detail,
    this.trailing,
    this.onTap,
    this.tone = AppColors.deepGreen,
    super.key,
  });

  final IconData icon;
  final String title;
  final String? subtitle;

  /// The long line under the title: an address, a note. It wraps rather than
  /// ending in an ellipsis, because a truncated address is a fact the person
  /// cannot use.
  final String? detail;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(_radiusCard),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: tone.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(_radiusChip),
              ),
              child: Icon(icon, size: 20, color: tone),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                    maxLines: 2,
                  ),
                  if (subtitle != null) ...<Widget>[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
                      maxLines: 2,
                    ),
                  ],
                  if (detail != null) ...<Widget>[
                    const SizedBox(height: 4),
                    Text(
                      detail!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.ink,
                        height: 1.5,
                      ),
                      maxLines: 3,
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...<Widget>[
              const SizedBox(width: AppSpacing.xs),
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: trailing,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A member's state in the company, in words rather than the server's enum.
String businessMemberStatusLabel(AppLocalizations l10n, String status) {
  switch (status) {
    case 'suspended':
      return l10n.bizMemberSuspended;
    case 'removed':
      return l10n.bizMemberRemoved;
    default:
      return status;
  }
}

/// A small quiet label: "main branch", "archived", a kind of branch.
class BusinessTag extends StatelessWidget {
  const BusinessTag({required this.label, this.tone = AppColors.inkMuted, super.key});

  final String label;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(_radiusChip),
      ),
      child: Text(
        label,
        style: Theme.of(context)
            .textTheme
            .labelSmall
            ?.copyWith(color: tone, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// The section title used inside a business page, with an optional action.
class BusinessSection extends StatelessWidget {
  const BusinessSection({required this.title, this.action, this.child, super.key});

  final String title;
  final Widget? action;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.screen, AppSpacing.sm, AppSpacing.screen, AppSpacing.xs),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              if (action != null) action!,
            ],
          ),
        ),
        if (child != null) child!,
      ],
    );
  }
}
