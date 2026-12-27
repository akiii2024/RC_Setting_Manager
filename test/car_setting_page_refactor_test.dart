import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'system_fonts_frame_cleanup.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rc_setting_manager/services/setting_draft_service.dart';
import 'package:rc_setting_manager/app/app_theme.dart';
import 'package:rc_setting_manager/domain/settings/setting_label_mode.dart';
import 'package:rc_setting_manager/models/car.dart';
import 'package:rc_setting_manager/models/manufacturer.dart';
import 'package:rc_setting_manager/models/saved_setting.dart';
import 'package:rc_setting_manager/pages/car_setting_page.dart';
import 'package:rc_setting_manager/providers/app_mode_provider.dart';
import 'package:rc_setting_manager/providers/settings_provider.dart';
import 'package:rc_setting_manager/widgets/signed_angle_input_field.dart';

final _manufacturer = Manufacturer(
  id: 'tamiya',
  name: 'Tamiya',
  logoPath: '',
);

Car _car({
  String id = 'tamiya/trf421',
  String name = 'TRF421',
  bool suppressGaragePrompt = true,
}) {
  return Car(
    id: id,
    name: name,
    imageUrl: '',
    manufacturer: _manufacturer,
    category: 'touring',
    suppressGaragePrompt: suppressGaragePrompt,
  );
}

Future<void> _waitForProvider(
  WidgetTester tester,
  SettingsProvider provider,
) async {
  for (var i = 0; i < 50 && !provider.isInitialized; i++) {
    await tester.pump(const Duration(milliseconds: 10));
  }
  expect(provider.isInitialized, isTrue);
}

Future<SettingsProvider> _pumpEditor(
  WidgetTester tester, {
  required Car car,
  Map<String, dynamic>? savedSettings,
  String? savedSettingId,
  String? settingName,
  List<SavedSetting> storedSettings = const [],
  bool paperEditor = false,
  ThemeData? theme,
  Map<String, dynamic>? initialDraft,
}) async {
  SharedPreferences.setMockInitialValues({
    if (initialDraft != null)
      SettingDraftService(car.id, savedSettingId).key: jsonEncode(initialDraft),
    'language_settings': true,
    'cars_settings': jsonEncode([car.toJson()]),
    'saved_settings':
        jsonEncode(storedSettings.map((setting) => setting.toJson()).toList()),
    'editor_layout_paper': paperEditor,
    'weather_location_api_prompt_suppressed_v1': true,
  });
  final provider = SettingsProvider(
    appModeProvider: AppModeProvider(
      preferredOnline: false,
      isFirebaseReady: false,
    ),
  );

  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: provider,
      child: MaterialApp(
        theme: theme,
        home: CarSettingPage(
          originalCar: car,
          savedSettings: savedSettings,
          savedSettingId: savedSettingId,
          settingName: settingName,
        ),
      ),
    ),
  );
  await _waitForProvider(tester, provider);
  await tester.pump();
  return provider;
}

Finder _textFormFieldWithInitialValue(String value) {
  return find.byWidgetPredicate(
    (widget) => widget is TextFormField && widget.initialValue == value,
  );
}

String _angleText(WidgetTester tester, String key) {
  final field = find.byKey(Key(key));
  final editable =
      find.descendant(of: field, matching: find.byType(EditableText));
  return tester.widget<EditableText>(editable).controller.text;
}

TextField _angleInput(WidgetTester tester, String key) {
  return tester.widget<TextField>(
    find.descendant(of: find.byKey(Key(key)), matching: find.byType(TextField)),
  );
}

double _contrastRatio(Color first, Color second) {
  final firstLuminance = first.computeLuminance();
  final secondLuminance = second.computeLuminance();
  final lighter =
      firstLuminance > secondLuminance ? firstLuminance : secondLuminance;
  final darker =
      firstLuminance < secondLuminance ? firstLuminance : secondLuminance;
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  for (final paperEditor in [false, true]) {
    testWidgets('X4’24 の編集画面に項目名の表記を反映する ($paperEditor)', (tester) async {
      final provider = await _pumpEditor(
        tester,
        car: _car(id: 'xray/x4_24', name: 'X4’24'),
        savedSettings: const {'frontGroundClearance': 5.0},
        paperEditor: paperEditor,
      );
      addTearDown(provider.dispose);
      await tester.pumpAndSettle();

      Future<void> openFront() async {
        final section = paperEditor
            ? find.text('Front').first
            : find.widgetWithText(Tab, 'Front');
        await tester.ensureVisible(section);
        await tester.tap(section);
        await tester.pumpAndSettle();
      }

      await openFront();
      expect(find.text('Front Ride Height'), findsWidgets);

      if (paperEditor) {
        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();
      }
      await provider.setSettingLabelMode(SettingLabelMode.japanese);
      await tester.pumpAndSettle();
      if (paperEditor) await openFront();
      expect(find.text('Front Ride Height'), findsNothing);
      expect(find.text('フロント 車高'), findsWidgets);
    });
  }

  for (final brightness in Brightness.values) {
    for (final section in {
      'Front': const Size(500, 1000),
      'Front Damper': const Size(1200, 1000),
    }.entries) {
      testWidgets('paper dialog outlines ${section.key} inputs ($brightness)',
          (tester) async {
        flushPendingSystemFontsFrame(tester);
        final theme =
            brightness == Brightness.light ? AppTheme.light() : AppTheme.dark();
        await tester.binding.setSurfaceSize(section.value);
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final car = _car(id: 'tamiya/trf420x', name: 'TRF420X');
        final provider = await _pumpEditor(
          tester,
          car: car,
          paperEditor: true,
          theme: theme,
        );
        await tester.pumpAndSettle();

        final pageHeader = find.byWidgetPredicate(
          (widget) =>
              widget is InputDecorator &&
              widget.decoration.labelText == 'Setting Name',
        );
        expect(pageHeader, findsOneWidget);
        final pageHeaderDecoration =
            tester.widget<InputDecorator>(pageHeader).decoration;
        expect(
          (pageHeaderDecoration.enabledBorder! as OutlineInputBorder)
              .borderSide,
          (theme.inputDecorationTheme.enabledBorder! as OutlineInputBorder)
              .borderSide,
        );

        final frontSection = find.text(section.key).first;
        await tester.ensureVisible(frontSection);
        await tester.tap(frontSection);
        await tester.pumpAndSettle();

        final dialog = find.byType(Dialog);
        final inputs = find.descendant(
          of: dialog,
          matching: find.byType(InputDecorator),
        );
        expect(inputs, findsWidgets);

        for (final input in tester.widgetList<InputDecorator>(inputs)) {
          final border = input.decoration.enabledBorder! as OutlineInputBorder;
          expect(border.borderRadius, BorderRadius.circular(18));
          expect(border.borderSide.width, 1);
          expect(border.borderSide.style, BorderStyle.solid);
          expect(border.borderSide.color, theme.colorScheme.outline);
          expect(
            _contrastRatio(
              border.borderSide.color,
              input.decoration.fillColor!,
            ),
            greaterThanOrEqualTo(3),
          );
        }

        expect(
          find.descendant(
              of: dialog,
              matching: find.byWidgetPredicate(
                (widget) => widget is DropdownButtonFormField<String>,
              )),
          findsWidgets,
        );
        if (section.key == 'Front') {
          expect(
            find.descendant(
                of: dialog, matching: find.byType(SignedAngleInputField)),
            findsWidgets,
          );
          final angle = find.byKey(const Key('frontCamberAngle'));
          await tester.ensureVisible(angle);
          await tester.tap(angle);
          await tester.pumpAndSettle();
          final angleDecoration = find.descendant(
            of: angle,
            matching: find.byType(InputDecorator),
          );
          final focusedInput = tester.widget<InputDecorator>(angleDecoration);
          expect(focusedInput.isFocused, isTrue);
          expect(focusedInput.decoration.focusedBorder!.borderSide,
              BorderSide(color: theme.colorScheme.primary, width: 2));
          await tester.enterText(angle, '+');
          await tester.pumpAndSettle();
          final invalidInput = tester.widget<InputDecorator>(angleDecoration);
          expect(invalidInput.decoration.errorText, 'Enter a valid number');
          expect(invalidInput.decoration.focusedErrorBorder!.borderSide,
              BorderSide(color: theme.colorScheme.error, width: 2));
        }
        expect(provider.usePaperStyleEditor, isTrue);
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final restore in [true, false]) {
    testWidgets('draft dialog ${restore ? 'restores' : 'discards'} edits',
        (tester) async {
      final car = _car();
      await _pumpEditor(tester, car: car, initialDraft: {
        'settings': {'motor': 'Draft motor'},
        'name': 'Recovered setup',
        'trackName': 'Recovered circuit',
      });
      await tester.pumpAndSettle();
      expect(find.text('Restore draft?'), findsOneWidget);
      await tester.tap(find.text(restore ? 'Restore' : 'Discard'));
      await tester.pumpAndSettle();
      final nameField = find.byWidgetPredicate((widget) =>
          widget is TextField &&
          widget.decoration?.labelText == 'Setting Name');
      expect(tester.widget<TextField>(nameField).controller!.text,
          restore ? 'Recovered setup' : isNot('Recovered setup'));
      final service = SettingDraftService(car.id, null);
      if (!restore) expect(await service.read(), isNull);
      await tester.enterText(nameField, 'Changed after dialog');
      await tester.pump(const Duration(milliseconds: 600));
      expect((await service.read())?['name'], 'Changed after dialog');
      await tester.tap(find.text('Save Setting'));
      await tester.pumpAndSettle();
      expect(await service.read(), isNull);
    });
  }

  testWidgets('layout switch preserves input and favorite selection',
      (tester) async {
    final car = _car();
    final provider = await _pumpEditor(tester, car: car);

    expect(find.byKey(const Key('setting-editor-scroll-view')), findsOneWidget);

    final appNameField = find.byWidgetPredicate(
      (widget) =>
          widget is TextField && widget.decoration?.labelText == 'Setting Name',
    );
    await tester.enterText(appNameField, 'Layout retained');

    await tester.tap(find.text('Paper UI'));
    await tester.pumpAndSettle();

    expect(provider.usePaperStyleEditor, isTrue);
    expect(find.byKey(const Key('setting-editor-scroll-view')), findsNothing);
    final paperNameField = tester.widget<TextField>(
      find.byWidgetPredicate(
        (widget) =>
            widget is TextField &&
            widget.decoration?.labelText == 'Setting Name',
      ),
    );
    expect(paperNameField.controller?.text, 'Layout retained');

    await tester.tap(find.text('App UI'));
    await tester.pumpAndSettle();
    expect(provider.usePaperStyleEditor, isFalse);

    await provider.toggleFavoriteSetting(car.id, 'date', true);
    await tester.pump();
    expect(provider.getFavoriteSettings(car.id), contains('date'));
    await tester.tap(find.widgetWithText(Tab, 'Favorites'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.star), findsWidgets);
    expect(find.textContaining('No favorite items yet'), findsNothing);
  });

  testWidgets('paper editor updates TRF420X composite piston values',
      (tester) async {
    final car = _car(id: 'tamiya/trf420x', name: 'TRF420X');
    final initialValues = <String, dynamic>{
      'frontDamperPiston': '1.2',
      'frontDamperPistonHole': '2',
      'frontDumperPistonSize': '1.2',
      'frontDumperPistonHole': '2',
    };
    final stored = SavedSetting(
      id: 'trf-composite',
      name: 'Composite Setup',
      createdAt: DateTime(2026, 8, 12),
      car: car,
      settings: initialValues,
    );
    final provider = await _pumpEditor(
      tester,
      car: car,
      savedSettings: initialValues,
      savedSettingId: stored.id,
      settingName: stored.name,
      storedSettings: [stored],
      paperEditor: true,
    );

    final frontDamperSection = find.text('Front Damper').first;
    await tester.ensureVisible(frontDamperSection);
    await tester.pumpAndSettle();
    await tester.tap(frontDamperSection);
    await tester.pumpAndSettle();

    final pistonField = _textFormFieldWithInitialValue('1.2').first;
    final holeField = _textFormFieldWithInitialValue('2').first;
    await tester.ensureVisible(pistonField);
    await tester.pumpAndSettle();
    await tester.enterText(pistonField, '1.4');
    await tester.enterText(holeField, '3');
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Update Setting'));
    await tester.pumpAndSettle();

    final updated = provider.savedSettings.single;
    expect(updated.settings['frontDamperPiston'], '1.4');
    expect(updated.settings['frontDumperPistonSize'], '1.4');
    expect(updated.settings['frontDamperPistonHole'], '3');
    expect(updated.settings['frontDumperPistonHole'], '3');
  });

  testWidgets('editing can save the current values as a new setting',
      (tester) async {
    final car = _car();
    final initialValues = <String, dynamic>{'motor': '17.5T'};
    final stored = SavedSetting(
      id: 'original-setting',
      name: 'Original Setup',
      createdAt: DateTime(2026, 8, 12),
      car: car,
      settings: initialValues,
    );
    final provider = await _pumpEditor(
      tester,
      car: car,
      savedSettings: initialValues,
      savedSettingId: stored.id,
      settingName: stored.name,
      storedSettings: [stored],
    );

    await tester.tap(find.text('Save as New'));
    await tester.pumpAndSettle();

    expect(provider.savedSettings, hasLength(2));
    expect(
      provider.savedSettings.map((setting) => setting.id),
      contains('original-setting'),
    );
    expect(
      provider.savedSettings
          .where((setting) => setting.id != stored.id)
          .single
          .settings['motor'],
      '17.5T',
    );
  });

  for (final paperEditor in [false, true]) {
    testWidgets(
        'camber direction survives edits and layout changes ($paperEditor)',
        (tester) async {
      final car = _car();
      final values = <String, dynamic>{
        'frontCamberAngle': 2.0,
        'rearCamberAngle': -2.0,
      };
      final stored = SavedSetting(
        id: 'camber-regression',
        name: 'Camber Setup',
        createdAt: DateTime(2026, 8, 12),
        car: car,
        settings: values,
      );
      final provider = await _pumpEditor(
        tester,
        car: car,
        savedSettings: values,
        savedSettingId: stored.id,
        settingName: stored.name,
        storedSettings: [stored],
        paperEditor: paperEditor,
        theme: paperEditor ? ThemeData.dark() : ThemeData.light(),
      );
      await tester.pumpAndSettle();

      Future<void> openSection(String name) async {
        final section = provider.usePaperStyleEditor
            ? find.text(name).first
            : find.widgetWithText(Tab, name);
        await tester.ensureVisible(section);
        await tester.pumpAndSettle();
        await tester.tap(section);
        await tester.pumpAndSettle();
      }

      Future<void> closeSection() async {
        if (provider.usePaperStyleEditor) {
          await tester.tap(find.byIcon(Icons.close));
          await tester.pumpAndSettle();
        }
      }

      await openSection('Front');
      final front = find.byKey(const Key('frontCamberAngle'));
      expect(_angleText(tester, 'frontCamberAngle'), '2.0');
      expect(_angleInput(tester, 'frontCamberAngle').decoration?.helperText,
          'Positive camber');
      expect(_angleInput(tester, 'frontCamberAngle').keyboardType,
          const TextInputType.numberWithOptions(decimal: true));

      await tester.enterText(front, '+');
      await tester.pump();
      expect(_angleText(tester, 'frontCamberAngle'), '+');
      expect(_angleInput(tester, 'frontCamberAngle').decoration?.errorText,
          'Enter a valid number');
      await tester.enterText(front, '+2');
      await tester.pump();
      expect(_angleText(tester, 'frontCamberAngle'), '2');
      expect(_angleInput(tester, 'frontCamberAngle').decoration?.errorText,
          isNull);
      await tester.enterText(front, '－２');
      await tester.pump();
      expect(_angleText(tester, 'frontCamberAngle'), '2');
      await closeSection();

      await openSection('Rear');
      await tester.enterText(find.byKey(const Key('rearCamberAngle')), '＋２．０');
      await closeSection();

      await provider.setPaperStyleEditor(!paperEditor);
      await tester.pumpAndSettle();
      await openSection('Front');
      expect(_angleText(tester, 'frontCamberAngle'), '2.0');
      expect(
          tester
              .widget<SegmentedButton<bool>>(
                  find.byKey(const Key('frontCamberAngle_direction')))
              .selected,
          {true});
      await closeSection();
      await openSection('Rear');
      expect(_angleText(tester, 'rearCamberAngle'), '2.0');
      expect(
          tester
              .widget<SegmentedButton<bool>>(
                  find.byKey(const Key('rearCamberAngle_direction')))
              .selected,
          {false});
      await closeSection();

      await tester.tap(find.text('Update Setting'));
      await tester.pumpAndSettle();
      expect(provider.savedSettings.single.settings['frontCamberAngle'], -2.0);
      expect(provider.savedSettings.single.settings['rearCamberAngle'], 2.0);
      expect(tester.takeException(), isNull);
    });
  }

  for (final paperEditor in [false, true]) {
    testWidgets(
        'toe direction survives edits and layout changes ($paperEditor)',
        (tester) async {
      // 紙UIの既存グリッド項目も1列で収まる幅で画面操作を検証する。
      await tester.binding.setSurfaceSize(const Size(500, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final car = _car();
      final values = <String, dynamic>{
        'frontToeAngle': -1.0,
        'rearToeAngle': 3.0,
      };
      final stored = SavedSetting(
        id: 'toe-regression',
        name: 'Toe Setup',
        createdAt: DateTime(2026, 8, 12),
        car: car,
        settings: values,
      );
      final provider = await _pumpEditor(
        tester,
        car: car,
        savedSettings: values,
        savedSettingId: stored.id,
        settingName: stored.name,
        storedSettings: [stored],
        paperEditor: paperEditor,
        theme: paperEditor ? ThemeData.dark() : ThemeData.light(),
      );
      await tester.pumpAndSettle();

      Future<void> openSection() async {
        final section = provider.usePaperStyleEditor
            ? find.text('Top Deck').first
            : find.widgetWithText(Tab, 'Top Deck');
        await tester.ensureVisible(section);
        await tester.pumpAndSettle();
        await tester.tap(section);
        await tester.pumpAndSettle();
      }

      Future<void> closeSection() async {
        if (provider.usePaperStyleEditor) {
          await tester.tap(find.byIcon(Icons.close));
          await tester.pumpAndSettle();
        }
      }

      await openSection();
      expect(_angleText(tester, 'frontToeAngle'), '1.0');
      expect(_angleInput(tester, 'frontToeAngle').decoration?.helperText,
          'Toe-out');
      expect(_angleText(tester, 'rearToeAngle'), '3.0');
      expect(
          _angleInput(tester, 'rearToeAngle').decoration?.helperText, 'Toe-in');
      await tester.enterText(find.byKey(const Key('frontToeAngle')), 'ー２');
      await tester.pump();
      expect(_angleInput(tester, 'frontToeAngle').decoration?.errorText,
          'Enter a valid number');
      await tester.enterText(find.byKey(const Key('frontToeAngle')), '＋１．５');
      await tester.enterText(find.byKey(const Key('rearToeAngle')), '−２．０');
      await tester.pump();
      expect(
          _angleInput(tester, 'frontToeAngle').decoration?.errorText, isNull);
      await closeSection();

      await provider.setPaperStyleEditor(!paperEditor);
      await tester.pumpAndSettle();
      await openSection();
      expect(_angleText(tester, 'frontToeAngle'), '1.5');
      expect(_angleText(tester, 'rearToeAngle'), '2.0');
      expect(
          tester
              .widget<SegmentedButton<bool>>(
                  find.byKey(const Key('frontToeAngle_direction')))
              .selected,
          {false});
      expect(
          tester
              .widget<SegmentedButton<bool>>(
                  find.byKey(const Key('rearToeAngle_direction')))
              .selected,
          {true});
      await closeSection();

      await tester.tap(find.text('Update Setting'));
      await tester.pumpAndSettle();
      expect(provider.savedSettings.single.settings['frontToeAngle'], 1.5);
      expect(provider.savedSettings.single.settings['rearToeAngle'], -2.0);
      expect(tester.takeException(), isNull);
    });
  }
}
