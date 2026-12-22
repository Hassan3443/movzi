import 'package:movzi_app/core/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/tokens.dart';
import '../../../data/state/request_flow_controller.dart';
import '../../../l10n/app_localizations.dart';
import '../../shared/photo_picker.dart';
import '../../shared/primary_action_button.dart';
import '../../shared/section_card.dart';
import '../../shared/responsive_sheet.dart';

/// Step 1: what is being moved, and a photo of it.
///
/// The screen opens on six things a person can point at rather than on a form.
/// Picking one opens the one question that matters for it - which piece, how
/// many, and (only if they want to be precise) how big - and the answer lands in
/// a list the customer can edit with a thumb. Photos and the loading hand sit
/// under the list, because they are additions to the load, not the load itself.
class StepWhat extends ConsumerWidget {
  const StepWhat({super.key});

  /// The categories the estimator prices. Every one of these has a rule on the
  /// server; nothing is offered here that the backend would silently price as
  /// «other».
  static const List<String> categories = <String>[
    'furniture',
    'appliance',
    'cartons',
    'stock',
    'other',
  ];

  /// The everyday words a customer uses for the thing in front of them. The API
  /// resolves each of these to its category rule and keeps its own Arabic name,
  /// so «كنبة» travels as «كنبة» and prices as furniture.
  static const Map<String, List<String>> presets = <String, List<String>>{
    'furniture': <String>['sofa', 'bed', 'wardrobe', 'table', 'chair', 'desk'],
    'appliance': <String>['fridge', 'washer', 'oven', 'ac', 'tv'],
  };

  static const List<String> furnitureKinds = <String>['sofa', 'bed', 'wardrobe', 'furniture'];

  static IconData categoryIcon(String category) {
    switch (category) {
      case 'furniture':
        return Icons.chair_alt_rounded;
      case 'appliance':
        return Icons.kitchen_rounded;
      case 'cartons':
        return Icons.inventory_2_rounded;
      case 'stock':
        return Icons.local_shipping_rounded;
      default:
        return Icons.more_horiz_rounded;
    }
  }

  static String categoryLabel(AppLocalizations l10n, String category) {
    switch (category) {
      case 'sofa':
        return l10n.furnitureSofa;
      case 'bed':
        return l10n.furnitureBed;
      case 'wardrobe':
        return l10n.furnitureWardrobe;
      case 'table':
        return l10n.furnitureTable;
      case 'chair':
        return l10n.furnitureChair;
      case 'desk':
        return l10n.furnitureDesk;
      case 'fridge':
        return l10n.applianceFridge;
      case 'washer':
        return l10n.applianceWasher;
      case 'oven':
        return l10n.applianceOven;
      case 'ac':
        return l10n.applianceAc;
      case 'tv':
        return l10n.applianceTv;
      case 'furniture':
        return l10n.categoryFurniture;
      case 'appliance':
        return l10n.categoryAppliance;
      case 'cartons':
        return l10n.categoryCartons;
      case 'stock':
        return l10n.categoryStock;
      default:
        return l10n.categoryOther;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final RequestDraft draft = ref.watch(requestFlowProvider);
    final RequestFlowController controller = ref.read(requestFlowProvider.notifier);
    final ThemeData theme = Theme.of(context);
    final int pieces = draft.items.fold<int>(0, (int sum, QuoteItemDraft i) => sum + i.quantity);

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.md,
        AppSpacing.screen,
        // The next-step bar floats over this list; the last card has to end
        // above it (Hassan, section 12).
        AppSpacing.stickyAction,
      ),
      children: <Widget>[
        // Six tiles, three to a row. The customer's first act is pointing at a
        // thing, not opening a form and describing it.
        _CategoryGrid(
          onPick: (String category) => _openSheet(context, ref, category: category),
        ),
        if (draft.items.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          SectionCard(
            title: l10n.itemsSelectedTitle,
            trailing: Text(
              l10n.countedPieces(pieces),
              style: theme.textTheme.bodySmall,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (int i = 0; i < draft.items.length; i++)
                  _ItemRow(
                    item: draft.items[i],
                    label: categoryLabel(l10n, draft.items[i].category),
                    onQuantity: (int value) => controller.updateItem(
                      i,
                      draft.items[i].copyWith(quantity: value),
                    ),
                    onEdit: () => _openSheet(
                      context,
                      ref,
                      category: _sheetCategoryFor(draft.items[i].category),
                      index: i,
                    ),
                    onRemove: () {
                      // Deleting a row is a small thing to want back: the item
                      // is held, the row goes, and the bar offers the one move
                      // that puts it back where it was.
                      final QuoteItemDraft removed = draft.items[i];
                      controller.removeItem(i);
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(SnackBar(
                          content: Text(l10n.itemRemoved),
                          action: SnackBarAction(
                            label: l10n.undo,
                            onPressed: () => controller.insertItem(i, removed),
                          ),
                        ));
                    },
                  ),
                const SizedBox(height: AppSpacing.xs),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: () => _openSheet(context, ref, category: 'furniture'),
                    icon: const Icon(Icons.add_rounded, size: AppSpacing.iconMd),
                    label: Text(l10n.addAnotherItem),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        SectionCard(
          title: l10n.photosTitle,
          // The empty picker already says there are no photos; printing it again
          // beside the title was the line Hassan asked to drop (section 12).
          trailing: draft.photoPaths.isEmpty
              ? null
              : Text(
                  l10n.photosAdded(draft.photoPaths.length),
                  style: theme.textTheme.bodySmall,
                ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[

              // A horizontal strip of thumbnails, not a card-sized camera box:
              // a photo is an optional addition, and it should cost one line of
              // the screen, not a third of it.
              SizedBox(
                height: AppSpacing.photo,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: <Widget>[
                    for (final String path in draft.photoPaths)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: AppSpacing.xs),
                        child: PhotoTile(
                          path: path,
                          onRemove: () {
                            // A photo is the one thing here the app cannot take
                            // again by itself, so removing it offers the way back.
                            controller.removePhoto(path);
                            ScaffoldMessenger.of(context)
                              ..hideCurrentSnackBar()
                              ..showSnackBar(SnackBar(
                                content: Text(l10n.photoRemoved),
                                action: SnackBarAction(
                                  label: l10n.undo,
                                  onPressed: () => controller.addPhoto(path),
                                ),
                              ));
                          },
                        ),
                      ),
                    if (draft.photoPaths.length < AppLimits.photos)
                      _PhotoTileButton(
                        icon: Icons.photo_camera_rounded,
                        label: l10n.addPhoto,
                        onTap: () async {
                          final String? path = await const PhotoPicker().pickFromCamera();
                          if (path != null) {
                            controller.addPhoto(path);
                          }
                        },
                      ),
                    if (draft.photoPaths.length < AppLimits.photos)
                      _PhotoTileButton(
                        icon: Icons.photo_library_outlined,
                        label: l10n.podPhotoFromGallery,
                        onTap: () async {
                          final String? path = await const PhotoPicker().pickFromGallery();
                          if (path != null) {
                            controller.addPhoto(path);
                          }
                        },
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        // One row, with the price the server will actually charge, read from the
        // canonical fee the backend prices with. It said 100 here and the server
        // said 100 too; the constant is named so the two can never drift.
        SectionCard(
          child: SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            value: draft.needsLoadingHelp,
            // The fee is one line under the question, once, and it is the fee
            // the server prices. Beside the switch it floated away from the
            // words it belongs to (Hassan, section 12).
            title: Text(l10n.needsLoadingHelp),
            subtitle: Text(
              '+${l10n.loadingHelpFee}',
              style: theme.textTheme.titleSmall?.copyWith(color: AppColors.deepGreen),
            ),
            onChanged: (bool value) => controller.setExtras(needsLoadingHelp: value),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        // The floor question belongs to a place, not to the load, and it moves to
        // the address step with the pickup and drop-off floors split apart. Until
        // the server prices two floors, it stays here and stays one number: the
        // screen does not ask for a second floor it cannot charge for.
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(l10n.stairsLabel, style: theme.textTheme.titleSmall),
                  ),
                  _Stepper(
                    value: draft.stairsFloors,
                    onChanged: (int value) => controller.setExtras(stairsFloors: value),
                    semanticDecrease: l10n.remove,
                    semanticIncrease: l10n.add,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.micro),
              Text(l10n.stairsHint, style: theme.textTheme.bodySmall),
            ],
          ),
        ),
      ],
    );
  }

  /// The category whose sheet a saved item opens in: a sofa reopens as
  /// furniture, so its presets are the ones on screen.
  String _sheetCategoryFor(String category) {
    for (final MapEntry<String, List<String>> entry in presets.entries) {
      if (entry.value.contains(category) || entry.key == category) {
        return entry.key;
      }
    }
    return category;
  }

  Future<void> _openSheet(
    BuildContext context,
    WidgetRef ref, {
    required String category,
    int? index,
  }) async {
    final RequestDraft draft = ref.read(requestFlowProvider);
    final QuoteItemDraft? existing = index == null ? null : draft.items[index];
    final QuoteItemDraft? result = await showSheet<QuoteItemDraft>(
      context,
      isScrollControlled: true,
      builder: (BuildContext context) => _CategorySheet(
        category: category,
        initial: existing,
      ),
    );
    if (result == null) {
      return;
    }
    final RequestFlowController controller = ref.read(requestFlowProvider.notifier);
    if (index == null) {
      controller.addItem(result);
    } else {
      controller.updateItem(index, result);
    }
  }
}

/// The things a load is made of: two across, then «أخرى» full width.
class _CategoryGrid extends StatelessWidget {
  const _CategoryGrid({required this.onPick});

  final ValueChanged<String> onPick;

  /// One category, as a tile. The same widget in the grid and in the full-width
  /// row, so the last option cannot look like a different kind of control.
  Widget _tile(BuildContext context, AppLocalizations l10n, ThemeData theme, String category) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: InkWell(
        onTap: () => onPick(category),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            border: Border.all(color: AppColors.outline, width: 1),
          ),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(StepWhat.categoryIcon(category),
                  size: AppSpacing.iconMd, color: AppColors.deepGreen),
              const SizedBox(width: AppSpacing.xs),
              Flexible(
                child: Text(
                  StepWhat.categoryLabel(l10n, category),
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    // Two columns once the text is scaled up: three Arabic labels at 200% do not
    // fit a third of a small phone, and a clipped label is worse than a taller
    // grid.
    final bool twoUp = MediaQuery.textScalerOf(context).scale(16) > 22;
    // Four things and an "other". Three across left the fifth tile alone on a
    // row of its own, which read as a grid that had run out (Hassan, section
    // 12): two across, then «أخرى» full width under them.
    final List<String> main = StepWhat.categories
        .where((String c) => c != 'other')
        .toList(growable: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: AppSpacing.xs,
          crossAxisSpacing: AppSpacing.xs,
          childAspectRatio: twoUp ? 2.4 : 2.0,
          children: <Widget>[
            for (final String category in main) _tile(context, l10n, theme, category),
          ],
        ),
        if (StepWhat.categories.contains('other')) ...<Widget>[
          const SizedBox(height: AppSpacing.xs),
          SizedBox(height: 64, child: _tile(context, l10n, theme, 'other')),
        ],
      ],
    );
  }
}

/// One row of the load: what it is, how many, and the two ways to change it.
class _ItemRow extends StatelessWidget {
  const _ItemRow({
    required this.item,
    required this.label,
    required this.onQuantity,
    required this.onEdit,
    required this.onRemove,
  });

  final QuoteItemDraft item;
  final String label;
  final ValueChanged<int> onQuantity;
  final VoidCallback onEdit;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
      child: Row(
        children: <Widget>[
          Icon(StepWhat.categoryIcon(item.category),
              size: AppSpacing.iconMd, color: AppColors.inkMuted),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: InkWell(
              onTap: onEdit,
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
          ),
          _Stepper(
            value: item.quantity,
            min: 1,
            max: AppLimits.quantity,
            onChanged: onQuantity,
            semanticDecrease: l10n.remove,
            semanticIncrease: l10n.add,
          ),
          IconButton(
            onPressed: onRemove,
            icon: const Icon(Icons.close_rounded,
                size: AppSpacing.iconSm, color: AppColors.inkMuted),
            tooltip: l10n.remove,
          ),
        ],
      ),
    );
  }
}

/// The one question a category asks: which piece, how many, how big.
class _CategorySheet extends StatefulWidget {
  const _CategorySheet({required this.category, this.initial});

  final String category;
  final QuoteItemDraft? initial;

  @override
  State<_CategorySheet> createState() => _CategorySheetState();
}

class _CategorySheetState extends State<_CategorySheet> {
  late String? _preset = StepWhat.presets[widget.category]?.contains(widget.initial?.category) ?? false
      ? widget.initial!.category
      : null;
  late int _quantity = widget.initial?.quantity ?? 1;
  bool _dimensions = false;
  late final TextEditingController _length =
      TextEditingController(text: widget.initial?.lengthCm?.toString() ?? '');
  late final TextEditingController _width =
      TextEditingController(text: widget.initial?.widthCm?.toString() ?? '');
  late final TextEditingController _height =
      TextEditingController(text: widget.initial?.heightCm?.toString() ?? '');
  late final TextEditingController _weight =
      TextEditingController(text: widget.initial?.weightKg?.toString() ?? '');

  @override
  void initState() {
    super.initState();
    _dimensions = widget.initial?.lengthCm != null ||
        widget.initial?.widthCm != null ||
        widget.initial?.heightCm != null ||
        widget.initial?.weightKg != null;
  }

  @override
  void dispose() {
    _length.dispose();
    _width.dispose();
    _height.dispose();
    _weight.dispose();
    super.dispose();
  }

  double? _parse(TextEditingController controller) {
    final String raw = controller.text.trim();
    if (raw.isEmpty) {
      return null;
    }
    return double.tryParse(raw);
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final List<String> presets = StepWhat.presets[widget.category] ?? const <String>[];
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                StepWhat.categoryLabel(l10n, widget.category),
                style: theme.textTheme.titleMedium,
              ),
              if (presets.isNotEmpty) ...<Widget>[
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: <Widget>[
                    for (final String preset in presets)
                      ChoiceChip(
                        label: Text(StepWhat.categoryLabel(l10n, preset)),
                        selected: _preset == preset,
                        onSelected: (_) => setState(() => _preset = preset),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(l10n.itemQuantity, style: theme.textTheme.titleSmall),
                  ),
                  _Stepper(
                    value: _quantity,
                    min: 1,
                    max: AppLimits.quantity,
                    onChanged: (int value) => setState(() => _quantity = value),
                    semanticDecrease: l10n.remove,
                    semanticIncrease: l10n.add,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              // Sizes stay folded away: a customer standing in front of a fridge
              // does not know its measurements, and the estimator does not need
              // them to choose a vehicle.
              InkWell(
                onTap: () => setState(() => _dimensions = !_dimensions),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        _dimensions ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                        size: AppSpacing.iconMd,
                        color: AppColors.deepGreen,
                      ),
                      const SizedBox(width: AppSpacing.xxs),
                      Text(l10n.dimensionsToggle, style: theme.textTheme.titleSmall),
                    ],
                  ),
                ),
              ),
              if (_dimensions) ...<Widget>[
                const SizedBox(height: AppSpacing.xxs),
                Text(l10n.dimensionsHint, style: theme.textTheme.bodySmall),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: <Widget>[
                    Expanded(child: _NumberField(controller: _length, label: l10n.itemLength)),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(child: _NumberField(controller: _width, label: l10n.itemWidth)),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(child: _NumberField(controller: _height, label: l10n.itemHeight)),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                _NumberField(controller: _weight, label: l10n.itemWeight),
              ],
              const SizedBox(height: AppSpacing.lg),
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(l10n.cancel),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    // The sheet's primary action is the app's primary action; a
                    // raw ElevatedButton took the theme's height but not the
                    // shared button's scaling, so at 200% its label clipped.
                    child: PrimaryActionButton(
                      label: widget.initial == null ? l10n.addToLoad : l10n.saveEdits,
                      onPressed: () {
                        Navigator.of(context).pop(
                          QuoteItemDraft(
                            // A named piece travels as itself: the API prices
                            // «كنبة» under the furniture rule and keeps its own
                            // name for it.
                            category: _preset ?? widget.category,
                            quantity: _quantity,
                            lengthCm: _parse(_length),
                            widthCm: _parse(_width),
                            heightCm: _parse(_height),
                            weightKg: _parse(_weight),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PhotoTileButton extends StatelessWidget {
  const _PhotoTileButton({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final BorderRadius radius = BorderRadius.circular(AppSpacing.radiusSm);
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: AppSpacing.xs),
      child: Material(
        color: AppColors.surface,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Container(
            width: AppSpacing.photo,
            height: AppSpacing.photo,
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(color: AppColors.divider, width: 1.4),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(icon, size: AppSpacing.iconMd, color: AppColors.deepGreen),
                const SizedBox(height: AppSpacing.xxs),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: AppColors.deepGreen),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NumberField extends StatelessWidget {
  const _NumberField({required this.controller, required this.label});

  final TextEditingController controller;
  final String label;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textDirection: TextDirection.ltr,
      inputFormatters: <TextInputFormatter>[
        FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
        LengthLimitingTextInputFormatter(AppLimits.dimensionDigits),
      ],
      decoration: InputDecoration(labelText: label, isDense: true),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.value,
    required this.onChanged,
    required this.semanticDecrease,
    required this.semanticIncrease,
    this.min = 0,
    this.max = AppLimits.floors,
  });

  final int value;
  final ValueChanged<int> onChanged;
  final String semanticDecrease;
  final String semanticIncrease;
  final int min;
  final int max;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        IconButton(
          onPressed: value > min ? () => onChanged(value - 1) : null,
          icon: const Icon(Icons.remove_circle_outline_rounded),
          tooltip: semanticDecrease,
          iconSize: AppSpacing.iconStep,
        ),
        SizedBox(
          width: AppSpacing.xl,
          child: Text(
            '$value',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        IconButton(
          onPressed: value < max ? () => onChanged(value + 1) : null,
          icon: const Icon(Icons.add_circle_outline_rounded),
          tooltip: semanticIncrease,
          iconSize: AppSpacing.iconStep,
        ),
      ],
    );
  }
}
