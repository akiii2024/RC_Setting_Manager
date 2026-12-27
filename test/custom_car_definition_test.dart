import 'package:flutter_test/flutter_test.dart';
import 'package:rc_setting_manager/data/built_in_car_catalog.dart';
import 'package:rc_setting_manager/data/car_settings_definitions.dart';
import 'package:rc_setting_manager/domain/settings/custom_field_policy.dart';
import 'package:rc_setting_manager/models/car.dart';
import 'package:rc_setting_manager/models/manufacturer.dart';

void main() {
  final custom = Car(
    id: 'custom',
    name: 'Custom car',
    imageUrl: '',
    manufacturer: Manufacturer(id: 'custom', name: 'Custom', logoPath: ''),
    category: 'Custom',
    availableSettings: const [
      'customField1',
      'customField2',
      'frontRideHeight',
      'frontShockOil',
      'rearPiston',
      'rearCamber',
      'motor',
    ],
    settingTypes: const {
      'customField1': 'number',
      'customField2': 'text',
      'frontRideHeight': 'slider',
      'frontShockOil': 'select',
    },
    settingLabels: const {'customField1': '車重', 'customField2': 'モーターメモ'},
  );

  test('resolves custom labels, supported types and legacy categories', () {
    final definition = resolveSettingDefinition(custom)!;
    final settings = {
      for (final setting in definition.availableSettings) setting.key: setting,
    };
    expect(definition.carId, custom.id);
    expect(settings.keys, orderedEquals(custom.availableSettings));
    expect(settings['customField1']!.label, '車重');
    expect(settings['customField1']!.type, 'number');
    expect(settings['customField1']!.category, 'other');
    expect(settings['customField2']!.label, 'モーターメモ');
    expect(settings['customField2']!.type, 'text');
    expect(settings['customField2']!.category, 'other');
    expect(settings['frontRideHeight']!.label, 'フロントRideHeight');
    expect(settings['frontRideHeight']!.type, 'slider');
    expect(settings['frontRideHeight']!.category, 'front');
    expect(settings['frontShockOil']!.category, 'frontDamper');
    expect(settings['frontShockOil']!.type, 'text');
    expect(settings['frontShockOil']!.options, isNull);
    expect(settings['rearPiston']!.category, 'rearDamper');
    expect(settings['rearCamber']!.category, 'rear');
    expect(settings['motor']!.category, 'other');
    expect(settings['motor']!.type, 'text');

    final english = resolveSettingDefinition(custom, isEnglish: true)!;
    expect(english.availableSettings[2].label, 'Front Ride Height');
    expect(english.availableSettings.first.label, '車重');
  });

  test('returns the existing definition for every built-in car', () {
    for (final car in BuiltInCarCatalog.create()) {
      final original = getCarSettingDefinition(car.id)!;
      expect(resolveSettingDefinition(car), same(original));
    }
  });

  test('resolves a fieldless custom car to an empty definition', () {
    expect(
      resolveSettingDefinition(custom.copyWith(availableSettings: []))!
          .availableSettings,
      isEmpty,
    );
  });

  test('validates trimmed names with a 30-character limit', () {
    final thirtyCharacters = List.filled(30, '👩‍🔧').join();
    expect(validateCustomFieldName('  ', []), CustomFieldNameError.empty);
    expect(validateCustomFieldName(' $thirtyCharacters ', []), isNull);
    expect(
      validateCustomFieldName('${thirtyCharacters}a', []),
      CustomFieldNameError.tooLong,
    );
    expect(
      validateCustomFieldName(' 車重 ', ['車重']),
      CustomFieldNameError.duplicate,
    );
  });

  test('generates an alphanumeric key that avoids reserved keys', () {
    expect(nextCustomFieldKey({}), 'customField1');
    expect(
      nextCustomFieldKey({'customField1', 'customField2', 'customField4'}),
      'customField3',
    );
  });
}
