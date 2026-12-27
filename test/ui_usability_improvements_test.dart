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
import 'package:rc_setting_manager/pages/car_list_page.dart';
import 'package:rc_setting_manager/pages/car_selection_page.dart';
import 'package:rc_setting_manager/pages/car_setting_page.dart';
import 'package:rc_setting_manager/pages/history_page.dart';
import 'package:rc_setting_manager/pages/home_page.dart';
import 'package:rc_setting_manager/pages/my_garage_page.dart';
import 'package:rc_setting_manager/providers/app_mode_provider.dart';
import 'package:rc_setting_manager/providers/settings_provider.dart';

import 'helpers/app_theme_fonts.dart';

Car _car({
  String id = 'tamiya/trf421',
  String name = 'TRF421',
  bool isInGarage = true,
  String manufacturerId = 'tamiya',
  String manufacturerName = 'Tamiya',
}) {
  return Car(
    id: id,
    name: name,
    imageUrl: '',
    manufacturer: Manufacturer(
      id: manufacturerId,
      name: manufacturerName,
      logoPath: '',
    ),
    category: 'touring',
    isInGarage: isInGarage,
  );
}

SettingsProvider _createProvider({
  bool isEnglish = false,
  List<Car> cars = const [],
  List<SavedSetting> savedSettings = const [],
  List<RunLog> runLogs = const [],
}) {
  SharedPreferences.setMockInitialValues({
    'language_settings': isEnglish,
    'cars_settings': jsonEncode(cars.map((car) => car.toJson()).toList()),
    'saved_settings':
        jsonEncode(savedSettings.map((setting) => setting.toJson()).toList()),
    'run_logs': jsonEncode(runLogs.map((runLog) => runLog.toJson()).toList()),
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
  setUpAll(preloadAppThemeFonts);

  group('Home and My Garage usability', () {
    testWidgets(
      'recent machine card opens latest setting and New setting opens blank editor',
      (tester) async {
        final car = _car();
        final latestSetting = SavedSetting(
          id: 'setting-latest',
          name: 'Race Setup 2026',
          createdAt: DateTime(2026, 5, 1),
          car: car,
          settings: const {'frontCamber': -2.0},
        );
        final provider = _createProvider(
          cars: [car],
          savedSettings: [latestSetting],
        );

        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: provider,
            child: MaterialApp(
              theme: AppTheme.light(),
              home: const HomePage(),
            ),
          ),
        );
        await _waitForInit(tester, provider);

        // カード本体タップで最新設定（編集モード）が開く
        await tester.tap(find.text('最新設定: Race Setup 2026'));
        await tester.pumpAndSettle();

        final editor =
            tester.widget<CarSettingPage>(find.byType(CarSettingPage));
        expect(editor.savedSettingId, 'setting-latest');
        expect(editor.settingName, 'Race Setup 2026');

        // 戻って「新規作成」をタップすると新規セッティング画面が開く
        Navigator.of(tester.element(find.byType(CarSettingPage))).pop();
        await tester.pumpAndSettle();

        await tester.tap(find.text('新規作成'));
        await tester.pumpAndSettle();

        final newEditor =
            tester.widget<CarSettingPage>(find.byType(CarSettingPage));
        expect(newEditor.savedSettingId, isNull);
        expect(newEditor.savedSettings, isNull);
      },
    );

    testWidgets(
      'primary recent machine card action button border meets 3:1 contrast',
      (tester) async {
        final car = _car();
        final latestSetting = SavedSetting(
          id: 'setting-contrast',
          name: 'Contrast Setup',
          createdAt: DateTime(2026, 5, 1),
          car: car,
          settings: const {},
        );
        final provider = _createProvider(
          cars: [car],
          savedSettings: [latestSetting],
        );

        for (final brightness in Brightness.values) {
          final theme = brightness == Brightness.dark
              ? AppTheme.dark()
              : AppTheme.light();
          await tester.pumpWidget(
            ChangeNotifierProvider.value(
              value: provider,
              child: MaterialApp(
                theme: theme,
                home: const HomePage(),
              ),
            ),
          );
          await _waitForInit(tester, provider);

          final button = tester.widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, '新規作成'),
          );
          final borderColor = button.style?.side?.resolve(const {})?.color;
          expect(borderColor, isNotNull);
          final bg = theme.colorScheme.primaryContainer;
          final composited = Color.alphaBlend(borderColor!, bg);
          final a = composited.computeLuminance();
          final b = bg.computeLuminance();
          final lighter = a > b ? a : b;
          final darker = a < b ? a : b;
          final ratio = (lighter + 0.05) / (darker + 0.05);
          expect(
            ratio,
            greaterThanOrEqualTo(3.0),
            reason:
                '${brightness.name} primary card button border contrast was $ratio',
          );
        }
      },
    );

    testWidgets(
      'My Garage lists cars above collapsible owned parts and supports card actions',
      (tester) async {
        final car = _car();
        final setting = SavedSetting(
          id: 'setting-1',
          name: 'Carpet Baseline',
          createdAt: DateTime(2026, 5, 2),
          car: car,
          settings: const {'frontCamber': -1.5},
        );
        final provider = _createProvider(
          cars: [car],
          savedSettings: [setting],
        );

        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: provider,
            child: MaterialApp(
              theme: AppTheme.dark(),
              home: const MyGaragePage(),
            ),
          ),
        );
        await _waitForInit(tester, provider);

        // 保有車種が所持パーツより上に表示されている
        final carY = tester.getTopLeft(find.text('TRF421')).dy;
        final partsTile = find.byKey(const Key('garage-owned-parts-tile'));
        await tester.scrollUntilVisible(partsTile, 200);
        await tester.pumpAndSettle();
        final partsY = tester.getTopLeft(partsTile).dy;
        expect(carY, lessThan(partsY));

        // 所持パーツは初期折りたたみ状態
        expect(find.text('パーツを追加'), findsNothing);
        await tester.tap(find.text('所持パーツ'));
        await tester.pumpAndSettle();
        expect(find.text('パーツを追加'), findsOneWidget);

        // 上へ戻して「最新を開く」動作を確認
        await tester.scrollUntilVisible(
          find.text('最新を開く'),
          -200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('最新を開く'));
        await tester.pumpAndSettle();
        final latestEditor =
            tester.widget<CarSettingPage>(find.byType(CarSettingPage));
        expect(latestEditor.savedSettingId, 'setting-1');
        Navigator.of(tester.element(find.byType(CarSettingPage))).pop();
        await tester.pumpAndSettle();

        // 「新規設定」動作を確認
        await tester.tap(find.text('新規設定'));
        await tester.pumpAndSettle();
        final newEditor =
            tester.widget<CarSettingPage>(find.byType(CarSettingPage));
        expect(newEditor.savedSettingId, isNull);
        Navigator.of(tester.element(find.byType(CarSettingPage))).pop();
        await tester.pumpAndSettle();

        // カード本体タップで車両別履歴が開く
        await tester.scrollUntilVisible(
          find.text('TRF421'),
          -200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('TRF421'));
        await tester.pumpAndSettle();
        expect(find.byType(HistoryPage), findsOneWidget);
        Navigator.of(tester.element(find.byType(HistoryPage))).pop();
        await tester.pumpAndSettle();

        // メニューから「マイガレージから外す」が実行できる
        await tester.tap(find.byTooltip('その他'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('マイガレージから外す'));
        await tester.pumpAndSettle();
        expect(provider.getCarById(car.id)?.isInGarage, isFalse);
      },
    );
  });

  group('History usability', () {
    testWidgets(
      'setting history supports search, sort, car filter, duplicate, and delete',
      (tester) async {
        final carA = _car(id: 'tamiya/trf421', name: 'TRF421');
        final carB = _car(
          id: 'yokomo/bd12',
          name: 'BD12',
          manufacturerId: 'yokomo',
          manufacturerName: 'Yokomo',
        );
        final settingA = SavedSetting(
          id: 's-a',
          name: 'Alpha Carpet',
          createdAt: DateTime(2026, 4, 1),
          car: carA,
          settings: const {'track': 'Yatabe Arena', 'frontCamber': -1.5},
        );
        final settingB = SavedSetting(
          id: 's-b',
          name: 'Zeta Asphalt',
          createdAt: DateTime(2026, 5, 1),
          car: carB,
          settings: const {'track': 'Tamiya Circuit', 'frontCamber': -2.0},
        );
        final provider = _createProvider(
          cars: [carA, carB],
          savedSettings: [settingA, settingB],
        );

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

        // 初期は新しい順（Zeta Asphalt が上）
        expect(
          tester.getTopLeft(find.text('Zeta Asphalt')).dy,
          lessThan(tester.getTopLeft(find.text('Alpha Carpet')).dy),
        );

        // 検索でトラック名にも一致する
        await tester.enterText(
          find.byKey(const Key('history-setting-search-field')),
          'yatabe',
        );
        await tester.pumpAndSettle();
        expect(find.text('Alpha Carpet'), findsOneWidget);
        expect(find.text('Zeta Asphalt'), findsNothing);

        // 一致なし → 条件をリセット
        await tester.enterText(
          find.byKey(const Key('history-setting-search-field')),
          'no-such-setup',
        );
        await tester.pumpAndSettle();
        expect(find.text('条件に合う設定履歴がありません'), findsOneWidget);
        await tester.tap(find.text('条件をリセット'));
        await tester.pumpAndSettle();
        expect(find.text('Alpha Carpet'), findsOneWidget);
        expect(find.text('Zeta Asphalt'), findsOneWidget);

        // 並び替え「古い順」と車種フィルタ
        await tester
            .tap(find.byKey(const Key('history-setting-filter-toggle')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('古い順'));
        await tester.pumpAndSettle();
        expect(
          tester.getTopLeft(find.text('Alpha Carpet')).dy,
          lessThan(tester.getTopLeft(find.text('Zeta Asphalt')).dy),
        );

        await tester.tap(find.byKey(const Key('history-setting-car-filter')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('BD12').last);
        await tester.pumpAndSettle();
        expect(find.text('Zeta Asphalt'), findsOneWidget);
        expect(find.text('Alpha Carpet'), findsNothing);

        // パネル内のリセットを押すと Dropdown 表示と一覧の両方が元に戻る
        await tester.tap(find.text('条件をリセット'));
        await tester.pumpAndSettle();
        expect(find.text('Alpha Carpet'), findsOneWidget);
        expect(find.text('Zeta Asphalt'), findsOneWidget);
        expect(
          tester
              .widget<DropdownButtonFormField<String>>(
                find.descendant(
                  of: find.byKey(const Key('history-setting-car-filter')),
                  matching: find.byType(DropdownButtonFormField<String>),
                ),
              )
              .initialValue,
          '',
        );

        // 再び BD12 で絞ってから複製・削除を検証
        await tester.tap(find.byKey(const Key('history-setting-car-filter')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('BD12').last);
        await tester.pumpAndSettle();
        expect(find.text('Zeta Asphalt'), findsOneWidget);
        expect(find.text('Alpha Carpet'), findsNothing);

        // メニューから複製して新規作成
        await tester.tap(find.byTooltip('メニュー'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('複製して新規作成'));
        await tester.pumpAndSettle();
        final duplicated =
            tester.widget<CarSettingPage>(find.byType(CarSettingPage));
        expect(duplicated.savedSettingId, isNull);
        expect(duplicated.settingName, 'Zeta Asphalt (コピー)');
        Navigator.of(tester.element(find.byType(CarSettingPage))).pop();
        await tester.pumpAndSettle();

        // メニューから削除 → 確認ダイアログ（error カラー）→ 削除確定
        await tester.tap(find.byTooltip('メニュー'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('削除'));
        await tester.pumpAndSettle();
        expect(find.text('設定を削除しますか？'), findsOneWidget);
        final deleteBtn = tester.widget<FilledButton>(
          find.widgetWithText(FilledButton, '削除する'),
        );
        expect(
          deleteBtn.style?.backgroundColor?.resolve(const {}),
          AppTheme.light().colorScheme.error,
        );
        await tester.tap(find.text('削除する'));
        await tester.pumpAndSettle();
        expect(provider.savedSettings.any((s) => s.id == 's-b'), isFalse);
      },
    );

    testWidgets('run log filters start collapsed and toggle open',
        (tester) async {
      final car = _car();
      final runLog = RunLog(
        id: 'r1',
        car: car,
        runAt: DateTime(2026, 5, 1),
        createdAt: DateTime(2026, 5, 1),
        bestLapMillis: 12500,
        feelTagIds: const ['understeer'],
        changes: const [],
        memo: '',
      );
      final provider = _createProvider(cars: [car], runLogs: [runLog]);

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

      await tester.tap(find.text('走行ログ'));
      await tester.pumpAndSettle();

      // 初期状態ではフィルタのドロップダウンは非表示
      expect(find.text('フィーリングタグ'), findsNothing);
      await tester.tap(find.byKey(const Key('history-runlog-filter-toggle')));
      await tester.pumpAndSettle();
      expect(find.text('フィーリングタグ'), findsOneWidget);
    });

    testWidgets(
      'duplicating a setting deep copies nested maps and lists',
      (tester) async {
        final car = _car();
        final originalSetting = SavedSetting(
          id: 's-deep',
          name: 'Nested Setup',
          createdAt: DateTime(2026, 5, 10),
          car: car,
          settings: {
            'nestedMap': {
              'inner': 1,
              'deepList': ['a'],
            },
            'nestedList': [
              1,
              {'x': 2},
            ],
          },
        );
        final provider = _createProvider(
          cars: [car],
          savedSettings: [originalSetting],
        );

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

        await tester.tap(find.byTooltip('メニュー'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('複製して新規作成'));
        await tester.pumpAndSettle();

        final duplicatedPage =
            tester.widget<CarSettingPage>(find.byType(CarSettingPage));
        expect(duplicatedPage.savedSettingId, isNull);
        expect(duplicatedPage.settingName, 'Nested Setup (コピー)');

        final copiedSettings = duplicatedPage.savedSettings!;
        final copiedMap = copiedSettings['nestedMap'] as Map<String, dynamic>;
        copiedMap['inner'] = 999;
        (copiedMap['deepList'] as List).add('mutated');

        final copiedList = copiedSettings['nestedList'] as List;
        copiedList[0] = 999;
        (copiedList[1] as Map)['x'] = 999;

        // 元の SavedSetting / provider 上のデータは変化していないこと
        final storedOriginal =
            provider.savedSettings.firstWhere((s) => s.id == 's-deep');
        for (final source in [
          originalSetting.settings,
          storedOriginal.settings,
        ]) {
          final originalMap = source['nestedMap'] as Map;
          expect(originalMap['inner'], 1);
          expect(originalMap['deepList'], ['a']);

          final originalList = source['nestedList'] as List;
          expect(originalList[0], 1);
          expect((originalList[1] as Map)['x'], 2);
        }
        await tester.pump(const Duration(milliseconds: 600));
      },
    );
  });

  group('Car selection and list usability', () {
    testWidgets(
      'CarSelectionPage searches across manufacturers and validates add sheet',
      (tester) async {
        final carA = _car(id: 'tamiya/trf421', name: 'TRF421');
        final carB = _car(
          id: 'yokomo/bd12',
          name: 'BD12',
          manufacturerId: 'yokomo',
          manufacturerName: 'Yokomo',
        );
        final provider = _createProvider(cars: [carA, carB]);

        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: provider,
            child: MaterialApp(
              theme: AppTheme.light(),
              home: const CarSelectionPage(),
            ),
          ),
        );
        await _waitForInit(tester, provider);

        // 設定ボタンに tooltip が付与されている
        expect(find.byTooltip('設定'), findsOneWidget);

        // 横断検索でメーカー名や車種名から直接車種が開ける
        await tester.enterText(
          find.byKey(const Key('car-selection-search-field')),
          'bd12',
        );
        await tester.pumpAndSettle();
        expect(find.text('BD12'), findsOneWidget);
        expect(find.text('TRF421'), findsNothing);

        await tester.tap(find.text('BD12'));
        await tester.pumpAndSettle();
        final editor =
            tester.widget<CarSettingPage>(find.byType(CarSettingPage));
        expect(editor.originalCar.id, 'yokomo/bd12');
        Navigator.of(tester.element(find.byType(CarSettingPage))).pop();
        await tester.pumpAndSettle();

        // 一致なし時は空状態と検索クリアボタン
        await tester.enterText(
          find.byKey(const Key('car-selection-search-field')),
          'unknown-chassis',
        );
        await tester.pumpAndSettle();
        expect(find.text('「unknown-chassis」に一致する車種がありません'), findsOneWidget);
        await tester.tap(find.text('検索をクリア'));
        await tester.pumpAndSettle();
        expect(find.text('マイガレージ'), findsOneWidget);

        // メーカー追加ボトムシートの入力バリデーション
        await tester.tap(find.byTooltip('メーカーを追加'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('追加'));
        await tester.pumpAndSettle();
        expect(find.text('メーカー名を入力してください。'), findsOneWidget);
        await tester.tap(find.byTooltip('閉じる'));
        await tester.pumpAndSettle();
      },
    );

    testWidgets('CarListPage applies 720 maxWidth and 120 bottom clearance',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1000, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final car = _car(id: 'tamiya/trf421', name: 'TRF421');
      final provider = _createProvider(cars: [car]);

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: provider,
          child: MaterialApp(
            theme: AppTheme.dark(),
            home: CarListPage(manufacturer: car.manufacturer),
          ),
        ),
      );
      await _waitForInit(tester, provider);

      final listView = tester.widget<ListView>(find.byType(ListView));
      final padding = listView.padding as EdgeInsets?;
      expect(padding?.bottom, 120);
      expect(find.byTooltip('車種メニュー'), findsWidgets);

      final boxFinder = find.ancestor(
        of: find.byType(ListView),
        matching: find.byWidgetPredicate(
          (w) => w is ConstrainedBox && w.constraints.maxWidth == 720,
        ),
      );
      expect(boxFinder, findsOneWidget);
    });
  });

  group('CarSettingPage usability', () {
    testWidgets(
      'selects Basic tab initially when no favorites and Favorites tab when present',
      (tester) async {
        final car = _car(id: 'tamiya/trf421', name: 'TRF421');

        // お気に入り 0 件 → Basic (index 1)
        final noFavProvider = _createProvider(
          isEnglish: true,
          cars: [car],
        );
        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: noFavProvider,
            child: MaterialApp(
              theme: AppTheme.light(),
              home: CarSettingPage(originalCar: car),
            ),
          ),
        );
        await _waitForInit(tester, noFavProvider);

        final noFavController = DefaultTabController.of(
          tester.element(find.byKey(const Key('setting-editor-scroll-view'))),
        );
        expect(noFavController.index, 1);
        expect(find.byTooltip('SUPER GT Regulations'), findsOneWidget);

        // 項目横断検索
        await tester.enterText(
          find.byKey(const Key('setting-item-search-field')),
          'camber',
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('matching item'), findsOneWidget);
        expect(find.byType(TabBar), findsNothing);

        // クリアで通常タブ表示へ戻る
        await tester.tap(find.byTooltip('Clear'));
        await tester.pumpAndSettle();
        expect(find.byType(TabBar), findsOneWidget);

        // お気に入り 1 件以上 → Favorites (index 0)
        await tester.pumpWidget(const SizedBox.shrink());
        final favProvider = _createProvider(
          isEnglish: true,
          cars: [car],
        );
        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: favProvider,
            child: const SizedBox.shrink(),
          ),
        );
        await _waitForInit(tester, favProvider);
        await favProvider.toggleFavoriteSetting(car.id, 'frontCamber', true);

        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: favProvider,
            child: MaterialApp(
              theme: AppTheme.dark(),
              home: CarSettingPage(originalCar: car),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final favController = DefaultTabController.of(
          tester.element(find.byKey(const Key('setting-editor-scroll-view'))),
        );
        expect(favController.index, 0);
        await tester.pump(const Duration(milliseconds: 600));
      },
    );

    testWidgets(
      'modified screens render without overflow at 360dp and 1.5x text scale',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 800));
        tester.binding.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(() {
          tester.binding.platformDispatcher.clearTextScaleFactorTestValue();
          return tester.binding.setSurfaceSize(null);
        });

        final car = _car(id: 'tamiya/trf421', name: 'TRF421');
        final setting = SavedSetting(
          id: 's-narrow',
          name: 'Narrow Screen Setup Name',
          createdAt: DateTime(2026, 5, 1),
          car: car,
          settings: const {'frontCamber': -1.5, 'track': 'Yatabe Arena'},
        );
        final provider = _createProvider(
          cars: [car],
          savedSettings: [setting],
        );

        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: provider,
            child: MaterialApp(
              theme: AppTheme.dark(),
              home: const HomePage(),
            ),
          ),
        );
        await _waitForInit(tester, provider);
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('ガレージ'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('履歴'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester
            .tap(find.byKey(const Key('history-setting-filter-toggle')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: provider,
            child: MaterialApp(
              theme: AppTheme.dark(),
              home: const CarSelectionPage(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  });
}
