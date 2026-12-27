import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rc_setting_manager/app/app_theme.dart';
import 'package:rc_setting_manager/models/car.dart';
import 'package:rc_setting_manager/models/manufacturer.dart';
import 'package:rc_setting_manager/models/run_log.dart';
import 'package:rc_setting_manager/models/saved_setting.dart';
import 'package:rc_setting_manager/pages/car_selection_page.dart';
import 'package:rc_setting_manager/pages/car_setting_page.dart';
import 'package:rc_setting_manager/pages/history_page.dart';
import 'package:rc_setting_manager/pages/import_export_page.dart';
import 'package:rc_setting_manager/pages/my_garage_page.dart';
import 'package:rc_setting_manager/pages/settings_page.dart';
import 'package:rc_setting_manager/pages/statistics_page.dart';
import 'package:rc_setting_manager/pages/tools_page.dart';
import 'package:rc_setting_manager/providers/app_mode_provider.dart';
import 'package:rc_setting_manager/providers/settings_provider.dart';
import 'package:rc_setting_manager/providers/theme_provider.dart';
import 'package:rc_setting_manager/services/auth_service.dart';

double _contrastRatio(Color first, Color second) {
  final a = first.computeLuminance();
  final b = second.computeLuminance();
  final lighter = a > b ? a : b;
  final darker = a < b ? a : b;
  return (lighter + 0.05) / (darker + 0.05);
}

Car _buildCar({
  String id = 'tamiya/trf421',
  String name = 'TRF421',
  bool isInGarage = true,
}) {
  return Car(
    id: id,
    name: name,
    imageUrl: '',
    manufacturer: Manufacturer(id: 'tamiya', name: 'Tamiya', logoPath: ''),
    category: 'touring',
    isInGarage: isInGarage,
  );
}

SettingsProvider _createProvider({
  bool isEnglish = false,
  List<Car> cars = const [],
  List<SavedSetting> savedSettings = const [],
  List<RunLog> runLogs = const [],
  bool paperEditor = false,
}) {
  SharedPreferences.setMockInitialValues({
    'language_settings': isEnglish,
    'cars_settings': jsonEncode(cars.map((car) => car.toJson()).toList()),
    'saved_settings':
        jsonEncode(savedSettings.map((setting) => setting.toJson()).toList()),
    'run_logs': jsonEncode(runLogs.map((runLog) => runLog.toJson()).toList()),
    'editor_layout_paper': paperEditor,
    'weather_location_api_prompt_suppressed_v1': true,
    'tutorial_completed_v1': true,
  });

  return SettingsProvider(
    appModeProvider: AppModeProvider(
      preferredOnline: false,
      isFirebaseReady: false,
    ),
  );
}

Future<void> _waitForInit(
  WidgetTester tester,
  SettingsProvider provider,
) async {
  for (var i = 0; i < 50 && !provider.isInitialized; i++) {
    await tester.pump(const Duration(milliseconds: 10));
  }
  expect(provider.isInitialized, isTrue);
  await tester.pumpAndSettle();
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets(
      'hero gradient cards maintain WCAG AA contrast (${brightness.name})',
      (tester) async {
        final theme =
            brightness == Brightness.dark ? AppTheme.dark() : AppTheme.light();
        final car = _buildCar();
        final setting = SavedSetting(
          id: 's1',
          name: 'Race Setup',
          createdAt: DateTime(2026, 2, 1),
          car: car,
          settings: const {'frontCamber': -1.5},
        );
        final runLog = RunLog(
          id: 'r1',
          car: car,
          runAt: DateTime(2026, 2, 2),
          createdAt: DateTime(2026, 2, 2),
          bestLapMillis: 12345,
          feelTagIds: const [],
          changes: const [],
          memo: '',
        );
        final provider = _createProvider(
          cars: [car],
          savedSettings: [setting],
          runLogs: [runLog],
        );

        // MyGaragePage
        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: provider,
            child: MaterialApp(theme: theme, home: const MyGaragePage()),
          ),
        );
        await _waitForInit(tester, provider);
        final garageHeading = tester.widget<Text>(find.text('1 台のシャーシを管理中'));
        final expectedGarageFg = brightness == Brightness.dark
            ? theme.colorScheme.onPrimaryContainer
            : theme.colorScheme.onPrimary;
        final garageBg = brightness == Brightness.dark
            ? theme.colorScheme.primaryContainer
            : theme.colorScheme.primary;
        expect(garageHeading.style?.color, expectedGarageFg);
        expect(
          _contrastRatio(garageHeading.style!.color!, garageBg),
          greaterThanOrEqualTo(4.5),
        );

        // CarSelectionPage
        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: provider,
            child: MaterialApp(theme: theme, home: const CarSelectionPage()),
          ),
        );
        await tester.pumpAndSettle();
        final shortcutTitle = tester.widget<Text>(find.text('保有している車種'));
        expect(shortcutTitle.style?.color, expectedGarageFg);
        expect(
          _contrastRatio(shortcutTitle.style!.color!, garageBg),
          greaterThanOrEqualTo(4.5),
        );

        // StatisticsPage
        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: provider,
            child: MaterialApp(theme: theme, home: const StatisticsPage()),
          ),
        );
        await tester.pumpAndSettle();
        final runHeroTitle = tester.widget<Text>(find.text('タイムが出るセットを探す'));
        final runHeroBg = brightness == Brightness.dark
            ? theme.colorScheme.tertiaryContainer
            : theme.colorScheme.tertiary;
        expect(runHeroTitle.style?.color, expectedGarageFg);
        expect(
          _contrastRatio(runHeroTitle.style!.color!, runHeroBg),
          greaterThanOrEqualTo(4.5),
        );

        await tester.scrollUntilVisible(
          find.text('保存してきたセッティングをひと目で確認'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        final settingHeroTitle =
            tester.widget<Text>(find.text('保存してきたセッティングをひと目で確認'));
        expect(settingHeroTitle.style?.color, expectedGarageFg);
        expect(
          _contrastRatio(settingHeroTitle.style!.color!, garageBg),
          greaterThanOrEqualTo(4.5),
        );
      },
    );
  }

  testWidgets('embedded tab pages apply bottom clearance and 720 maxWidth',
      (tester) async {
    final car = _buildCar();
    final setting = SavedSetting(
      id: 's1',
      name: 'Setup 1',
      createdAt: DateTime(2026, 2, 1),
      car: car,
      settings: const {},
    );
    final provider = _createProvider(cars: [car], savedSettings: [setting]);

    for (final page in [
      const MyGaragePage(embedded: true),
      const HistoryPage(),
      const ToolsPage(),
    ]) {
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: provider,
          child: MaterialApp(
            theme: AppTheme.light(),
            home: Scaffold(body: page),
          ),
        ),
      );
      await _waitForInit(tester, provider);

      final listView = tester.widget<ListView>(find.byType(ListView).first);
      final padding = listView.padding!.resolve(TextDirection.ltr);
      expect(padding.bottom, greaterThanOrEqualTo(120));

      final constrainedBoxes = tester
          .widgetList<ConstrainedBox>(find.byType(ConstrainedBox))
          .where((box) => box.constraints.maxWidth == 720);
      expect(constrainedBoxes, isNotEmpty);
    }
  });

  testWidgets('history empty states provide primary actions', (tester) async {
    final provider = _createProvider();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(body: HistoryPage()),
        ),
      ),
    );
    await _waitForInit(tester, provider);

    expect(find.text('設定を作成'), findsOneWidget);

    await tester.tap(find.text('走行ログ'));
    await tester.pumpAndSettle();

    expect(find.text('走行メモを記録'), findsOneWidget);
  });

  testWidgets('favorite icon buttons meet 48dp minimum tap target',
      (tester) async {
    final car = _buildCar(id: 'tamiya/trf420x', name: 'TRF420X');
    final provider = _createProvider(cars: [car]);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: CarSettingPage(originalCar: car),
        ),
      ),
    );
    await _waitForInit(tester, provider);
    await tester.pump(const Duration(milliseconds: 600));

    await tester.tap(find.widgetWithText(Tab, 'フロント'));
    await tester.pumpAndSettle();

    final starButtons = find.ancestor(
      of: find.byIcon(Icons.star_border),
      matching: find.byType(IconButton),
    );
    expect(starButtons, findsWidgets);
    for (final element in starButtons.evaluate()) {
      final size = tester.getSize(find.byWidget(element.widget));
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
    }
  });

  testWidgets('paper editor handles narrow width and large text in dark theme',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final car = _buildCar();
    final provider = _createProvider(cars: [car], paperEditor: true);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: MaterialApp(
          theme: AppTheme.dark(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.5)),
            child: child!,
          ),
          home: CarSettingPage(originalCar: car),
        ),
      ),
    );
    await _waitForInit(tester, provider);
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull);
  });

  testWidgets('settings page applies 720 maxWidth across widths and themes',
      (tester) async {
    final provider = _createProvider();
    for (final size in const [Size(360, 800), Size(900, 800)]) {
      await tester.binding.setSurfaceSize(size);
      for (final theme in [AppTheme.light(), AppTheme.dark()]) {
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: provider),
              ChangeNotifierProvider(create: (_) => ThemeProvider()),
              Provider<AuthService?>.value(value: null),
            ],
            child: MaterialApp(theme: theme, home: const SettingsPage()),
          ),
        );
        await _waitForInit(tester, provider);
        final constrainedBoxes = tester
            .widgetList<ConstrainedBox>(find.byType(ConstrainedBox))
            .where((box) => box.constraints.maxWidth == 720);
        expect(constrainedBoxes, isNotEmpty);
        expect(tester.takeException(), isNull);
      }
    }
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('import button uses semantic error color for destructive action',
      (tester) async {
    final provider = _createProvider();
    final theme = AppTheme.light();

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: MaterialApp(theme: theme, home: const ImportExportPage()),
      ),
    );
    await _waitForInit(tester, provider);

    final importButton = find.ancestor(
      of: find.text('全てインポート'),
      matching: find.byType(FilledButton),
    );
    expect(importButton, findsOneWidget);
    final style = tester.widget<FilledButton>(importButton).style;
    expect(
      style?.backgroundColor?.resolve(<WidgetState>{}),
      theme.colorScheme.error,
    );
    expect(
      style?.foregroundColor?.resolve(<WidgetState>{}),
      theme.colorScheme.onError,
    );
  });
}
