import 'dart:typed_data';

import 'package:movzi_app/core/material.dart';

import '../../core/theme/tokens.dart';
import '../../l10n/app_localizations.dart';
import '../shared/signature_pad.dart';

/// What the recipient handed back: his signature, or the fact that he would not
/// sign. Both are answers the driver has to act on, and neither is a delivery.
class RecipientSignOutcome {
  const RecipientSignOutcome.signed(this.png) : reportedProblem = false;

  const RecipientSignOutcome.problem()
      : png = null,
        reportedProblem = true;

  final Uint8List? png;
  final bool reportedProblem;
}

/// The phone changes hands here.
///
/// The screen is built for the person receiving the goods: who he is, which
/// shipment it is, what signing means, what he pays if it is cash, and the pad.
/// None of the driver's business is on it - no earnings, no wallet, no
/// commission, no navigation into the driver's app - because the driver's own
/// money is not the recipient's business and the phone is about to be his.
class RecipientSignScreen extends StatefulWidget {
  const RecipientSignScreen({
    required this.recipientName,
    required this.shipmentRef,
    this.amountLabel,
    super.key,
  });

  /// Null when the job has no recipient name; the greeting then drops the name
  /// rather than printing a placeholder.
  final String? recipientName;
  final String shipmentRef;

  /// Null on a prepaid job: there is nothing to pay and nothing to show.
  final String? amountLabel;

  @override
  State<RecipientSignScreen> createState() => _RecipientSignScreenState();
}

class _RecipientSignScreenState extends State<RecipientSignScreen> {
  final SignatureController _signature = SignatureController();
  final GlobalKey _padKey = GlobalKey();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // The pad is a controller, not form state: without this the confirm button
    // stayed grey under a finished signature, because nothing told the screen
    // that the first stroke had landed.
    _signature.addListener(_onInk);
  }

  void _onInk() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _signature.removeListener(_onInk);
    _signature.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    final RenderBox? box = _padKey.currentContext?.findRenderObject() as RenderBox?;
    final Size size = box?.size ?? AppSpacing.signature;
    setState(() => _busy = true);
    final Uint8List? png = await _signature.toPng(size: size);
    if (!mounted) {
      return;
    }
    if (png == null) {
      setState(() => _busy = false);
      return;
    }
    Navigator.of(context).pop<RecipientSignOutcome>(RecipientSignOutcome.signed(png));
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final String name = widget.recipientName ?? l10n.podReceiverFallback;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.recipientTitle),
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          tooltip: l10n.recipientBack,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.driverScreen,
            AppSpacing.sm,
            AppSpacing.driverScreen,
            AppSpacing.sm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                l10n.recipientGreeting(name),
                style: theme.textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink),
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(widget.shipmentRef, style: theme.textTheme.bodySmall),
              const SizedBox(height: AppSpacing.sm),
              Text(l10n.recipientBody, style: theme.textTheme.bodyMedium),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                l10n.recipientMeaning,
                style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
              ),
              if (widget.amountLabel != null) ...<Widget>[
                const SizedBox(height: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: AppColors.greenTint,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  ),
                  child: Row(
                    children: <Widget>[
                      const Icon(Icons.payments_outlined, color: AppColors.deepGreen),
                      const SizedBox(width: AppSpacing.xs),
                      Text(l10n.recipientPay, style: theme.textTheme.bodyMedium),
                      const Spacer(),
                      Text(
                        widget.amountLabel!,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              // The pad takes the rest of the screen: the receiver's finger is
              // the pen, and a short box turns a signature into a scribble.
              Expanded(
                child: SignaturePad(
                  key: _padKey,
                  controller: _signature,
                  height: double.infinity,
                  placeholder: l10n.podSignHere,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: <Widget>[
                  TextButton(
                    onPressed: _signature.canUndo
                        ? () => setState(_signature.undo)
                        : null,
                    child: Text(l10n.podUndo),
                  ),
                  TextButton(
                    onPressed: _signature.isEmpty
                        ? null
                        : () => setState(_signature.clear),
                    child: Text(l10n.podSignatureClear),
                  ),
                ],
              ),
              FilledButton.icon(
                onPressed: _busy || !_signature.isSigned ? null : _confirm,
                icon: const Icon(Icons.check_rounded),
                label: Text(l10n.recipientConfirm),
              ),
              // A receiver who will not sign is not a dead end: the driver still
              // has to record what happened at the door.
              TextButton.icon(
                onPressed: _busy
                    ? null
                    : () => Navigator.of(context)
                        .pop<RecipientSignOutcome>(const RecipientSignOutcome.problem()),
                icon: const Icon(Icons.report_problem_outlined),
                label: Text(l10n.podProblem),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
