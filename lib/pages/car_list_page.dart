import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../data/car_settings_definitions.dart';
import '../domain/settings/custom_field_policy.dart';
import '../providers/settings_provider.dart';
import 'car_setting_page.dart';
import '../models/manufacturer.dart';
import '../models/car.dart';
import '../models/visibility_settings.dart';
import '../models/settings_operation_result.dart';
import '../utils/settings_operation_feedback.dart';

// ユーティリティクラス - 車種ごとの設定を管理
class CarSettingsUtil {
  // 車種名に基づいて追加の固有設定項目を取得する
  static Map<String, String> getAdditionalSettingsForModel(String modelName) {
    final Map<String, String> additionalSettings = {};

    if (modelName.toLowerCase().contains('trf421')) {
      // TRF421専用の設定項目を追加
      additionalSettings['frontSusMountPosition'] = 'number'; // サスマウントの位置を数値入力に
      additionalSettings['rearSusMountPosition'] =
          'number'; // リアサスマウントの位置を数値入力に
      additionalSettings['frontSuspensionArmThickness'] =
          'number'; // サスアームの厚みを追加
      additionalSettings['rearSuspensionArmThickness'] =
          'number'; // リアサスアームの厚みを追加
    } else if (modelName.toLowerCase().contains('trf420')) {
      // TRF420専用の設定項目を追加
      additionalSettings['frontAxisHeight'] = 'number'; // フロントアクスル高さ
      additionalSettings['motorCoolingType'] = 'select'; // モーター冷却タイプ
    }

    return additionalSettings;
  }
}

String _getSettingCategoryLabel(String key, bool isEnglish) {
  switch (customSettingCategory(key)) {
    case 'frontDamper':
      return isEnglish ? 'Front Damper Settings' : 'フロントダンパー設定';
    case 'front':
      return isEnglish ? 'Front Settings' : 'フロント設定';
    case 'rearDamper':
      return isEnglish ? 'Rear Damper Settings' : 'リアダンパー設定';
    case 'rear':
      return isEnglish ? 'Rear Settings' : 'リア設定';
  }

  if (key == 'date' ||
      key == 'track' ||
      key == 'surface' ||
      key == 'airTemp' ||
      key == 'humidity' ||
      key == 'trackTemp' ||
      key == 'condition') {
    return isEnglish ? 'Basic Information' : '基本情報';
  }

  if (key.contains('upperDeck') || key.contains('ballast')) {
    return isEnglish ? 'Top Settings' : 'トップ設定';
  }

  if (key.contains('knucklearm') ||
      key.contains('steering') ||
      key.contains('lowerDeck')) {
    return isEnglish ? 'Top Detailed Settings' : 'トップ詳細設定';
  }

  if (key == 'motor' ||
      key == 'spurGear' ||
      key == 'pinionGear' ||
      key == 'battery' ||
      key == 'body' ||
      key == 'tire' ||
      key == 'wheel') {
    return isEnglish ? 'Other Settings' : 'その他設定';
  }

  return isEnglish ? 'Other' : 'その他';
}

class CarListPage extends StatefulWidget {
  final Manufacturer manufacturer;

  const CarListPage({super.key, required this.manufacturer});

  @override
  State<CarListPage> createState() => _CarListPageState();
}

class _CarListPageState extends State<CarListPage> {
  final Set<String> _garageMutationsInFlight = <String>{};

  @override
  Widget build(BuildContext context) {
    final settingsProvider = Provider.of<SettingsProvider>(context);
    final isEnglish = settingsProvider.isEnglish;

    return Scaffold(
      appBar: AppBar(
        title: Text(isEnglish
            ? '${widget.manufacturer.name} Models'
            : '${widget.manufacturer.name}の車種'),
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Consumer<SettingsProvider>(
              builder: (context, settingsProvider, child) {
                // SettingsProviderから該当メーカーの車種を取得
                final manufacturerCars = settingsProvider.cars
                    .where(
                        (car) => car.manufacturer.id == widget.manufacturer.id)
                    .toList();

                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(0, 8, 0, 120),
                  itemCount: manufacturerCars.length,
                  itemBuilder: (context, index) {
                    return CarListItem(
                      car: manufacturerCars[index],
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => CarSettingPage(
                              originalCar: manufacturerCars[index],
                            ),
                          ),
                        );
                      },
                      onGarageToggle: () => _toggleGarageMembership(
                        manufacturerCars[index],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          _showAddCarDialog();
        },
        tooltip: isEnglish ? 'Add Model' : '車種を追加',
        child: const Icon(Icons.add),
      ),
    );
  }

  Future<void> _toggleGarageMembership(Car car) async {
    if (!_garageMutationsInFlight.add(car.id)) return;
    final settingsProvider =
        Provider.of<SettingsProvider>(context, listen: false);
    final isEnglish = settingsProvider.isEnglish;
    final willAddToGarage = !car.isInGarage;

    try {
      final result =
          await settingsProvider.setGarageMembership(car.id, willAddToGarage);

      if (!mounted ||
          !handleSettingsOperationResult(
            context,
            result,
            isEnglish: isEnglish,
          )) {
        return;
      }
      final changed = switch (result) {
        SettingsOperationSuccess<bool>(:final value) => value ?? false,
        SettingsOperationFailure<bool>() => false,
      };
      if (!changed) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isEnglish
                ? willAddToGarage
                    ? '${car.name} added to My Garage'
                    : '${car.name} removed from My Garage'
                : willAddToGarage
                    ? '${car.name} をマイガレージに追加しました'
                    : '${car.name} をマイガレージから外しました',
          ),
        ),
      );
    } finally {
      _garageMutationsInFlight.remove(car.id);
    }
  }

  void _showAddCarDialog() {
    final TextEditingController nameController = TextEditingController();
    final settingsProvider =
        Provider.of<SettingsProvider>(context, listen: false);
    final isEnglish = settingsProvider.isEnglish;

    // 利用可能な設定項目のチェックボックスの状態を管理
    Map<String, bool> availableSettingsState = {};

    // 設定項目のタイプを管理
    Map<String, String> settingTypes = {};
    final settingLabels = <String, String>{};
    final reservedKeys = <String>{};

    // 全ての設定項目リスト（デフォルトの設定項目から抽出）
    final allSettingKeys = VisibilitySettings.createDefault('temp')
        .settingsVisibility
        .keys
        .toList();

    // 初期状態を設定（デフォルトはすべて未選択）
    for (var key in allSettingKeys) {
      availableSettingsState[key] = false;
      settingTypes[key] = 'select'; // デフォルトは選択式
    }
    var isSubmitting = false;

    final route = DialogRoute<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setState) {
            // 車種名が変更された場合に追加設定を更新
            void updateAdditionalSettings() {
              final newAdditionalSettings =
                  CarSettingsUtil.getAdditionalSettingsForModel(
                      nameController.text);
              if (newAdditionalSettings.isNotEmpty) {
                setState(() {
                  for (var entry in newAdditionalSettings.entries) {
                    availableSettingsState[entry.key] = true;
                    settingTypes[entry.key] = entry.value;
                  }
                });
              }
            }

            return PopScope(
              canPop: !isSubmitting,
              child: AlertDialog(
                title: Text(isEnglish ? 'Add New Model' : '新しい車種を追加'),
                content: SizedBox(
                  width: 720,
                  height: 500,
                  child: ListView(
                    children: [
                      TextField(
                        controller: nameController,
                        enabled: !isSubmitting,
                        decoration: InputDecoration(
                          labelText: isEnglish ? 'Model Name' : '車種名',
                        ),
                        onChanged: (_) => updateAdditionalSettings(),
                      ),
                      ...[
                        const SizedBox(height: 24),
                        _CustomFieldsSection(
                          isEnglish: isEnglish,
                          enabled: !isSubmitting,
                          settingLabels: settingLabels,
                          settingTypes: settingTypes,
                          onAdd: (name, type) {
                            setState(() {
                              final key = nextCustomFieldKey({
                                ...reservedKeys,
                                ...availableSettingsState.keys,
                                ...settingTypes.keys,
                                ...settingLabels.keys,
                              });
                              reservedKeys.add(key);
                              settingLabels[key] = name;
                              settingTypes[key] = type;
                            });
                          },
                          onRename: (key, name) =>
                              setState(() => settingLabels[key] = name),
                          onDelete: (key) {
                            setState(() {
                              availableSettingsState.remove(key);
                              settingTypes.remove(key);
                              settingLabels.remove(key);
                            });
                          },
                        ),
                      ],
                      const SizedBox(height: 24),
                      Text(
                        isEnglish ? 'Available Settings' : '利用可能な設定項目',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      ..._buildSettingCheckboxesWithType(
                        availableSettingsState,
                        settingTypes,
                        isSubmitting ? null : setState,
                        isEnglish,
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed:
                        isSubmitting ? null : () => Navigator.of(context).pop(),
                    child: Text(isEnglish ? 'Cancel' : 'キャンセル'),
                  ),
                  TextButton(
                    onPressed: isSubmitting
                        ? null
                        : () async {
                            if (isSubmitting) return;
                            if (nameController.text.isNotEmpty) {
                              setState(() => isSubmitting = true);
                              try {
                                // 選択された設定項目のリストを作成
                                List<String> selectedSettings = [];
                                Map<String, String> selectedTypes = {};

                                availableSettingsState.forEach((key, value) {
                                  if (value) {
                                    selectedSettings.add(key);
                                    selectedTypes[key] = settingTypes[key]!;
                                  }
                                });

                                for (final key in settingLabels.keys) {
                                  selectedSettings.add(key);
                                  selectedTypes[key] =
                                      settingTypes[key] ?? 'text';
                                }

                                // 新しい車種を作成
                                final newCar = Car(
                                  id: DateTime.now()
                                      .millisecondsSinceEpoch
                                      .toString(),
                                  name: nameController.text,
                                  imageUrl: 'assets/images/default_car.png',
                                  manufacturer: widget.manufacturer,
                                  category: 'Custom',
                                  availableSettings: selectedSettings,
                                  settingTypes: selectedTypes,
                                  settingLabels: settingLabels,
                                );

                                // SettingsProviderの車種リストにも追加
                                final result =
                                    await settingsProvider.addCar(newCar);
                                if (!context.mounted ||
                                    !handleSettingsOperationResult(
                                      context,
                                      result,
                                      isEnglish: isEnglish,
                                    )) {
                                  return;
                                }
                                final addedCar = switch (result) {
                                  SettingsOperationSuccess<Car>(:final value) =>
                                    value,
                                  SettingsOperationFailure<Car>() => null,
                                };
                                if (addedCar == null) return;
                                setState(() => isSubmitting = false);
                                Navigator.of(context).pop();
                              } finally {
                                if (context.mounted) {
                                  setState(() => isSubmitting = false);
                                }
                              }
                            }
                          },
                    child: isSubmitting
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(isEnglish ? 'Add' : '追加'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
    Navigator.of(context, rootNavigator: true).push(route);
    route.completed.whenComplete(nameController.dispose);
  }
}

class CarListItem extends StatelessWidget {
  final Car car;
  final VoidCallback onTap;
  final VoidCallback? onGarageToggle;

  const CarListItem({
    super.key,
    required this.car,
    required this.onTap,
    this.onGarageToggle,
  });

  @override
  Widget build(BuildContext context) {
    final settingsProvider = Provider.of<SettingsProvider>(context);
    final isEnglish = settingsProvider.isEnglish;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  Icons.directions_car,
                  size: 36,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            car.name,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        // 人間確認済みバッジは非表示（isHumanVerified フラグが
                        // carDefinition に残っていても UI には出さない）
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isEnglish
                          ? 'Tap to configure settings'
                          : 'タップしてセッティングを行う',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (onGarageToggle != null) ...[
                      const SizedBox(height: 12),
                      FilledButton.tonalIcon(
                        onPressed: onGarageToggle,
                        icon: Icon(
                          car.isInGarage
                              ? Icons.remove_circle_outline_rounded
                              : Icons.garage_outlined,
                        ),
                        label: Text(
                          isEnglish
                              ? car.isInGarage
                                  ? 'Remove from My Garage'
                                  : 'Add to My Garage'
                              : car.isInGarage
                                  ? 'マイガレージから外す'
                                  : 'マイガレージに追加',
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: isEnglish ? 'Model options' : '車種メニュー',
                onSelected: (value) {
                  if (value == 'edit') {
                    _showEditCarDialog(context, car);
                  }
                },
                itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                  PopupMenuItem<String>(
                    value: 'edit',
                    child: Row(
                      children: [
                        const Icon(Icons.edit, size: 20),
                        const SizedBox(width: 8),
                        Text(isEnglish ? 'Edit Model Settings' : '車種設定を編集'),
                      ],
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

  void _showEditCarDialog(BuildContext context, Car car) {
    final settingsProvider =
        Provider.of<SettingsProvider>(context, listen: false);
    final isEnglish = settingsProvider.isEnglish;
    final TextEditingController nameController =
        TextEditingController(text: car.name);

    // 利用可能な設定項目のチェックボックスの状態を管理
    Map<String, bool> availableSettingsState = {};

    // 設定項目のタイプを管理
    Map<String, String> settingTypes = Map.from(car.settingTypes);
    final settingLabels = Map<String, String>.of(car.settingLabels);
    final canAddCustomFields = !carSettingsDefinitions.containsKey(car.id);
    final reservedKeys = {
      ...car.availableSettings,
      ...?car.settings?.keys,
      for (final saved in settingsProvider.savedSettings)
        if (saved.car.id == car.id) ...saved.settings.keys,
    };

    // 全ての設定項目リスト（デフォルトの設定項目から抽出）
    final allSettingKeys = VisibilitySettings.createDefault('temp')
        .settingsVisibility
        .keys
        .toList();

    // 初期状態を設定
    for (var key in allSettingKeys) {
      availableSettingsState[key] = car.availableSettings.contains(key);
      // 設定タイプが未設定の場合はデフォルト値「select」を設定
      if (!settingTypes.containsKey(key)) {
        settingTypes[key] = 'select';
      }
    }

    // 車種固有の追加設定項目を取得
    final additionalSettings =
        CarSettingsUtil.getAdditionalSettingsForModel(car.name);
    if (additionalSettings.isNotEmpty) {
      for (var entry in additionalSettings.entries) {
        if (!availableSettingsState.containsKey(entry.key)) {
          availableSettingsState[entry.key] = true;
        }
        if (!settingTypes.containsKey(entry.key)) {
          settingTypes[entry.key] = entry.value;
        }
      }
    }
    for (final key in car.availableSettings) {
      if (!settingLabels.containsKey(key)) {
        availableSettingsState.putIfAbsent(key, () => true);
        settingTypes.putIfAbsent(key, () => 'text');
      }
    }
    availableSettingsState
        .removeWhere((key, _) => settingLabels.containsKey(key));
    var isSubmitting = false;

    final route = DialogRoute<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setState) {
            // 車種名が変更された場合に追加設定を更新
            void updateAdditionalSettings(String newName) {
              final newAdditionalSettings =
                  CarSettingsUtil.getAdditionalSettingsForModel(newName);
              if (newAdditionalSettings.isNotEmpty) {
                setState(() {
                  for (var entry in newAdditionalSettings.entries) {
                    availableSettingsState[entry.key] = true;
                    settingTypes[entry.key] = entry.value;
                  }
                });
              }
            }

            return PopScope(
              canPop: !isSubmitting,
              child: AlertDialog(
                title: Text(isEnglish ? 'Edit Model Settings' : '車種設定の編集'),
                content: SizedBox(
                  width: 720,
                  height: 400,
                  child: ListView(
                    children: [
                      TextField(
                        controller: nameController,
                        enabled: !isSubmitting,
                        decoration: InputDecoration(
                          labelText: isEnglish ? 'Model Name' : '車種名',
                        ),
                        onChanged: updateAdditionalSettings,
                      ),
                      if (canAddCustomFields) ...[
                        const SizedBox(height: 24),
                        _CustomFieldsSection(
                          isEnglish: isEnglish,
                          enabled: !isSubmitting,
                          settingLabels: settingLabels,
                          settingTypes: settingTypes,
                          onAdd: (name, type) {
                            setState(() {
                              final key = nextCustomFieldKey({
                                ...reservedKeys,
                                ...availableSettingsState.keys,
                                ...settingTypes.keys,
                                ...settingLabels.keys,
                              });
                              reservedKeys.add(key);
                              settingLabels[key] = name;
                              settingTypes[key] = type;
                            });
                          },
                          onRename: (key, name) =>
                              setState(() => settingLabels[key] = name),
                          onDelete: (key) {
                            setState(() {
                              availableSettingsState.remove(key);
                              settingTypes.remove(key);
                              settingLabels.remove(key);
                            });
                          },
                        ),
                      ],
                      const SizedBox(height: 24),
                      Text(
                        isEnglish ? 'Available Settings' : '利用可能な設定項目',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      ..._buildSettingCheckboxesWithType(
                        availableSettingsState,
                        settingTypes,
                        isSubmitting ? null : setState,
                        isEnglish,
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed:
                        isSubmitting ? null : () => Navigator.of(context).pop(),
                    child: Text(isEnglish ? 'Cancel' : 'キャンセル'),
                  ),
                  TextButton(
                    onPressed: isSubmitting
                        ? null
                        : () async {
                            if (isSubmitting) return;
                            setState(() => isSubmitting = true);
                            try {
                              // 選択された設定項目のリストを作成
                              List<String> selectedSettings = [];
                              Map<String, String> selectedTypes = {};

                              availableSettingsState.forEach((key, value) {
                                if (value) {
                                  selectedSettings.add(key);
                                  selectedTypes[key] = settingTypes[key]!;
                                }
                              });

                              for (final key in settingLabels.keys) {
                                selectedSettings.add(key);
                                selectedTypes[key] =
                                    settingTypes[key] ?? 'text';
                              }

                              // 車種を更新
                              final updatedCar = Car(
                                id: car.id,
                                name: nameController.text,
                                imageUrl: car.imageUrl,
                                manufacturer: car.manufacturer,
                                category: car.category,
                                settings: car.settings,
                                availableSettings: selectedSettings,
                                settingTypes: selectedTypes,
                                settingLabels: settingLabels,
                                isInGarage: car.isInGarage,
                                suppressGaragePrompt: car.suppressGaragePrompt,
                              );

                              // SettingsProviderを通じて更新
                              final result =
                                  await settingsProvider.updateCar(updatedCar);
                              if (!context.mounted ||
                                  !handleSettingsOperationResult(
                                    context,
                                    result,
                                    isEnglish: isEnglish,
                                  )) {
                                return;
                              }
                              final updated = switch (result) {
                                SettingsOperationSuccess<bool>(:final value) =>
                                  value ?? false,
                                SettingsOperationFailure<bool>() => false,
                              };
                              if (!updated) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(isEnglish
                                        ? 'The model was not updated.'
                                        : '車種は更新されませんでした。'),
                                    backgroundColor:
                                        Theme.of(context).colorScheme.error,
                                  ),
                                );
                                return;
                              }
                              setState(() => isSubmitting = false);
                              Navigator.of(context).pop();
                            } finally {
                              if (context.mounted) {
                                setState(() => isSubmitting = false);
                              }
                            }
                          },
                    child: isSubmitting
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(isEnglish ? 'Save' : '保存'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
    Navigator.of(context, rootNavigator: true).push(route);
    route.completed.whenComplete(nameController.dispose);
  }
}

// 設定項目のチェックボックスとタイプ選択を生成するヘルパーメソッド
List<Widget> _buildSettingCheckboxesWithType(
  Map<String, bool> availableSettingsState,
  Map<String, String> settingTypes,
  StateSetter? setState,
  bool isEnglish,
) {
  // 設定項目をカテゴリ別にグループ化
  Map<String, List<String>> groupedSettings = {};

  availableSettingsState.forEach((key, value) {
    final category = _getSettingCategoryLabel(key, isEnglish);

    if (!groupedSettings.containsKey(category)) {
      groupedSettings[category] = [];
    }
    groupedSettings[category]!.add(key);
  });

  // チェックボックスウィジェットのリストを作成
  List<Widget> widgets = [];

  groupedSettings.forEach((category, keys) {
    widgets.add(
      ExpansionTile(
        title: Text(category),
        children: keys.map((key) {
          final label = settingLabelForKey(key, isEnglish);

          return Column(
            children: [
              CheckboxListTile(
                title: Text(label),
                value: availableSettingsState[key],
                onChanged: setState == null
                    ? null
                    : (bool? value) {
                        setState(() {
                          availableSettingsState[key] = value ?? false;
                        });
                      },
              ),
              // チェックボックスがオンの場合のみタイプ選択を表示
              if (availableSettingsState[key] == true)
                Padding(
                  padding: const EdgeInsets.only(
                      left: 16.0, right: 16.0, bottom: 8.0),
                  child: Row(
                    children: [
                      Text(isEnglish ? 'Input Type: ' : '入力タイプ: '),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButton<String>(
                          isExpanded: true,
                          value: const ['select', 'text', 'number', 'slider']
                                  .contains(settingTypes[key])
                              ? settingTypes[key]
                              : 'text',
                          onChanged: setState == null
                              ? null
                              : (String? newValue) {
                                  if (newValue != null) {
                                    setState(() {
                                      settingTypes[key] = newValue;
                                    });
                                  }
                                },
                          items: <String>['select', 'text', 'number', 'slider']
                              .map<DropdownMenuItem<String>>((String value) {
                            String displayValue;
                            switch (value) {
                              case 'select':
                                displayValue = isEnglish ? 'Selection' : '選択式';
                                break;
                              case 'text':
                                displayValue =
                                    isEnglish ? 'Text Input' : 'テキスト入力';
                                break;
                              case 'number':
                                displayValue =
                                    isEnglish ? 'Number Input' : '数値入力';
                                break;
                              case 'slider':
                                displayValue = isEnglish ? 'Slider' : 'スライダー';
                                break;
                              default:
                                displayValue = value;
                            }

                            return DropdownMenuItem<String>(
                              value: value,
                              child: Text(displayValue),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          );
        }).toList(),
      ),
    );
  });

  return widgets;
}

class _CustomFieldsSection extends StatefulWidget {
  const _CustomFieldsSection({
    required this.isEnglish,
    required this.enabled,
    required this.settingLabels,
    required this.settingTypes,
    required this.onAdd,
    required this.onRename,
    required this.onDelete,
  });

  final bool isEnglish;
  final bool enabled;
  final Map<String, String> settingLabels;
  final Map<String, String> settingTypes;
  final void Function(String name, String type) onAdd;
  final void Function(String key, String name) onRename;
  final ValueChanged<String> onDelete;

  @override
  State<_CustomFieldsSection> createState() => _CustomFieldsSectionState();
}

class _CustomFieldsSectionState extends State<_CustomFieldsSection> {
  final _nameFieldKey = GlobalKey<FormFieldState<String>>();
  final _nameController = TextEditingController();
  String _type = 'number';

  String _text(String english, String japanese) =>
      widget.isEnglish ? english : japanese;

  String _typeLabel(String type) =>
      type == 'number' ? _text('Number', '数値') : _text('Text', 'テキスト');

  String? _validateName(String? value, {String? currentKey}) {
    final error = validateCustomFieldName(
      value ?? '',
      widget.settingLabels.entries
          .where((entry) => entry.key != currentKey)
          .map((entry) => entry.value),
    );
    return switch (error) {
      CustomFieldNameError.empty =>
        _text('Enter a field name.', '項目名を入力してください。'),
      CustomFieldNameError.tooLong =>
        _text('Use 30 characters or fewer.', '項目名は30文字以内で入力してください。'),
      CustomFieldNameError.duplicate =>
        _text('Use a different field name.', '別の項目名を入力してください。'),
      null => null,
    };
  }

  void _addField() {
    if (!_nameFieldKey.currentState!.validate()) return;
    widget.onAdd(_nameController.text.trim(), _type);
    _nameController.clear();
    _nameFieldKey.currentState!.reset();
  }

  Future<void> _renameField(String key) async {
    final formKey = GlobalKey<FormState>();
    var name = widget.settingLabels[key]!;
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_text('Rename field', '項目名を変更')),
        scrollable: true,
        content: Form(
          key: formKey,
          child: TextFormField(
            initialValue: name,
            autofocus: true,
            decoration: InputDecoration(labelText: _text('Field name', '項目名')),
            validator: (value) => _validateName(value, currentKey: key),
            onSaved: (value) => name = value!.trim(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(_text('Cancel', 'キャンセル')),
          ),
          FilledButton(
            onPressed: () {
              if (!formKey.currentState!.validate()) return;
              formKey.currentState!.save();
              Navigator.of(context).pop(name);
            },
            child: Text(_text('Rename', '変更する')),
          ),
        ],
      ),
    );
    if (mounted && result != null) widget.onRename(key, result);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _text('Add custom field', '独自の項目を追加'),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        TextFormField(
          key: _nameFieldKey,
          controller: _nameController,
          enabled: widget.enabled,
          decoration: InputDecoration(labelText: _text('Field name', '項目名')),
          validator: _validateName,
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: _type,
          decoration: InputDecoration(labelText: _text('Field type', '項目の型')),
          items: [
            for (final type in ['number', 'text'])
              DropdownMenuItem(value: type, child: Text(_typeLabel(type))),
          ],
          onChanged: widget.enabled ? (value) => _type = value! : null,
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: widget.enabled ? _addField : null,
          child: Text(_text('Add field', '項目を追加')),
        ),
        for (final entry in widget.settingLabels.entries)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(entry.value),
            subtitle:
                Text(_typeLabel(widget.settingTypes[entry.key] ?? 'text')),
            trailing: Wrap(
              children: [
                IconButton(
                  tooltip: _text('Rename field', '項目名を変更'),
                  onPressed:
                      widget.enabled ? () => _renameField(entry.key) : null,
                  icon: const Icon(Icons.edit_outlined),
                ),
                IconButton(
                  tooltip: _text('Remove field', '項目を削除'),
                  color: Theme.of(context).colorScheme.error,
                  onPressed:
                      widget.enabled ? () => widget.onDelete(entry.key) : null,
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
