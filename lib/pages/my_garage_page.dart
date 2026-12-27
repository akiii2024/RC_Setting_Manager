import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/car.dart';
import '../models/manufacturer.dart';
import '../models/owned_part.dart';
import '../models/settings_operation_result.dart';
import '../providers/settings_provider.dart';
import '../utils/settings_operation_feedback.dart';
import 'car_setting_page.dart';
import 'history_page.dart';

String _garageText(bool isEnglish, String en, String ja) => isEnglish ? en : ja;

final Set<String> _ownedPartOperationsInFlight = <String>{};
final Set<String> _garageOperationsInFlight = <String>{};

class MyGaragePage extends StatelessWidget {
  final bool embedded;
  final VoidCallback? onBrowseModels;

  const MyGaragePage({
    super.key,
    this.embedded = false,
    this.onBrowseModels,
  });

  @override
  Widget build(BuildContext context) {
    final settingsProvider = Provider.of<SettingsProvider>(context);
    final isEnglish = settingsProvider.isEnglish;
    final content = _MyGarageContent(
      embedded: embedded,
      onBrowseModels: onBrowseModels,
    );

    if (embedded) {
      return content;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_garageText(isEnglish, 'My Garage', 'マイガレージ')),
      ),
      body: content,
    );
  }
}

class _MyGarageContent extends StatelessWidget {
  final bool embedded;
  final VoidCallback? onBrowseModels;

  const _MyGarageContent({
    required this.embedded,
    required this.onBrowseModels,
  });

  @override
  Widget build(BuildContext context) {
    return Consumer<SettingsProvider>(
      builder: (context, settingsProvider, child) {
        final isEnglish = settingsProvider.isEnglish;
        final groupedGarageCars =
            settingsProvider.getGarageCarsByManufacturer();

        return SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  16,
                  embedded ? 24 : 16,
                  16,
                  embedded ? 120 : 24,
                ),
                children: [
                  _GarageSummaryCard(
                    isEnglish: isEnglish,
                    totalCars: settingsProvider.garageCars.length,
                    onBrowseModels: () => _handleBrowseModels(context),
                  ),
                  const SizedBox(height: 24),
                  if (groupedGarageCars.isEmpty) ...[
                    _GarageNoCarsCard(
                      isEnglish: isEnglish,
                      onBrowseModels: () => _handleBrowseModels(context),
                    ),
                    const SizedBox(height: 24),
                  ] else
                    ...groupedGarageCars.entries.map(
                      (entry) => Padding(
                        padding: const EdgeInsets.only(bottom: 24),
                        child: _ManufacturerGarageSection(
                          manufacturer: entry.key,
                          cars: entry.value,
                        ),
                      ),
                    ),
                  _OwnedPartsSection(isEnglish: isEnglish),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _handleBrowseModels(BuildContext context) {
    final action = onBrowseModels;
    if (action != null) {
      action();
      return;
    }

    Navigator.pushNamed(context, '/car-selection');
  }
}

class _GarageSummaryCard extends StatelessWidget {
  final bool isEnglish;
  final int totalCars;
  final VoidCallback onBrowseModels;

  const _GarageSummaryCard({
    required this.isEnglish,
    required this.totalCars,
    required this.onBrowseModels,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final gradientStart =
        isDark ? colorScheme.primaryContainer : colorScheme.primary;
    final gradientEnd =
        isDark ? colorScheme.secondaryContainer : colorScheme.secondary;
    final foreground =
        isDark ? colorScheme.onPrimaryContainer : colorScheme.onPrimary;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            gradientStart,
            gradientEnd,
          ],
        ),
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _garageText(isEnglish, 'MY GARAGE', 'マイガレージ'),
            style: theme.textTheme.labelMedium?.copyWith(
              color: foreground.withValues(alpha: 0.88),
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            _garageText(
              isEnglish,
              '$totalCars chassis ready to tune',
              '$totalCars 台のシャーシを管理中',
            ),
            style: theme.textTheme.headlineSmall?.copyWith(
              color: foreground,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            _garageText(
              isEnglish,
              'Open a saved chassis directly or browse all models to add more.',
              '保有車種をすぐ開くか、全車種一覧から追加できます。',
            ),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: foreground.withValues(alpha: 0.9),
            ),
          ),
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: onBrowseModels,
            style: OutlinedButton.styleFrom(
              foregroundColor: foreground,
              side: BorderSide(color: foreground.withValues(alpha: 0.45)),
            ),
            icon: const Icon(Icons.manage_search_rounded),
            label: Text(
              _garageText(isEnglish, 'Browse All Models', '車種一覧を見る'),
            ),
          ),
        ],
      ),
    );
  }
}

const List<String> _garagePartCategories = ['motor', 'battery', 'body', 'tire'];

String _partCategoryLabel(String category, bool isEnglish) {
  switch (category) {
    case 'motor':
      return _garageText(isEnglish, 'Motor', 'モーター');
    case 'battery':
      return _garageText(isEnglish, 'Battery', 'バッテリー');
    case 'body':
      return _garageText(isEnglish, 'Body', 'ボディ');
    case 'tire':
      return _garageText(isEnglish, 'Tire', 'タイヤ');
  }
  return category;
}

String _candidateKey(OwnedPartImportCandidate candidate) =>
    '${candidate.category}::${candidate.name}';

class _OwnedPartsSection extends StatelessWidget {
  final bool isEnglish;

  const _OwnedPartsSection({
    required this.isEnglish,
  });

  @override
  Widget build(BuildContext context) {
    final settingsProvider = Provider.of<SettingsProvider>(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final totalParts = _garagePartCategories.fold<int>(
      0,
      (sum, category) =>
          sum + settingsProvider.getOwnedPartsByCategory(category).length,
    );

    return Card(
      child: ExpansionTile(
        key: const Key('garage-owned-parts-tile'),
        initiallyExpanded: false,
        tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        shape: const Border(),
        collapsedShape: const Border(),
        leading: Icon(
          Icons.inventory_2_rounded,
          color: colorScheme.primary,
        ),
        title: Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              _garageText(isEnglish, 'Owned Parts', '所持パーツ'),
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: ShapeDecoration(
                color: colorScheme.secondaryContainer,
                shape: const StadiumBorder(),
              ),
              child: Text(
                _garageText(
                  isEnglish,
                  '$totalParts registered',
                  '合計 $totalParts 件',
                ),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSecondaryContainer,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            _garageText(
              isEnglish,
              'Empty input fields show only these parts first.',
              '入力欄が空のときは、ここに登録したパーツだけを候補に出します。',
            ),
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonalIcon(
                  onPressed: () => _showPartDialog(context),
                  icon: const Icon(Icons.add_rounded),
                  label: Text(_garageText(isEnglish, 'Add Part', 'パーツを追加')),
                ),
                OutlinedButton.icon(
                  onPressed: () => _showImportDialog(context),
                  icon: const Icon(Icons.history_rounded),
                  label: Text(
                    _garageText(isEnglish, 'Import from History', '履歴から追加'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          for (final category in _garagePartCategories) ...[
            _OwnedPartCategoryList(
              category: category,
              isEnglish: isEnglish,
              parts: settingsProvider.getOwnedPartsByCategory(category),
              onEdit: (part) => _showPartDialog(context, part: part),
              onDelete: (part) => _confirmDelete(context, part),
            ),
            if (category != _garagePartCategories.last)
              const Divider(height: 24),
          ],
        ],
      ),
    );
  }

  Future<void> _showPartDialog(
    BuildContext context, {
    OwnedPart? part,
  }) async {
    final settingsProvider =
        Provider.of<SettingsProvider>(context, listen: false);
    var selectedCategory = part?.category ?? _garagePartCategories.first;
    final controller = TextEditingController(text: part?.name ?? '');

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(
                part == null
                    ? _garageText(isEnglish, 'Add Owned Part', '所持パーツを追加')
                    : _garageText(isEnglish, 'Edit Owned Part', '所持パーツを編集'),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: selectedCategory,
                    decoration: InputDecoration(
                      labelText: _garageText(isEnglish, 'Category', 'カテゴリ'),
                    ),
                    items: _garagePartCategories
                        .map(
                          (category) => DropdownMenuItem<String>(
                            value: category,
                            child:
                                Text(_partCategoryLabel(category, isEnglish)),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value == null) {
                        return;
                      }
                      setDialogState(() {
                        selectedCategory = value;
                      });
                    },
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: controller,
                    autofocus: true,
                    decoration: InputDecoration(
                      labelText: _garageText(isEnglish, 'Part Name', 'パーツ名'),
                    ),
                    onSubmitted: (_) => Navigator.of(dialogContext).pop(true),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: Text(_garageText(isEnglish, 'Cancel', 'キャンセル')),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  child: Text(_garageText(isEnglish, 'Save', '保存')),
                ),
              ],
            );
          },
        );
      },
    );

    if (saved != true || !context.mounted) {
      controller.dispose();
      return;
    }

    final name = controller.text;
    controller.dispose();
    final operationKey = part == null
        ? 'add:$selectedCategory:${name.trim().toLowerCase()}'
        : 'update:${part.id}';
    if (!_ownedPartOperationsInFlight.add(operationKey)) return;

    try {
      if (part == null) {
        final existingIds = settingsProvider
            .getOwnedPartsByCategory(selectedCategory)
            .map((part) => part.id)
            .toSet();
        final result =
            await settingsProvider.addOwnedPart(selectedCategory, name);
        if (!context.mounted ||
            !handleSettingsOperationResult(
              context,
              result,
              isEnglish: isEnglish,
            )) {
          return;
        }
        final added = (result as SettingsOperationSuccess<OwnedPart?>).value;
        if (added == null || existingIds.contains(added.id)) {
          _showPartSnackBar(
            context,
            _garageText(
              isEnglish,
              added == null
                  ? 'Enter a valid part name.'
                  : 'This part is already registered.',
              added == null ? '有効なパーツ名を入力してください。' : 'このパーツは登録済みです。',
            ),
          );
        }
        return;
      }

      final result = await settingsProvider.updateOwnedPart(
        part.id,
        category: selectedCategory,
        name: name,
      );
      if (!context.mounted ||
          !handleSettingsOperationResult(
            context,
            result,
            isEnglish: isEnglish,
          )) {
        return;
      }
      final updated = (result as SettingsOperationSuccess<bool>).value ?? false;
      if (!updated) {
        _showPartSnackBar(
          context,
          _garageText(
            isEnglish,
            'Part name is empty or already registered.',
            'パーツ名が空、または同じカテゴリに登録済みです。',
          ),
        );
      }
    } finally {
      _ownedPartOperationsInFlight.remove(operationKey);
    }
  }

  Future<void> _confirmDelete(BuildContext context, OwnedPart part) async {
    final settingsProvider =
        Provider.of<SettingsProvider>(context, listen: false);
    final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(_garageText(isEnglish, 'Delete Part', 'パーツを削除')),
            content: Text(part.name),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(_garageText(isEnglish, 'Cancel', 'キャンセル')),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: Text(_garageText(isEnglish, 'Delete', '削除')),
              ),
            ],
          ),
        ) ??
        false;

    if (!confirmed || !_ownedPartOperationsInFlight.add('delete:${part.id}')) {
      return;
    }
    try {
      final result = await settingsProvider.deleteOwnedPart(part.id);
      if (!context.mounted ||
          !handleSettingsOperationResult(
            context,
            result,
            isEnglish: isEnglish,
          )) {
        return;
      }
      final deleted = (result as SettingsOperationSuccess<bool>).value ?? false;
      if (!deleted) {
        _showPartSnackBar(
          context,
          _garageText(
            isEnglish,
            'The part was already removed.',
            'パーツはすでに削除されています。',
          ),
        );
      }
    } finally {
      _ownedPartOperationsInFlight.remove('delete:${part.id}');
    }
  }

  Future<void> _showImportDialog(BuildContext context) async {
    final settingsProvider =
        Provider.of<SettingsProvider>(context, listen: false);
    final candidates =
        settingsProvider.getOwnedPartImportCandidatesFromHistory();

    if (candidates.isEmpty) {
      _showPartSnackBar(
        context,
        _garageText(
          isEnglish,
          'No new parts were found in saved settings.',
          '保存済みセッティングに未登録パーツはありません。',
        ),
      );
      return;
    }

    final selectedKeys =
        candidates.map((candidate) => _candidateKey(candidate)).toSet();
    var isSubmitting = false;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final selectedCandidates = candidates
                .where((candidate) =>
                    selectedKeys.contains(_candidateKey(candidate)))
                .toList(growable: false);

            return PopScope(
              canPop: !isSubmitting,
              child: AlertDialog(
                title: Text(
                  _garageText(isEnglish, 'Import from History', '履歴から追加'),
                ),
                content: SizedBox(
                  width: 420,
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: candidates.length,
                    itemBuilder: (context, index) {
                      final candidate = candidates[index];
                      final key = _candidateKey(candidate);
                      return CheckboxListTile(
                        value: selectedKeys.contains(key),
                        title: Text(candidate.name),
                        subtitle: Text(
                            _partCategoryLabel(candidate.category, isEnglish)),
                        onChanged: isSubmitting
                            ? null
                            : (value) {
                                setDialogState(() {
                                  if (value ?? false) {
                                    selectedKeys.add(key);
                                  } else {
                                    selectedKeys.remove(key);
                                  }
                                });
                              },
                      );
                    },
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: isSubmitting
                        ? null
                        : () => Navigator.of(dialogContext).pop(),
                    child: Text(_garageText(isEnglish, 'Cancel', 'キャンセル')),
                  ),
                  FilledButton(
                    onPressed: selectedCandidates.isEmpty || isSubmitting
                        ? null
                        : () async {
                            if (isSubmitting) return;
                            setDialogState(() => isSubmitting = true);
                            try {
                              final result = await settingsProvider
                                  .importOwnedPartsFromHistory(
                                      selectedCandidates);
                              if (!dialogContext.mounted ||
                                  !handleSettingsOperationResult(
                                    dialogContext,
                                    result,
                                    isEnglish: isEnglish,
                                  )) {
                                return;
                              }
                              final imported =
                                  (result as SettingsOperationSuccess<bool>)
                                          .value ??
                                      false;
                              if (!imported) {
                                _showPartSnackBar(
                                  dialogContext,
                                  _garageText(
                                    isEnglish,
                                    'No new parts were imported.',
                                    '追加できる新しいパーツはありませんでした。',
                                  ),
                                );
                                return;
                              }
                              setDialogState(() => isSubmitting = false);
                              Navigator.of(dialogContext).pop();
                            } finally {
                              if (dialogContext.mounted) {
                                setDialogState(() => isSubmitting = false);
                              }
                            }
                          },
                    child: isSubmitting
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(_garageText(isEnglish, 'Import', '追加')),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showPartSnackBar(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }
}

class _OwnedPartCategoryList extends StatelessWidget {
  final String category;
  final bool isEnglish;
  final List<OwnedPart> parts;
  final ValueChanged<OwnedPart> onEdit;
  final ValueChanged<OwnedPart> onDelete;

  const _OwnedPartCategoryList({
    required this.category,
    required this.isEnglish,
    required this.parts,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _partCategoryLabel(category, isEnglish),
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        if (parts.isEmpty)
          Text(
            _garageText(isEnglish, 'No parts registered.', '登録済みパーツはありません。'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          )
        else
          ...parts.map(
            (part) => ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(part.name),
              trailing: Wrap(
                spacing: 4,
                children: [
                  IconButton(
                    tooltip: _garageText(isEnglish, 'Edit', '編集'),
                    onPressed: () => onEdit(part),
                    icon: const Icon(Icons.edit_rounded),
                  ),
                  IconButton(
                    tooltip: _garageText(isEnglish, 'Delete', '削除'),
                    onPressed: () => onDelete(part),
                    icon: const Icon(Icons.delete_outline_rounded),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _ManufacturerGarageSection extends StatelessWidget {
  final Manufacturer manufacturer;
  final List<Car> cars;

  const _ManufacturerGarageSection({
    required this.manufacturer,
    required this.cars,
  });

  @override
  Widget build(BuildContext context) {
    final settingsProvider = Provider.of<SettingsProvider>(context);
    final isEnglish = settingsProvider.isEnglish;
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          manufacturer.name,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          _garageText(
            isEnglish,
            '${cars.length} model${cars.length == 1 ? '' : 's'}',
            '${cars.length} 台を登録中',
          ),
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 12),
        ...cars.map((car) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _GarageCarCard(car: car),
            )),
      ],
    );
  }
}

class _GarageNoCarsCard extends StatelessWidget {
  final bool isEnglish;
  final VoidCallback onBrowseModels;

  const _GarageNoCarsCard({
    required this.isEnglish,
    required this.onBrowseModels,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.garage_rounded,
              color: colorScheme.primary,
              size: 32,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _garageText(
                      isEnglish,
                      'No chassis in My Garage',
                      'マイガレージに車種がありません',
                    ),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _garageText(
                      isEnglish,
                      'Add a chassis to open its setup history quickly.',
                      '車種を追加すると、履歴をすばやく開けます。',
                    ),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.tonalIcon(
                    onPressed: onBrowseModels,
                    icon: const Icon(Icons.manage_search_rounded),
                    label: Text(
                      _garageText(isEnglish, 'Browse Models', '車種を探す'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GarageCarCard extends StatelessWidget {
  final Car car;

  const _GarageCarCard({
    required this.car,
  });

  Future<void> _removeFromGarage(
    BuildContext context,
    SettingsProvider settingsProvider,
    bool isEnglish,
  ) async {
    if (!_garageOperationsInFlight.add(car.id)) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final result = await settingsProvider.setGarageMembership(car.id, false);
      if (!context.mounted) {
        if (result is SettingsOperationSuccess<bool> &&
            (result.value ?? false)) {
          messenger.showSnackBar(
            SnackBar(
              content: Text(
                _garageText(
                  isEnglish,
                  '${car.name} removed from My Garage',
                  '${car.name} をマイガレージから外しました',
                ),
              ),
            ),
          );
        }
        return;
      }
      if (!handleSettingsOperationResult(
        context,
        result,
        isEnglish: isEnglish,
      )) {
        return;
      }
      final changed = (result as SettingsOperationSuccess<bool>).value ?? false;
      if (!changed) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            _garageText(
              isEnglish,
              '${car.name} removed from My Garage',
              '${car.name} をマイガレージから外しました',
            ),
          ),
        ),
      );
    } finally {
      _garageOperationsInFlight.remove(car.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settingsProvider = Provider.of<SettingsProvider>(context);
    final isEnglish = settingsProvider.isEnglish;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final savedSettingsCount =
        settingsProvider.getSavedSettingsForCar(car.id).length;
    final latestSetting = settingsProvider.getLatestSettingForCar(car.id);

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => Scaffold(
                appBar: AppBar(
                  title: Text(
                    _garageText(
                      isEnglish,
                      '${car.name} History',
                      '${car.name} の履歴',
                    ),
                  ),
                ),
                body: HistoryPage(filterCar: car),
              ),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(
                      Icons.directions_car_filled_rounded,
                      color: colorScheme.primary,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          car.name,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          car.manufacturer.name,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _garageText(
                            isEnglish,
                            '$savedSettingsCount saved setting${savedSettingsCount == 1 ? '' : 's'} • Tap for history',
                            '保存済み設定 $savedSettingsCount 件 • タップで履歴',
                          ),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: _garageText(isEnglish, 'More actions', 'その他'),
                    icon: Icon(
                      Icons.more_vert_rounded,
                      color: colorScheme.onSurfaceVariant,
                    ),
                    onSelected: (value) {
                      if (value == 'remove') {
                        _removeFromGarage(
                          context,
                          settingsProvider,
                          isEnglish,
                        );
                      }
                    },
                    itemBuilder: (context) => [
                      PopupMenuItem<String>(
                        value: 'remove',
                        child: Row(
                          children: [
                            Icon(
                              Icons.remove_circle_outline_rounded,
                              size: 20,
                              color: colorScheme.error,
                            ),
                            const SizedBox(width: 10),
                            Flexible(
                              child: Text(
                                _garageText(
                                  isEnglish,
                                  'Remove from My Garage',
                                  'マイガレージから外す',
                                ),
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: colorScheme.error,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (latestSetting != null) ...[
                    FilledButton.tonalIcon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => CarSettingPage(
                              originalCar: latestSetting.car,
                              savedSettings: latestSetting.settings,
                              settingName: latestSetting.name,
                              savedSettingId: latestSetting.id,
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.playlist_play_rounded, size: 20),
                      label: Text(
                        _garageText(isEnglish, 'Open latest', '最新を開く'),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => CarSettingPage(originalCar: car),
                          ),
                        );
                      },
                      icon: const Icon(Icons.add_rounded, size: 20),
                      label: Text(
                        _garageText(isEnglish, 'New setting', '新規設定'),
                      ),
                    ),
                  ] else
                    FilledButton.tonalIcon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => CarSettingPage(originalCar: car),
                          ),
                        );
                      },
                      icon: const Icon(Icons.add_rounded, size: 20),
                      label: Text(
                        _garageText(isEnglish, 'New setting', '新規設定'),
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

// ignore: unused_element
class _GarageEmptyState extends StatelessWidget {
  final bool isEnglish;
  final VoidCallback onBrowseModels;

  const _GarageEmptyState({
    required this.isEnglish,
    required this.onBrowseModels,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 420),
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: colorScheme.outlineVariant.withValues(alpha: 0.5),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.garage_rounded,
                  size: 48,
                  color: colorScheme.primary,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                _garageText(
                  isEnglish,
                  'Your garage is empty',
                  'マイガレージはまだ空です',
                ),
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              Text(
                _garageText(
                  isEnglish,
                  'Add the models you own so you can open them quickly from one place.',
                  '持っている車種を登録すると、ここからすぐに開けます。',
                ),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: onBrowseModels,
                icon: const Icon(Icons.manage_search_rounded),
                label: Text(
                  _garageText(isEnglish, 'Browse Models', '車種一覧を開く'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
