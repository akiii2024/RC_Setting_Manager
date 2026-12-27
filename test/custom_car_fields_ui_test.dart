import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rc_setting_manager/app/app_theme.dart';
import 'package:rc_setting_manager/models/manufacturer.dart';
import 'package:rc_setting_manager/pages/car_list_page.dart';
import 'package:rc_setting_manager/providers/app_mode_provider.dart';
import 'package:rc_setting_manager/providers/settings_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/app_theme_fonts.dart';

Finder _input(String label) => find.byWidgetPredicate(
      (widget) => widget is TextField && widget.decoration?.labelText == label,
    );

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(preloadAppThemeFonts);

  for (final brightness in Brightness.values) {
    testWidgets('adds, saves, renames and removes custom fields ($brightness)',
        (tester) async {
      final isDark = brightness == Brightness.dark;
      await tester.binding.setSurfaceSize(Size(isDark ? 360 : 900, 850));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      SharedPreferences.setMockInitialValues({
        'language_settings': true,
        'editor_layout_paper': false,
        'weather_location_api_prompt_suppressed_v1': true,
      });
      final provider = SettingsProvider(
        appModeProvider: AppModeProvider(
          preferredOnline: false,
          isFirebaseReady: false,
        ),
      );
      addTearDown(provider.dispose);
      final manufacturer = Manufacturer(id: 'test', name: 'Test', logoPath: '');
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: provider,
          child: MaterialApp(
            theme: isDark ? AppTheme.dark() : AppTheme.light(),
            home: CarListPage(manufacturer: manufacturer),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(provider.isInitialized, isTrue);

      await _tapVisible(tester, find.byType(FloatingActionButton));
      expect(find.text('Add custom field'), findsOneWidget);
      await tester.enterText(_input('Model Name'), 'Custom model');
      final fieldName = _input('Field name');
      final addField = find.widgetWithText(OutlinedButton, 'Add field');
      await _tapVisible(tester, addField);
      expect(find.text('Enter a field name.'), findsOneWidget);

      await tester.enterText(fieldName, '  車重  ');
      await _tapVisible(tester, addField);
      expect(find.text('車重'), findsOneWidget);
      await tester.enterText(fieldName, '車重');
      await _tapVisible(tester, addField);
      expect(find.text('Use a different field name.'), findsOneWidget);

      await _tapVisible(tester, find.byType(DropdownButton<String>));
      await _tapVisible(tester, find.text('Text').last);
      await tester.enterText(fieldName, 'モーターメモ');
      await _tapVisible(tester, addField);
      await _tapVisible(tester, find.widgetWithText(TextButton, 'Add'));

      final added =
          provider.cars.singleWhere((car) => car.name == 'Custom model');
      expect(added.availableSettings, ['customField1', 'customField2']);
      expect(added.settingTypes,
          {'customField1': 'number', 'customField2': 'text'});
      expect(added.settingLabels,
          {'customField1': '車重', 'customField2': 'モーターメモ'});

      await _tapVisible(tester, find.text('Custom model'));
      final otherTab = find.widgetWithText(Tab, 'Other');
      await _tapVisible(tester, otherTab);
      await _tapVisible(tester, find.byTooltip('AI Advice'));
      expect(find.text('Use AI and OCR services'), findsOneWidget);
      await _tapVisible(tester, find.widgetWithText(TextButton, 'Cancel'));
      expect(find.text('車重'), findsOneWidget);
      expect(find.text('モーターメモ'), findsOneWidget);

      final numberField = find.byKey(const ValueKey('customField1'));
      await tester.ensureVisible(numberField);
      await tester.enterText(numberField, '12.');
      await tester.pump();
      tester.testTextInput.enterText('12.5');
      await tester.pump();

      final textField = find.byKey(const ValueKey('customField2'));
      await tester.ensureVisible(textField);
      await tester.enterText(textField, 'Test');
      await tester.pump();
      tester.testTextInput.enterText('Test note');
      await tester.pump();

      await tester.tap(find.text('Save Setting'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await _tapVisible(tester, find.text('Not now'));
      final saved = provider.savedSettings.single;
      expect(saved.settings, containsPair('customField1', 12.5));
      expect(saved.settings, containsPair('customField2', 'Test note'));

      await _tapVisible(tester, find.byType(PopupMenuButton<String>));
      await _tapVisible(tester, find.text('Edit Model Settings'));
      await _tapVisible(tester, find.byTooltip('Rename field').first);
      await tester.enterText(fieldName.last, '走行重量');
      await _tapVisible(tester, find.widgetWithText(FilledButton, 'Rename'));
      await _tapVisible(tester, find.byTooltip('Remove field').last);
      expect(find.text('Edit Model Settings'), findsOneWidget);
      await tester.scrollUntilVisible(
        fieldName,
        -160,
        scrollable: find
            .descendant(
              of: find.byType(AlertDialog),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.enterText(fieldName, 'タイヤメモ');
      await _tapVisible(tester, addField);
      await _tapVisible(tester, find.widgetWithText(TextButton, 'Save'));

      final edited = provider.getCarById(added.id)!;
      expect(edited.availableSettings, ['customField1', 'customField3']);
      expect(edited.settingLabels,
          {'customField1': '走行重量', 'customField3': 'タイヤメモ'});
      expect(edited.settingTypes,
          {'customField1': 'number', 'customField3': 'number'});
      expect(
          provider.savedSettings.single.car.settingLabels, added.settingLabels);
      expect(tester.takeException(), isNull);
    });
  }
}
