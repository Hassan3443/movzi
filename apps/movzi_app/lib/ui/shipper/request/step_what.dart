import 'package:movzi_app/core/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/tokens.dart';
import '../../../data/state/request_flow_controller.dart';
import '../../../l10n/app_localizations.dart';
import '../../shared/photo_picker.dart';
import '../../shared/section_card.dart';
import '../../shared/responsive_sheet.dart';

/// Step 1: what is being moved, and a photo of it.
///
/// The photo is the point of the product: it is stored as evidence, and the
/// estimator prices from the item list. Asking for dimensions is optional
/// because a customer standing in front of a fridge does not know them.
class StepWhat extends ConsumerWidget {
  const StepWhat({super.key});

  static const List<String> categories = <String>[
    'furniture',
    'appliance',
    'cartons',
    'stock',
    'other',
  ];

  /// What «أثاث» actually is, asked once, because a sofa and a wardrobe are the
  /// same price band but not the same job. The API already resolves these words
  /// to the furniture rule and keeps its own Arabic name for each, so the item
  /// travels as «كنبة» rather than as a generic piece of furniture.
  static const List<String> furnitureKinds = <String>['sofa', 'bed', 'wardrobe', 'furniture'];

  static String categoryLabel(AppLocalizations l10n, String category) {
    switch (category) {
      case 'sofa':
        return l10n.furnitureSofa;
      case 'bed':
        return l10n.furnitureBed;
      case 'wardrobe':
        return l10n.furnitureWardrobe;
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

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.md,
        AppSpacing.screen,
        AppSpacing.lg,
      ),
      children: <Widget>[
        Text(l10n.whatSubtitle, style: theme.textTheme.bodyMedium),
        const SizedBox(height: AppSpacing.md),
        SectionCard(
          title: l10n.itemCategoryLabel,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (draft.items.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  child: Text(
                    l10n.firstItem,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              for (int i = 0; i < draft.items.length; i++)
                _ItemRow(
                  item: draft.items[i],
                  label: categoryLabel(l10n, draft.items[i].category),
                  quantity: l10n.itemQuantity,
                  onEdit: () => _openEditor(context, ref, index: i),
                  onRemove: () {
                    // Deleting a row is a small thing to want back: the item is
                    // held, the row goes, and the bar offers the one move that
                    // puts it back where it was.
                    final QuoteItemDraft removed = draft.items[i];
                    controller.removeItem(i);
                    final AppLocalizations l10n = AppLocalizations.of(context);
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
              const SizedBox(height: AppSpacing.sm),
              if (draft.items.isEmpty)
                ElevatedButton.icon(
                  onPressed: () => _openEditor(context, ref),
                  icon: const Icon(Icons.add_rounded),
                  label: Text(l10n.addItem),
                )
              else
                OutlinedButton.icon(
                  onPressed: () => _openEditor(context, ref),
                  icon: const Icon(Icons.add_rounded, size: AppSpacing.iconMd),
                  label: Text(l10n.addItem),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        SectionCard(
          title: l10n.photosTitle,
          trailing: Text(
            l10n.photosCount('${draft.photoPaths.length}'),
            style: theme.textTheme.bodySmall,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(l10n.photosSubtitle, style: theme.textTheme.bodyMedium),
              const SizedBox(height: AppSpacing.sm),
              // With no photos yet the card was one small tile at one end of a
              // wide empty white band. The empty state is a full-width slot
              // that says what it wants, and the tile grid appears once there is
              // a photo to show.
              if (draft.photoPaths.isEmpty)
                _PhotoSlot(
                  label: l10n.addPhoto,
                  onTap: () async {
                    final String? path = await const PhotoPicker().pickFromCamera();
                    if (path != null) {
                      controller.addPhoto(path);
                    }
                  },
                )
              else
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: <Widget>[
                  for (final String path in draft.photoPaths)
                    PhotoTile(
                      path: path,
                      onRemove: () {
                        // A photo is the one thing here the app cannot take
                        // again by itself, so removing it offers the way back
                        // before the slot closes.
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
                  if (draft.photoPaths.length < AppLimits.photos)
                    AddPhotoTile(
                      label: l10n.addPhoto,
                      onTap: () async {
                        final String? path = await const PhotoPicker().pickFromCamera();
                        if (path != null) {
                          controller.addPhoto(path);
                        }
                      },
                    ),
                ],
              ),
              // The second path, its own tap: a picker started after an await has
              // lost the gesture that lets a browser open it, so the gallery
              // cannot live inside the camera tap. Same place on every card that
              // asks for a photo.
              if (draft.photoPaths.length < AppLimits.photos)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: () async {
                      final String? path = await const PhotoPicker().pickFromGallery();
                      if (path != null) {
                        controller.addPhoto(path);
                      }
                    },
                    icon: const Icon(Icons.photo_library_outlined),
                    label: Text(l10n.podPhotoFromGallery),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        // No card title: the switch's own label is the title of this block, and printing
        // the same sentence twice put it directly above itself.
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: draft.needsLoadingHelp,
                title: Text(l10n.needsLoadingHelp),
                subtitle: Text(
                  l10n.needsLoadingHelpHint,
                  style: theme.textTheme.bodySmall,
                ),
                onChanged: (bool value) => controller.setExtras(needsLoadingHelp: value),
              ),
              const Divider(),
              // The label sits on the same line as its stepper, and the hint runs under
              // both. Stacked in a column beside the stepper, the label floated above it
              // and the block read as two unrelated things.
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

  Future<void> _openEditor(BuildContext context, WidgetRef ref, {int? index}) async {
    final RequestDraft draft = ref.read(requestFlowProvider);
    final QuoteItemDraft? existing = index == null ? null : draft.items[index];
    final QuoteItemDraft? result = await showSheet<QuoteItemDraft>(
      context,
      isScrollControlled: true,
      builder: (BuildContext context) => _ItemEditorSheet(initial: existing),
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

class _ItemRow extends StatelessWidget {
  const _ItemRow({
    required this.item,
    required this.label,
    required this.quantity,
    required this.onEdit,
    required this.onRemove,
  });

  final QuoteItemDraft item;
  final String label;
  final String quantity;
  final VoidCallback onEdit;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(label, style: Theme.of(context).textTheme.titleSmall),
                Text(
                  '$quantity: ${item.quantity}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onEdit,
            icon: const Icon(Icons.edit_outlined, size: AppSpacing.iconMd),
            tooltip: AppLocalizations.of(context).edit,
          ),
          IconButton(
            onPressed: onRemove,
            icon: const Icon(Icons.delete_outline_rounded,
                size: AppSpacing.iconMd, color: AppColors.danger),
            tooltip: AppLocalizations.of(context).remove,
          ),
        ],
      ),
    );
  }
}

class _ItemEditorSheet extends StatefulWidget {
  const _ItemEditorSheet({this.initial});

  final QuoteItemDraft? initial;

  @override
  State<_ItemEditorSheet> createState() => _ItemEditorSheetState();
}

class _ItemEditorSheetState extends State<_ItemEditorSheet> {
  late String _category = StepWhat.furnitureKinds.contains(widget.initial?.category)
      ? 'furniture'
      : (widget.initial?.category ?? 'furniture');

  /// Which piece of furniture, or null while the question is still open. It is
  /// kept apart from [_category] so opening the sheet on «أثاث» does not claim
  /// the customer already answered «غير كده».
  late String? _furnitureKind = StepWhat.furnitureKinds.contains(widget.initial?.category)
      ? widget.initial!.category
      : null;
  late int _quantity = widget.initial?.quantity ?? 1;
  late final TextEditingController _length =
      TextEditingController(text: widget.initial?.lengthCm?.toString() ?? '');
  late final TextEditingController _width =
      TextEditingController(text: widget.initial?.widthCm?.toString() ?? '');
  late final TextEditingController _height =
      TextEditingController(text: widget.initial?.heightCm?.toString() ?? '');
  late final TextEditingController _weight =
      TextEditingController(text: widget.initial?.weightKg?.toString() ?? '');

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
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(l10n.itemCategoryLabel, style: theme.textTheme.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: <Widget>[
                  for (final String category in StepWhat.categories)
                    ChoiceChip(
                      label: Text(StepWhat.categoryLabel(l10n, category)),
                      selected: _category == category,
                      onSelected: (_) => setState(() => _category = category),
                    ),
                ],
              ),
              if (_category == 'furniture') ...<Widget>[
                const SizedBox(height: AppSpacing.sm),
                Text(l10n.furnitureWhat, style: theme.textTheme.titleSmall),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: <Widget>[
                    for (final String kind in StepWhat.furnitureKinds)
                      ChoiceChip(
                        // The last chip is the way out of the question, not the
                        // word «أثاث» again.
                        label: Text(kind == 'furniture'
                            ? l10n.furnitureOther
                            : StepWhat.categoryLabel(l10n, kind)),
                        selected: _furnitureKind == kind,
                        onSelected: (_) => setState(() => _furnitureKind = kind),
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
              const SizedBox(height: AppSpacing.md),
              Text(l10n.itemDimensions, style: theme.textTheme.titleSmall),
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
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.of(context).pop(
                          QuoteItemDraft(
                            // A named piece of furniture travels as itself: the
                            // API already prices «كنبة» and «سرير» under the
                            // furniture rule and keeps its own name for each.
                            category: _category == 'furniture' && _furnitureKind != null
                                ? _furnitureKind!
                                : _category,
                            quantity: _quantity,
                            lengthCm: _parse(_length),
                            widthCm: _parse(_width),
                            heightCm: _parse(_height),
                            weightKg: _parse(_weight),
                          ),
                        );
                      },
                      child: Text(l10n.save),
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

/// The empty photo state: one full-width slot that says what it wants, instead
/// of a lone tile floating at the end of an empty card.
class _PhotoSlot extends StatelessWidget {
  const _PhotoSlot({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final BorderRadius radius = BorderRadius.circular(AppSpacing.radiusSm);
    return Material(
      color: AppColors.surface,
      borderRadius: radius,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Container(
          height: AppSpacing.photo,
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(color: AppColors.divider, width: 1.4),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              const Icon(Icons.photo_camera_rounded,
                  size: AppSpacing.iconMd, color: AppColors.deepGreen),
              const SizedBox(width: AppSpacing.xs),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.labelLarge?.copyWith(color: AppColors.deepGreen),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
