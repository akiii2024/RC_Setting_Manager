import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../app/app_theme.dart';
import '../domain/settings/setting_label_mode.dart';
import '../providers/theme_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/app_mode_provider.dart';
import '../services/api_consent_service.dart';
import '../services/ai_configuration_service.dart';
import '../services/auth_service.dart';
import '../data/car_settings_definitions.dart';
import '../models/car.dart';
import '../models/car_setting_definition.dart';
import '../models/visibility_settings.dart';
import '../models/settings_operation_result.dart';
import '../presentation/settings/visibility_settings_presenter.dart';
import '../utils/settings_operation_feedback.dart';
import '../utils/app_logger.dart';
import '../utils/app_metadata.dart';
import '../utils/external_url_launcher.dart';
import 'import_export_page.dart';
import 'ai_provider_settings_page.dart';

enum _LocationConsentSetting {
  enabled,
  disabled,
  askWhenUsed,
}

enum _AiConsentSetting {
  enabled,
  askWhenUsed,
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  List<Car> _cars = [];
  Car? _selectedCar;
  bool _canDisplaySetting = false;
  bool _hasLocationConsent = false;
  bool _isLocationPromptSuppressed = false;
  bool _isLoadingLocationConsent = true;
  bool _hasAiConsent = false;
  bool _isLoadingAiConsent = true;
  String? _aiProviderSummary;
  bool _isLoadingAiProvider = true;
  bool _isDeveloperModeUnlocked = false;
  bool _isDeveloperModeEnabled = false;
  bool _isLoadingDeveloperMode = true;
  bool _isDeveloperModeMutationInFlight = false;
  int _versionTapCount = 0;
  bool _isThemeMutationInFlight = false;
  bool _isOnlineModeMutationInFlight = false;
  bool _isCloudOperationInFlight = false;
  bool _isEditorLayoutMutationInFlight = false;
  bool _isLanguageMutationInFlight = false;
  final Set<String> _visibilityMutationsInFlight = <String>{};

  @override
  void initState() {
    super.initState();
    _loadLocationConsentState();
    _loadAiConsentState();
    _loadAiProviderState();
    _loadDeveloperModeState();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Load car list
    final settingsProvider = Provider.of<SettingsProvider>(context);
    _loadCars(settingsProvider);
  }

  void _loadCars(SettingsProvider settingsProvider) {
    final cars = List<Car>.from(settingsProvider.cars);

    setState(() {
      _cars = cars;
      _canDisplaySetting = _cars.isNotEmpty;

      if (_cars.isEmpty) {
        _selectedCar = null;
      } else if (_selectedCar == null ||
          !_cars.any((car) => car.id == _selectedCar!.id)) {
        _selectedCar = _cars.first;
      }
    });
  }

  bool _showOnlineFeatures() => false;

  Widget _buildSectionHeader(BuildContext context, String title) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
      child: Text(
        title,
        style: theme.textTheme.labelLarge?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  List<Widget> _buildSettingsGroup(
    BuildContext context,
    List<Widget> tiles,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    final borderSide = BorderSide(
      color: colorScheme.outlineVariant.withValues(alpha: 0.38),
    );
    final items = <Widget>[];
    for (var i = 0; i < tiles.length; i++) {
      final isFirst = i == 0;
      final isLast = i == tiles.length - 1;
      final borderRadius = BorderRadius.vertical(
        top: isFirst ? const Radius.circular(24) : Radius.zero,
        bottom: isLast ? const Radius.circular(24) : Radius.zero,
      );
      if (!isFirst) {
        items.add(
          DecoratedBox(
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerLow,
              border: Border(left: borderSide, right: borderSide),
            ),
            child: const Divider(indent: 16, endIndent: 16),
          ),
        );
      }
      items.add(
        DecoratedBox(
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerLow,
            borderRadius: borderRadius,
            border: Border(
              top: isFirst ? borderSide : BorderSide.none,
              left: borderSide,
              right: borderSide,
              bottom: isLast ? borderSide : BorderSide.none,
            ),
          ),
          child: ClipRRect(
            borderRadius: borderRadius,
            child: Material(
              type: MaterialType.transparency,
              child: ListTileTheme.merge(
                shape: RoundedRectangleBorder(borderRadius: borderRadius),
                child: tiles[i],
              ),
            ),
          ),
        ),
      );
    }
    return items;
  }

  Widget _trailingChevron(ColorScheme colorScheme) => Icon(
        Icons.chevron_right_rounded,
        size: 22,
        color: colorScheme.onSurfaceVariant,
      );

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final settingsProvider = Provider.of<SettingsProvider>(context);
    final appModeProvider = Provider.of<AppModeProvider?>(context);
    final authService = Provider.of<AuthService?>(context, listen: false);
    final isEnglish = settingsProvider.isEnglish;
    final messenger = ScaffoldMessenger.of(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(isEnglish ? 'Settings' : '設定'),
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
              children: <Widget>[
                _buildSectionHeader(
                  context,
                  isEnglish ? 'Appearance & Language' : '外観と言語',
                ),
                ..._buildSettingsGroup(context, [
                  ListTile(
                    leading: const Icon(Icons.dark_mode_outlined),
                    title: Text(isEnglish ? 'Dark Mode' : 'ダークモード'),
                    subtitle: Text(
                      _themeModeLabel(themeProvider.themeMode, isEnglish),
                    ),
                    trailing: _trailingChevron(colorScheme),
                    onTap: _isThemeMutationInFlight
                        ? null
                        : () => _showThemeModeDialog(context),
                  ),
                  ListTile(
                    leading: const Icon(Icons.language_rounded),
                    title: Text(isEnglish ? 'Language' : '言語'),
                    subtitle: Text(isEnglish ? 'English' : '日本語'),
                    trailing: _trailingChevron(colorScheme),
                    onTap: () => _showLanguageDialog(context),
                  ),
                  ListTile(
                    leading: const Icon(Icons.translate_rounded),
                    title: Text(isEnglish ? 'Setting labels' : '項目名の表記'),
                    subtitle: Text(
                      _settingLabelModeText(
                        settingsProvider.settingLabelMode,
                        isEnglish,
                      ),
                    ),
                    trailing: _trailingChevron(colorScheme),
                    onTap: () => _showSettingLabelModeDialog(context),
                  ),
                ]),
                _buildSectionHeader(
                  context,
                  isEnglish ? 'Setup Editor' : 'セッティング編集',
                ),
                ..._buildSettingsGroup(context, [
                  ListTile(
                    leading: const Icon(Icons.visibility_outlined),
                    title: Text(isEnglish ? 'Display Settings' : '表示設定'),
                    subtitle: Text(
                      isEnglish
                          ? 'Set display items for each machine'
                          : '各マシンごとの表示項目を設定します',
                    ),
                    trailing: _trailingChevron(colorScheme),
                    onTap: () => _showVisibilitySettingsDialog(context),
                  ),
                  ListTile(
                    leading: const Icon(Icons.dashboard_customize_outlined),
                    title: Text(isEnglish ? 'Editor Layout' : '編集レイアウト'),
                    subtitle: Text(
                      settingsProvider.usePaperStyleEditor
                          ? (isEnglish ? 'Paper UI' : '紙UI')
                          : (isEnglish ? 'App UI' : 'アプリUI'),
                    ),
                    trailing: _trailingChevron(colorScheme),
                    onTap: () => _showEditorLayoutDialog(context),
                  ),
                  ListTile(
                    leading: const Icon(Icons.save_outlined),
                    title: Text(isEnglish ? 'Auto Save' : '自動保存'),
                    subtitle: Text(
                      isEnglish
                          ? 'Automatically save setting changes (Coming Soon)'
                          : 'セッティングの変更を自動的に保存します（準備中）',
                    ),
                    trailing: Icon(
                      Icons.lock_outline,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ]),
                _buildSectionHeader(
                  context,
                  isEnglish ? 'Privacy & External Services' : 'プライバシーと外部サービス',
                ),
                ..._buildSettingsGroup(context, [
                  ListTile(
                    title: Text(
                      isEnglish
                          ? 'Location and Weather Services'
                          : '位置情報・天気サービス',
                    ),
                    subtitle: Text(_locationConsentStatusText(isEnglish)),
                    leading: const Icon(Icons.location_on_outlined),
                    trailing: _isLoadingLocationConsent
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : _trailingChevron(colorScheme),
                    onTap: _isLoadingLocationConsent
                        ? null
                        : () => _showLocationConsentSettingsDialog(
                              context,
                              isEnglish,
                            ),
                  ),
                  ListTile(
                    title: Text(
                      isEnglish ? 'AI and OCR Data Sharing' : 'AI・OCRのデータ送信',
                    ),
                    subtitle: Text(_aiConsentStatusText(isEnglish)),
                    leading: const Icon(Icons.policy_outlined),
                    trailing: _isLoadingAiConsent
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : _trailingChevron(colorScheme),
                    onTap: _isLoadingAiConsent
                        ? null
                        : () => _showAiConsentSettingsDialog(
                              context,
                              isEnglish,
                            ),
                  ),
                  if (_isDeveloperModeUnlocked)
                    SwitchListTile(
                      secondary: Icon(
                        Icons.developer_mode_outlined,
                        color: colorScheme.primary,
                      ),
                      title: Text(isEnglish ? 'Developer Mode' : '開発者モード'),
                      subtitle: Text(
                        isEnglish
                            ? 'Enable personal AI API keys and direct requests'
                            : '個人APIキーによるAI利用を有効にします',
                      ),
                      value: _isDeveloperModeEnabled,
                      onChanged: _isLoadingDeveloperMode ||
                              _isDeveloperModeMutationInFlight
                          ? null
                          : (value) =>
                              _setDeveloperModeEnabled(value, isEnglish),
                    ),
                  if (_isDeveloperModeEnabled)
                    ListTile(
                      title: Text(
                        isEnglish ? 'Personal AI API settings' : '個人AI API設定',
                      ),
                      subtitle: Text(
                        _isLoadingAiProvider
                            ? (isEnglish ? 'Loading...' : '読み込み中...')
                            : (_aiProviderSummary ??
                                (isEnglish ? 'Not configured' : '未設定')),
                      ),
                      leading: const Icon(Icons.key_outlined),
                      trailing: _isLoadingAiProvider
                          ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : _trailingChevron(colorScheme),
                      onTap: _isLoadingAiProvider
                          ? null
                          : () async {
                              await Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (context) => AiProviderSettingsPage(
                                    isEnglish: isEnglish,
                                  ),
                                ),
                              );
                              await _loadAiProviderState();
                            },
                    ),
                ]),
                if (_showOnlineFeatures()) ...[
                  _buildSectionHeader(
                    context,
                    isEnglish ? 'Online Features' : 'オンライン機能',
                  ),
                  ..._buildSettingsGroup(context, [
                    ListTile(
                      title: Text(isEnglish ? 'Online Features' : 'オンライン機能'),
                      subtitle: Text(
                        isEnglish
                            ? 'Sign in to sync your data across devices'
                            : 'サインインしてデバイス間でデータを同期',
                      ),
                    ),
                    if (authService == null ||
                        !authService.isFirebaseAvailable) ...[
                      ListTile(
                        title: Text(
                          isEnglish
                              ? 'Firebase Not Available'
                              : 'Firebaseが利用できません',
                        ),
                        subtitle: Text(
                          isEnglish
                              ? 'Please check Firebase configuration'
                              : 'Firebase設定を確認してください',
                        ),
                        leading: Icon(
                          Icons.warning,
                          color: colorScheme.tertiary,
                        ),
                      ),
                    ] else if (!authService.isSignedIn) ...[
                      ListTile(
                        title: Text(
                          isEnglish ? 'Sign In / Sign Up' : 'サインイン / サインアップ',
                        ),
                        subtitle: Text(
                          isEnglish
                              ? 'Create account or sign in to sync data'
                              : 'アカウントを作成またはサインインしてデータを同期',
                        ),
                        leading: const Icon(Icons.login),
                        trailing: _trailingChevron(colorScheme),
                        onTap: () => Navigator.of(context).pushNamed('/login'),
                      ),
                    ] else if (authService.isGuestUser) ...[
                      ListTile(
                        title: Text(isEnglish ? 'Create Account' : 'アカウント作成'),
                        subtitle: Text(
                          isEnglish
                              ? 'Convert guest account to permanent account'
                              : 'ゲストアカウントを永続アカウントに変換',
                        ),
                        leading: Icon(
                          Icons.person_add,
                          color: colorScheme.primary,
                        ),
                        trailing: _trailingChevron(colorScheme),
                        onTap: () => Navigator.of(context).pushNamed('/login'),
                      ),
                      ListTile(
                        title: Text(isEnglish ? 'Guest Account' : 'ゲストアカウント'),
                        subtitle: Text(
                          isEnglish
                              ? 'Your data is saved locally and in cloud'
                              : 'データはローカルとクラウドに保存されています',
                        ),
                        leading: Icon(
                          Icons.person_outline,
                          color: colorScheme.secondary,
                        ),
                      ),
                    ] else ...[
                      ListTile(
                        title: Text(isEnglish ? 'Signed in as' : 'サインイン中'),
                        subtitle: Text(authService.currentUser?.email ?? ''),
                        leading: const Icon(Icons.account_circle),
                      ),
                      SwitchListTile(
                        title: Text(isEnglish ? 'Online Sync' : 'オンライン同期'),
                        subtitle: Text(
                          isEnglish
                              ? 'Automatically sync data to cloud'
                              : 'データを自動的にクラウドに同期',
                        ),
                        value: appModeProvider?.isOnlineActive ?? false,
                        onChanged: appModeProvider == null ||
                                _isOnlineModeMutationInFlight
                            ? null
                            : (bool value) async {
                                setState(
                                    () => _isOnlineModeMutationInFlight = true);
                                try {
                                  if (value) {
                                    await appModeProvider.setOnlineAndInit();
                                    final syncResult =
                                        await settingsProvider.syncToFirebase();
                                    if (!context.mounted) return;
                                    if (syncResult
                                        is SettingsOperationFailure<void>) {
                                      messenger.showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            isEnglish
                                                ? 'Online sync was enabled, but the initial upload failed. Your data remains saved on this device.'
                                                : 'オンライン同期は有効になりましたが、初回同期に失敗しました。データは端末に保存されています。',
                                          ),
                                        ),
                                      );
                                      return;
                                    }
                                    final warning = (syncResult
                                            as SettingsOperationSuccess<void>)
                                        .warning;
                                    if (warning != null) {
                                      handleSettingsOperationResult(
                                        context,
                                        syncResult,
                                        isEnglish: isEnglish,
                                      );
                                      return;
                                    }
                                  } else {
                                    await appModeProvider.setOffline();
                                  }
                                  if (mounted) {
                                    messenger.showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          value
                                              ? (isEnglish
                                                  ? 'Online sync enabled'
                                                  : 'オンライン同期が有効になりました')
                                              : (isEnglish
                                                  ? 'Online sync disabled'
                                                  : 'オンライン同期が無効になりました'),
                                        ),
                                      ),
                                    );
                                  }
                                } catch (e) {
                                  debugLog('Online mode toggle failed: $e');
                                  if (mounted) {
                                    messenger.showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          isEnglish
                                              ? 'Failed to toggle sync.'
                                              : '同期の切り替えに失敗しました。',
                                        ),
                                      ),
                                    );
                                  }
                                } finally {
                                  if (mounted) {
                                    setState(() =>
                                        _isOnlineModeMutationInFlight = false);
                                  }
                                }
                              },
                      ),
                      ListTile(
                        title: Text(isEnglish ? 'Sync Now' : '今すぐ同期'),
                        subtitle: Text(
                          isEnglish
                              ? 'Manually sync data to cloud'
                              : '手動でデータをクラウドに同期',
                        ),
                        leading: const Icon(Icons.sync),
                        trailing: _trailingChevron(colorScheme),
                        onTap: !(appModeProvider?.isOnlineActive ?? false) ||
                                _isCloudOperationInFlight
                            ? null
                            : () async {
                                setState(
                                    () => _isCloudOperationInFlight = true);
                                try {
                                  final result =
                                      await settingsProvider.syncToFirebase();
                                  if (context.mounted &&
                                      handleSettingsOperationResult(
                                        context,
                                        result,
                                        isEnglish: isEnglish,
                                      )) {
                                    messenger.showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          isEnglish
                                              ? 'Data synced successfully'
                                              : 'データの同期が完了しました',
                                        ),
                                      ),
                                    );
                                  }
                                } catch (e) {
                                  if (mounted) {
                                    messenger.showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          isEnglish
                                              ? 'Sync failed.'
                                              : '同期に失敗しました。',
                                        ),
                                      ),
                                    );
                                  }
                                } finally {
                                  if (mounted) {
                                    setState(() =>
                                        _isCloudOperationInFlight = false);
                                  }
                                }
                              },
                      ),
                      ListTile(
                        title: Text(
                          isEnglish ? 'Load from Cloud' : 'クラウドから読み込み',
                        ),
                        subtitle: Text(
                          isEnglish
                              ? 'Load data from cloud storage'
                              : 'クラウドストレージからデータを読み込み',
                        ),
                        leading: const Icon(Icons.cloud_download),
                        trailing: _trailingChevron(colorScheme),
                        onTap: !(appModeProvider?.isOnlineActive ?? false) ||
                                _isCloudOperationInFlight
                            ? null
                            : () async {
                                setState(
                                    () => _isCloudOperationInFlight = true);
                                try {
                                  final result =
                                      await settingsProvider.loadFromFirebase();
                                  if (context.mounted &&
                                      handleSettingsOperationResult(
                                        context,
                                        result,
                                        isEnglish: isEnglish,
                                      )) {
                                    messenger.showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          isEnglish
                                              ? 'Data loaded successfully'
                                              : 'データの読み込みが完了しました',
                                        ),
                                      ),
                                    );
                                  }
                                } catch (e) {
                                  if (mounted) {
                                    messenger.showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          isEnglish
                                              ? 'Load failed.'
                                              : '読み込みに失敗しました。',
                                        ),
                                      ),
                                    );
                                  }
                                } finally {
                                  if (mounted) {
                                    setState(() =>
                                        _isCloudOperationInFlight = false);
                                  }
                                }
                              },
                      ),
                      ListTile(
                        title: Text(isEnglish ? 'Sign Out' : 'サインアウト'),
                        leading: const Icon(Icons.logout),
                        trailing: _trailingChevron(colorScheme),
                        onTap: () async {
                          try {
                            await authService.signOut();
                            if (mounted) {
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text(
                                    isEnglish
                                        ? 'Signed out successfully'
                                        : 'サインアウトしました',
                                  ),
                                ),
                              );
                            }
                          } catch (e) {
                            if (mounted) {
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text(
                                    isEnglish
                                        ? 'Sign out failed.'
                                        : 'サインアウトに失敗しました。',
                                  ),
                                ),
                              );
                            }
                          }
                        },
                      ),
                    ],
                  ]),
                ],
                _buildSectionHeader(
                  context,
                  isEnglish ? 'Data & Support' : 'データとサポート',
                ),
                ..._buildSettingsGroup(context, [
                  ListTile(
                    title: Text(
                      isEnglish ? 'Import / Export' : 'インポート / エクスポート',
                    ),
                    subtitle: Text(
                      isEnglish
                          ? 'Backup and restore data using XML files'
                          : 'XMLファイルを使用してデータをバックアップ・復元',
                    ),
                    leading: const Icon(Icons.import_export),
                    trailing: _trailingChevron(colorScheme),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (context) => const ImportExportPage(),
                        ),
                      );
                    },
                  ),
                  ListTile(
                    key: const Key('tutorial-replay-tile'),
                    title: Text(
                      isEnglish ? 'View Tutorial' : 'チュートリアルを見る',
                    ),
                    subtitle: Text(
                      isEnglish
                          ? 'Review the basic workflow and main controls'
                          : '基本の使い方と主な操作をもう一度確認します',
                    ),
                    leading: const Icon(Icons.help_outline_rounded),
                    trailing: _trailingChevron(colorScheme),
                    onTap: () => Navigator.of(context).pushNamed('/tutorial'),
                  ),
                  ListTile(
                    title: Text(isEnglish ? 'About This App' : 'アプリについて'),
                    leading: const Icon(Icons.info_outline_rounded),
                    trailing: _trailingChevron(colorScheme),
                    onTap: () => _showAboutDialog(context),
                  ),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _loadLocationConsentState() async {
    final results = await Future.wait([
      ApiConsentService.hasConsent(ApiConsentType.weatherAndLocation),
      ApiConsentService.isPromptSuppressed(
        ApiConsentType.weatherAndLocation,
      ),
    ]);

    if (!mounted) {
      return;
    }

    setState(() {
      _hasLocationConsent = results[0];
      _isLocationPromptSuppressed = results[1];
      _isLoadingLocationConsent = false;
    });
  }

  Future<void> _loadAiConsentState() async {
    final hasConsent = await ApiConsentService.hasConsent(
      ApiConsentType.aiAndOcr,
    );

    if (!mounted) {
      return;
    }

    setState(() {
      _hasAiConsent = hasConsent;
      _isLoadingAiConsent = false;
    });
  }

  Future<void> _loadAiProviderState() async {
    try {
      final service = AiConfigurationService();
      final settings = await service.activeSettings;
      final isEnglish = mounted
          ? Provider.of<SettingsProvider>(context, listen: false).isEnglish
          : false;
      if (!mounted) return;
      setState(() {
        // APIキーの状態はセキュアストレージを扱う専用画面でだけ確認する。
        // これにより設定一覧の初期表示をOS資格情報ストアに依存させない。
        _aiProviderSummary = settings.usesManagedGemini
            ? (isEnglish ? 'Standard Gemini' : '標準Gemini')
            : '${settings.provider.displayName} / ${isEnglish ? 'Personal API key' : '個人APIキー'} / ${settings.model}';
        _isLoadingAiProvider = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _aiProviderSummary = null;
        _isLoadingAiProvider = false;
      });
    }
  }

  Future<void> _loadDeveloperModeState() async {
    try {
      final service = AiConfigurationService();
      final unlocked = await service.isDeveloperModeUnlocked;
      final enabled = unlocked && await service.isDeveloperModeEnabled;
      if (!mounted) return;
      setState(() {
        _isDeveloperModeUnlocked = unlocked;
        _isDeveloperModeEnabled = enabled;
        _isLoadingDeveloperMode = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingDeveloperMode = false);
    }
  }

  Future<void> _setDeveloperModeEnabled(bool enabled, bool isEnglish) async {
    if (_isDeveloperModeMutationInFlight) return;
    setState(() => _isDeveloperModeMutationInFlight = true);
    try {
      await AiConfigurationService().setDeveloperModeEnabled(enabled);
      await _loadAiProviderState();
      if (!mounted) return;
      setState(() => _isDeveloperModeEnabled = enabled);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isEnglish
              ? 'Developer mode could not be changed.'
              : '開発者モードを変更できませんでした。'),
        ),
      );
    } finally {
      if (mounted) setState(() => _isDeveloperModeMutationInFlight = false);
    }
  }

  String _locationConsentStatusText(bool isEnglish) {
    if (_isLoadingLocationConsent) {
      return isEnglish ? 'Loading...' : '読み込み中...';
    }
    if (_hasLocationConsent) {
      return isEnglish
          ? 'Enabled for automatic location and weather retrieval'
          : '位置情報・天気の自動取得を利用します';
    }
    if (_isLocationPromptSuppressed) {
      return isEnglish
          ? 'Disabled and the confirmation will not be shown'
          : '利用しない（確認画面を表示しません）';
    }
    return isEnglish
        ? 'The confirmation will be shown when needed'
        : '利用時に確認します';
  }

  String _aiConsentStatusText(bool isEnglish) {
    if (_isLoadingAiConsent) {
      return isEnglish ? 'Loading...' : '読み込み中...';
    }
    if (_hasAiConsent) {
      return isEnglish
          ? 'Consent granted for AI advice and OCR'
          : 'AIアドバイス・OCRの利用に同意済みです';
    }
    return isEnglish
        ? 'The confirmation will be shown when needed'
        : '利用時に確認します';
  }

  Future<void> _showLocationConsentSettingsDialog(
    BuildContext context,
    bool isEnglish,
  ) async {
    final currentSetting = _hasLocationConsent
        ? _LocationConsentSetting.enabled
        : _isLocationPromptSuppressed
            ? _LocationConsentSetting.disabled
            : _LocationConsentSetting.askWhenUsed;

    final selected = await showDialog<_LocationConsentSetting>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text(
          isEnglish ? 'Location and Weather Services' : '位置情報・天気サービス',
        ),
        children: [
          _buildLocationConsentOption(
            dialogContext,
            value: _LocationConsentSetting.enabled,
            currentValue: currentSetting,
            icon: Icons.location_on_outlined,
            title: isEnglish ? 'Use services' : '利用する',
            subtitle: isEnglish
                ? 'Review the consent information and enable automatic retrieval'
                : '同意内容を確認して位置情報・天気の自動取得を有効にします',
          ),
          _buildLocationConsentOption(
            dialogContext,
            value: _LocationConsentSetting.disabled,
            currentValue: currentSetting,
            icon: Icons.location_off_outlined,
            title: isEnglish ? 'Do not use services' : '利用しない',
            subtitle: isEnglish
                ? 'Disable these features and do not show the confirmation'
                : '機能を無効にし、確認画面も表示しません',
          ),
          _buildLocationConsentOption(
            dialogContext,
            value: _LocationConsentSetting.askWhenUsed,
            currentValue: currentSetting,
            icon: Icons.help_outline,
            title: isEnglish ? 'Ask when used' : '利用時に確認する',
            subtitle: isEnglish
                ? 'Show the consent confirmation the next time it is needed'
                : '次回必要になったときに同意画面を表示します',
          ),
        ],
      ),
    );

    if (selected == null || selected == currentSetting || !mounted) {
      return;
    }

    setState(() {
      _isLoadingLocationConsent = true;
    });

    try {
      switch (selected) {
        case _LocationConsentSetting.enabled:
          await ApiConsentService.revokeConsent(
            ApiConsentType.weatherAndLocation,
          );
          if (context.mounted) {
            await ApiConsentService.requestConsent(
              context,
              type: ApiConsentType.weatherAndLocation,
              isEnglish: isEnglish,
            );
          }
        case _LocationConsentSetting.disabled:
          await ApiConsentService.revokeConsent(
            ApiConsentType.weatherAndLocation,
          );
          await ApiConsentService.suppressPrompt(
            ApiConsentType.weatherAndLocation,
          );
        case _LocationConsentSetting.askWhenUsed:
          await ApiConsentService.revokeConsent(
            ApiConsentType.weatherAndLocation,
          );
      }
    } finally {
      await _loadLocationConsentState();
    }
  }

  Widget _buildLocationConsentOption(
    BuildContext context, {
    required _LocationConsentSetting value,
    required _LocationConsentSetting currentValue,
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: value == currentValue
          ? Icon(
              Icons.check,
              color: Theme.of(context).colorScheme.primary,
            )
          : null,
      onTap: () => Navigator.of(context).pop(value),
      contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
    );
  }

  Future<void> _showAiConsentSettingsDialog(
    BuildContext context,
    bool isEnglish,
  ) async {
    final currentSetting = _hasAiConsent
        ? _AiConsentSetting.enabled
        : _AiConsentSetting.askWhenUsed;

    final selected = await showDialog<_AiConsentSetting>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text(
          isEnglish ? 'AI and OCR Data Sharing' : 'AI・OCRのデータ送信',
        ),
        children: [
          _buildAiConsentOption(
            dialogContext,
            value: _AiConsentSetting.enabled,
            currentValue: currentSetting,
            icon: Icons.auto_awesome_outlined,
            title: isEnglish ? 'Use services' : '利用する',
            subtitle: isEnglish
                ? 'Review the consent information and enable AI and OCR'
                : '同意内容を確認してAIアドバイス・OCRを有効にします',
          ),
          _buildAiConsentOption(
            dialogContext,
            value: _AiConsentSetting.askWhenUsed,
            currentValue: currentSetting,
            icon: Icons.undo_outlined,
            title: _hasAiConsent
                ? (isEnglish ? 'Revoke consent' : '同意を取り消す')
                : (isEnglish ? 'Ask when used' : '利用時に確認する'),
            subtitle: isEnglish
                ? 'Ask for consent again the next time AI or OCR is used'
                : '次回AI・OCRを使うときに同意画面を再表示します',
          ),
        ],
      ),
    );

    if (selected == null || selected == currentSetting || !mounted) {
      return;
    }

    setState(() {
      _isLoadingAiConsent = true;
    });

    try {
      switch (selected) {
        case _AiConsentSetting.enabled:
          if (context.mounted) {
            await ApiConsentService.requestConsent(
              context,
              type: ApiConsentType.aiAndOcr,
              isEnglish: isEnglish,
            );
          }
        case _AiConsentSetting.askWhenUsed:
          await ApiConsentService.revokeConsent(
            ApiConsentType.aiAndOcr,
          );
      }
    } finally {
      await _loadAiConsentState();
    }
  }

  Widget _buildAiConsentOption(
    BuildContext context, {
    required _AiConsentSetting value,
    required _AiConsentSetting currentValue,
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: value == currentValue
          ? Icon(
              Icons.check,
              color: Theme.of(context).colorScheme.primary,
            )
          : null,
      onTap: () => Navigator.of(context).pop(value),
      contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
    );
  }

  void _showVisibilitySettingsDialog(BuildContext context) {
    final settingsProvider =
        Provider.of<SettingsProvider>(context, listen: false);
    final isEnglish = settingsProvider.isEnglish;

    if (_canDisplaySetting == false) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(isEnglish
                ? 'Please register a car first to configure display settings'
                : 'この機能はまだ準備中です。')),
      );
      return;
    }

    //if (_cars.isEmpty) {
    //ScaffoldMessenger.of(context).showSnackBar(
    //SnackBar(
    //content: Text(isEnglish
    //? 'Please register a car first to configure display settings'
    //: '表示設定を行うには、まず車両を登録してください')),
    //);
    //return;
    //}

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return PopScope(
              canPop: _visibilityMutationsInFlight.isEmpty,
              child: Theme(
                data: AppTheme.withOutlinedInputs(Theme.of(context)),
                child: AlertDialog(
                  title: Text(isEnglish ? 'Display Settings' : '表示設定'),
                  contentPadding:
                      const EdgeInsets.fromLTRB(24.0, 20.0, 24.0, 24.0),
                  content: SizedBox(
                    width: double.maxFinite,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Car selection dropdown
                        DropdownButtonFormField<Car>(
                          decoration: InputDecoration(
                            labelText: isEnglish ? 'Select Car' : '車両を選択',
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16.0, vertical: 16.0),
                          ),
                          initialValue: _selectedCar,
                          items: _cars.map((car) {
                            return DropdownMenuItem<Car>(
                              value: car,
                              child: Text(car.name),
                            );
                          }).toList(),
                          onChanged: _visibilityMutationsInFlight.isNotEmpty
                              ? null
                              : (Car? value) {
                                  setState(() {
                                    _selectedCar = value;
                                  });
                                },
                        ),
                        const SizedBox(height: 20.0),
                        // Selected car visibility settings
                        if (_selectedCar != null)
                          Expanded(
                            child: _buildVisibilitySettings(
                                context, _selectedCar!, setState),
                          ),
                      ],
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: _visibilityMutationsInFlight.isNotEmpty
                          ? null
                          : () => Navigator.of(context).pop(),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16.0, vertical: 10.0),
                      ),
                      child: Text(isEnglish ? 'Close' : '閉じる'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _changeSettingVisibility({
    required BuildContext dialogContext,
    required StateSetter setDialogState,
    required SettingsProvider settingsProvider,
    required String carId,
    required String settingKey,
    required bool value,
    required bool isEnglish,
  }) async {
    final operationKey = '$carId::$settingKey';
    if (!_visibilityMutationsInFlight.add(operationKey)) return;
    setDialogState(() {});
    try {
      final result = await settingsProvider.toggleSettingVisibility(
        carId,
        settingKey,
        value,
      );
      if (!dialogContext.mounted ||
          !handleSettingsOperationResult(
            dialogContext,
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
      setDialogState(() {});
    } finally {
      _visibilityMutationsInFlight.remove(operationKey);
      if (dialogContext.mounted) {
        setDialogState(() {});
      }
    }
  }

  Widget _buildVisibilitySettings(
      BuildContext context, Car car, StateSetter setState) {
    final settingsProvider =
        Provider.of<SettingsProvider>(context, listen: false);
    final visibilitySettings = settingsProvider.getVisibilitySettings(car.id);
    final isEnglish = settingsProvider.isEnglish;
    final definition = resolveSettingDefinition(car, isEnglish: isEnglish);
    final definitionByKey = <String, SettingItem>{
      for (final setting in definition?.availableSettings ?? <SettingItem>[])
        setting.key: setting,
    };
    final resolvedSettings = settingsProvider.getCarAvailableSettings(car.id);

    if (definitionByKey.isNotEmpty || resolvedSettings.isNotEmpty) {
      return _buildVisibilitySettingsList(
        car: car,
        settingKeys: resolvedSettings,
        definitionByKey: definitionByKey,
        visibilitySettings: visibilitySettings,
        settingsProvider: settingsProvider,
        isEnglish: isEnglish,
        setState: setState,
      );
    }

    // 車種固有の利用可能な設定項目を取得
    List<String> availableSettings = car.availableSettings;

    // 利用可能な設定項目がない場合は従来の全ての設定項目を使用
    if (availableSettings.isEmpty) {
      // Group settings by category
      final Map<String, List<MapEntry<String, String>>> settingGroups =
          isEnglish
              ? {
                  'Basic Information': [
                    const MapEntry('date', 'Date'),
                    const MapEntry('track', 'Track'),
                    const MapEntry('surface', 'Surface'),
                    const MapEntry('airTemp', 'Air Temperature'),
                    const MapEntry('humidity', 'Humidity'),
                    const MapEntry('trackTemp', 'Track Temperature'),
                    const MapEntry('condition', 'Condition'),
                  ],
                  'Front Settings': [
                    const MapEntry('frontCamber', 'Camber Angle'),
                    const MapEntry('frontRideHeight', 'Ride Height'),
                    const MapEntry('frontToe', 'Toe Angle'),
                    const MapEntry('frontCasterAngle', 'Caster Angle'),
                    const MapEntry('frontStabilizer', 'Stabilizer'),
                  ],
                  'Front Damper Settings': [
                    const MapEntry('frontDamperPosition', 'Damper Position'),
                    const MapEntry('frontSpring', 'Spring'),
                  ],
                  'Rear Settings': [
                    const MapEntry('rearCamber', 'Camber Angle'),
                    const MapEntry('rearRideHeight', 'Ride Height'),
                    const MapEntry('rearToe', 'Toe Angle'),
                    const MapEntry('rearStabilizer', 'Stabilizer'),
                  ],
                  'Rear Damper Settings': [
                    const MapEntry('rearDamperPosition', 'Damper Position'),
                    const MapEntry('rearSpring', 'Spring'),
                  ],
                  'Top Settings': [
                    const MapEntry(
                        'upperDeckScrewPosition', 'Upper Deck Screw Position'),
                    const MapEntry('upperDeckflexType', 'Upper Deck Flex Type'),
                    const MapEntry('ballastFrontRight', 'Ballast Front Right'),
                    const MapEntry('ballastFrontLeft', 'Ballast Front Left'),
                    const MapEntry('ballastMiddle', 'Ballast Middle'),
                    const MapEntry('ballastBattery', 'Ballast Battery'),
                  ],
                  'Other Settings': [
                    const MapEntry('motor', 'Motor'),
                    const MapEntry('spurGear', 'Spur Gear'),
                    const MapEntry('pinionGear', 'Pinion Gear'),
                    const MapEntry('battery', 'Battery'),
                    const MapEntry('body', 'Body'),
                    const MapEntry('bodyWeight', 'Body Weight'),
                    const MapEntry('wing', 'Wing'),
                    const MapEntry('tire', 'Tire'),
                    const MapEntry('wheel', 'Wheel'),
                    const MapEntry('tireInsert', 'Tire Insert'),
                  ],
                }
              : {
                  '基本情報': [
                    const MapEntry('date', '日付'),
                    const MapEntry('track', 'トラック'),
                    const MapEntry('surface', '路面'),
                    const MapEntry('airTemp', '気温'),
                    const MapEntry('humidity', '湿度'),
                    const MapEntry('trackTemp', '路面温度'),
                    const MapEntry('condition', 'コンディション'),
                  ],
                  'フロント設定': [
                    const MapEntry('frontCamber', 'キャンバー角'),
                    const MapEntry('frontRideHeight', '車高'),
                    const MapEntry('frontToe', 'トー角'),
                    const MapEntry('frontCasterAngle', 'キャスター角'),
                    const MapEntry('frontStabilizer', 'スタビライザー'),
                  ],
                  'フロントダンパー設定': [
                    const MapEntry('frontDamperPosition', 'ダンパーポジション'),
                    const MapEntry('frontSpring', 'スプリング'),
                  ],
                  'リア設定': [
                    const MapEntry('rearCamber', 'キャンバー角'),
                    const MapEntry('rearRideHeight', '車高'),
                    const MapEntry('rearToe', 'トー角'),
                    const MapEntry('rearStabilizer', 'スタビライザー'),
                  ],
                  'リアダンパー設定': [
                    const MapEntry('rearDamperPosition', 'ダンパーポジション'),
                    const MapEntry('rearSpring', 'スプリング'),
                  ],
                  'トップ設定': [
                    const MapEntry(
                        'upperDeckScrewPosition', 'アッパーデッキスクリューポジション'),
                    const MapEntry('upperDeckflexType', 'アッパーデッキフレックスタイプ'),
                    const MapEntry('ballastFrontRight', 'バラスト前右'),
                    const MapEntry('ballastFrontLeft', 'バラスト前左'),
                    const MapEntry('ballastMiddle', 'バラスト中央'),
                    const MapEntry('ballastBattery', 'バラストバッテリー'),
                  ],
                  'その他設定': [
                    const MapEntry('motor', 'モーター'),
                    const MapEntry('spurGear', 'スパーギア'),
                    const MapEntry('pinionGear', 'ピニオンギア'),
                    const MapEntry('battery', 'バッテリー'),
                    const MapEntry('body', 'ボディ'),
                    const MapEntry('bodyWeight', 'ボディ重量'),
                    const MapEntry('wing', 'ウイング'),
                    const MapEntry('tire', 'タイヤ'),
                    const MapEntry('wheel', 'ホイール'),
                    const MapEntry('tireInsert', 'タイヤインサート'),
                  ],
                };

      return ListView.builder(
        shrinkWrap: true,
        itemCount: settingGroups.length,
        itemBuilder: (context, index) {
          final category = settingGroups.keys.elementAt(index);
          final settings = settingGroups[category]!;

          return ExpansionTile(
            title: Text(category),
            tilePadding:
                const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            childrenPadding: const EdgeInsets.only(left: 16.0, right: 16.0),
            children: settings.map((setting) {
              final key = setting.key;
              final label = setting.value;
              final isVisible =
                  visibilitySettings.settingsVisibility[key] ?? true;

              return SwitchListTile(
                title: Text(label),
                value: isVisible,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
                onChanged: (bool value) async {
                  await _changeSettingVisibility(
                    dialogContext: context,
                    setDialogState: setState,
                    settingsProvider: settingsProvider,
                    carId: car.id,
                    settingKey: key,
                    value: value,
                    isEnglish: isEnglish,
                  );
                },
              );
            }).toList(),
          );
        },
      );
    } else {
      // 車種固有の設定項目を使用して表示
      // 設定項目をカテゴリ別にグループ化するためのヘルパー関数
      bool isDamperSettingKey(String setting) {
        return setting.contains('Damper') ||
            setting.contains('Dumper') ||
            setting.contains('Shock') ||
            setting.contains('Bladder') ||
            setting.contains('Piston') ||
            setting.endsWith('Spring');
      }

      Map<String, List<String>> groupSettingsByCategory(List<String> settings) {
        Map<String, List<String>> groups = {};

        for (var setting in settings) {
          String category = isEnglish ? 'Other' : 'その他';

          if (setting.startsWith('front')) {
            if (isDamperSettingKey(setting)) {
              category = isEnglish ? 'Front Damper Settings' : 'フロントダンパー設定';
            } else {
              category = isEnglish ? 'Front Settings' : 'フロント設定';
            }
          } else if (setting.startsWith('rear')) {
            if (isDamperSettingKey(setting)) {
              category = isEnglish ? 'Rear Damper Settings' : 'リアダンパー設定';
            } else {
              category = isEnglish ? 'Rear Settings' : 'リア設定';
            }
          } else if (setting == 'date' ||
              setting == 'track' ||
              setting == 'surface' ||
              setting == 'airTemp' ||
              setting == 'humidity' ||
              setting == 'trackTemp' ||
              setting == 'condition') {
            category = isEnglish ? 'Basic Information' : '基本情報';
          } else if (setting.contains('upperDeck') ||
              setting.contains('ballast')) {
            category = isEnglish ? 'Top Settings' : 'トップ設定';
          } else if (setting.contains('knucklearm') ||
              setting.contains('steering') ||
              setting.contains('lowerDeck')) {
            category = isEnglish ? 'Top Detailed Settings' : 'トップ詳細設定';
          }

          if (!groups.containsKey(category)) {
            groups[category] = [];
          }
          groups[category]!.add(setting);
        }

        return groups;
      }

      // 設定項目名から表示ラベルを取得するヘルパー関数
      String getSettingLabel(String key) {
        // 英語の場合のラベルマッピング
        Map<String, String> englishLabels = {
          'date': 'Date',
          'track': 'Track',
          'surface': 'Surface',
          'airTemp': 'Air Temperature',
          'humidity': 'Humidity',
          'trackTemp': 'Track Temperature',
          'condition': 'Condition',
          'frontCamber': 'Front Camber Angle',
          'frontRideHeight': 'Front Ride Height',
          'frontDamperPosition': 'Front Damper Position',
          'frontSpring': 'Front Spring',
          'frontToe': 'Front Toe Angle',
          // 他の項目も同様に追加...
        };

        // 日本語の場合のラベルマッピング
        Map<String, String> japaneseLabels = {
          'date': '日付',
          'track': 'トラック',
          'surface': '路面',
          'airTemp': '気温',
          'humidity': '湿度',
          'trackTemp': '路面温度',
          'condition': 'コンディション',
          'frontCamber': 'フロントキャンバー角',
          'frontRideHeight': 'フロントライドハイト',
          'frontDamperPosition': 'フロントダンパーポジション',
          'frontSpring': 'フロントスプリング',
          'frontToe': 'フロントトー角',
          // 他の項目も同様に追加...
        };

        // 言語に応じたラベルを返す
        if (isEnglish) {
          return englishLabels[key] ?? key; // マッピングがない場合はキーをそのまま使用
        } else {
          return japaneseLabels[key] ?? key; // マッピングがない場合はキーをそのまま使用
        }
      }

      // 利用可能な設定項目をカテゴリ別にグループ化
      final groupedSettings = groupSettingsByCategory(availableSettings);

      return ListView.builder(
        shrinkWrap: true,
        itemCount: groupedSettings.length,
        itemBuilder: (context, index) {
          final category = groupedSettings.keys.elementAt(index);
          final settings = groupedSettings[category]!;

          return ExpansionTile(
            title: Text(category),
            tilePadding:
                const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            childrenPadding: const EdgeInsets.only(left: 16.0, right: 16.0),
            children: settings.map((key) {
              final label = getSettingLabel(key);
              final isVisible =
                  visibilitySettings.settingsVisibility[key] ?? true;

              return SwitchListTile(
                title: Text(label),
                value: isVisible,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
                onChanged: (bool value) async {
                  await _changeSettingVisibility(
                    dialogContext: context,
                    setDialogState: setState,
                    settingsProvider: settingsProvider,
                    carId: car.id,
                    settingKey: key,
                    value: value,
                    isEnglish: isEnglish,
                  );
                },
              );
            }).toList(),
          );
        },
      );
    }
  }

  Widget _buildVisibilitySettingsList({
    required Car car,
    required List<String> settingKeys,
    required Map<String, SettingItem> definitionByKey,
    required VisibilitySettings visibilitySettings,
    required SettingsProvider settingsProvider,
    required bool isEnglish,
    required StateSetter setState,
  }) {
    final groupedSettings = VisibilitySettingsPresenter.groupSettingKeys(
      settingKeys: settingKeys,
      definitionByKey: definitionByKey,
      isEnglish: isEnglish,
    );

    return ListView.builder(
      shrinkWrap: true,
      itemCount: groupedSettings.length,
      itemBuilder: (context, index) {
        final category = groupedSettings.keys.elementAt(index);
        final settings = groupedSettings[category]!;

        return ExpansionTile(
          title: Text(category),
          tilePadding:
              const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          childrenPadding: const EdgeInsets.only(left: 16.0, right: 16.0),
          children: settings.map((key) {
            final item = definitionByKey[key];
            final label = item == null
                ? VisibilitySettingsPresenter.settingLabel(key, isEnglish)
                : settingsProvider.settingLabel(item);
            final isVisible =
                visibilitySettings.settingsVisibility[key] ?? true;

            return SwitchListTile(
              title: Text(label),
              value: isVisible,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
              onChanged: (bool value) async {
                await _changeSettingVisibility(
                  dialogContext: context,
                  setDialogState: setState,
                  settingsProvider: settingsProvider,
                  carId: car.id,
                  settingKey: key,
                  value: value,
                  isEnglish: isEnglish,
                );
              },
            );
          }).toList(),
        );
      },
    );
  }

  Future<bool> _setEditorLayout(
    BuildContext dialogContext,
    StateSetter setDialogState,
    SettingsProvider settingsProvider,
    bool value,
    bool isEnglish,
  ) async {
    if (_isEditorLayoutMutationInFlight) return false;
    _isEditorLayoutMutationInFlight = true;
    setDialogState(() {});
    try {
      final result = await settingsProvider.setPaperStyleEditor(value);
      if (!dialogContext.mounted ||
          !handleSettingsOperationResult(
            dialogContext,
            result,
            isEnglish: isEnglish,
          )) {
        return false;
      }
      return switch (result) {
        SettingsOperationSuccess<bool>(:final value) => value ?? false,
        SettingsOperationFailure<bool>() => false,
      };
    } finally {
      _isEditorLayoutMutationInFlight = false;
      if (dialogContext.mounted) {
        setDialogState(() {});
      }
    }
  }

  Future<bool> _toggleLanguage(
    BuildContext dialogContext,
    StateSetter setDialogState,
    SettingsProvider settingsProvider,
    bool isEnglish,
  ) async {
    if (_isLanguageMutationInFlight) return false;
    _isLanguageMutationInFlight = true;
    setDialogState(() {});
    try {
      final result = await settingsProvider.toggleLanguage();
      if (!dialogContext.mounted ||
          !handleSettingsOperationResult(
            dialogContext,
            result,
            isEnglish: isEnglish,
          )) {
        return false;
      }
      return switch (result) {
        SettingsOperationSuccess<bool>(:final value) => value ?? false,
        SettingsOperationFailure<bool>() => false,
      };
    } finally {
      _isLanguageMutationInFlight = false;
      if (dialogContext.mounted) {
        setDialogState(() {});
      }
    }
  }

  String _settingLabelModeText(SettingLabelMode mode, bool isEnglish) =>
      switch (mode) {
        SettingLabelMode.auto => isEnglish ? 'Auto' : '自動',
        SettingLabelMode.japanese => isEnglish ? 'Japanese' : '日本語',
        SettingLabelMode.english =>
          isEnglish ? 'English (original)' : '英語（原表記）',
      };

  Future<void> _showSettingLabelModeDialog(BuildContext context) async {
    final provider = context.read<SettingsProvider>();
    final isEnglish = provider.isEnglish;
    final mode = await showDialog<SettingLabelMode>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text(isEnglish ? 'Setting labels' : '項目名の表記'),
        children: [
          for (final option in SettingLabelMode.values)
            ListTile(
              onTap: () => Navigator.of(dialogContext).pop(option),
              title: Text(_settingLabelModeText(option, isEnglish)),
              selected: option == provider.settingLabelMode,
              trailing: option == provider.settingLabelMode
                  ? const Icon(Icons.check)
                  : null,
            ),
        ],
      ),
    );

    if (!context.mounted || mode == null) return;
    final result = await provider.setSettingLabelMode(mode);
    if (!context.mounted) return;
    handleSettingsOperationResult(context, result, isEnglish: isEnglish);
  }

  String _themeModeLabel(ThemeMode mode, bool isEnglish) => switch (mode) {
        ThemeMode.dark => isEnglish ? 'On' : 'オン',
        ThemeMode.light => isEnglish ? 'Off' : 'オフ',
        ThemeMode.system => isEnglish ? 'Use device settings' : '端末の設定と同期',
      };

  Future<void> _showThemeModeDialog(BuildContext context) async {
    final themeProvider = context.read<ThemeProvider>();
    final isEnglish = context.read<SettingsProvider>().isEnglish;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          Future<void> selectMode(ThemeMode? mode) async {
            if (mode == null || _isThemeMutationInFlight) return;
            if (mode == themeProvider.themeMode) {
              Navigator.of(dialogContext).pop();
              return;
            }

            setState(() => _isThemeMutationInFlight = true);
            setDialogState(() {});
            try {
              final result = await themeProvider.setThemeMode(mode);
              if (!dialogContext.mounted) return;
              final succeeded = handleSettingsOperationResult(
                dialogContext,
                result,
                isEnglish: isEnglish,
              );
              if (succeeded) Navigator.of(dialogContext).pop();
            } finally {
              if (mounted) {
                setState(() => _isThemeMutationInFlight = false);
              }
              if (dialogContext.mounted) setDialogState(() {});
            }
          }

          return PopScope(
            canPop: !_isThemeMutationInFlight,
            child: AlertDialog(
              title: Text(isEnglish ? 'Dark Mode' : 'ダークモード'),
              content: SingleChildScrollView(
                child: RadioGroup<ThemeMode>(
                  groupValue: themeProvider.themeMode,
                  onChanged: selectMode,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final mode in const [
                        ThemeMode.dark,
                        ThemeMode.light,
                        ThemeMode.system,
                      ])
                        RadioListTile<ThemeMode>(
                          title: Text(_themeModeLabel(mode, isEnglish)),
                          value: mode,
                          enabled: !_isThemeMutationInFlight,
                          contentPadding: EdgeInsets.zero,
                        ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: _isThemeMutationInFlight
                      ? null
                      : () => Navigator.of(dialogContext).pop(),
                  child: Text(isEnglish ? 'Cancel' : 'キャンセル'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showEditorLayoutDialog(BuildContext context) {
    final settingsProvider =
        Provider.of<SettingsProvider>(context, listen: false);
    final isEnglish = settingsProvider.isEnglish;
    final usePaperStyleEditor = settingsProvider.usePaperStyleEditor;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setDialogState) => PopScope(
            canPop: !_isEditorLayoutMutationInFlight,
            child: AlertDialog(
              title: Text(isEnglish ? 'Select Editor Layout' : '編集レイアウトを選択'),
              contentPadding: const EdgeInsets.fromLTRB(24.0, 20.0, 24.0, 24.0),
              content: RadioGroup<bool>(
                groupValue: usePaperStyleEditor,
                onChanged: (value) async {
                  if (_isEditorLayoutMutationInFlight) return;
                  if (value == null) {
                    return;
                  }
                  if (value == usePaperStyleEditor) {
                    Navigator.of(context).pop();
                    return;
                  }
                  final changed = await _setEditorLayout(
                    context,
                    setDialogState,
                    settingsProvider,
                    value,
                    isEnglish,
                  );
                  if (!context.mounted || !changed) return;
                  Navigator.of(context).pop();
                },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ListTile(
                      title: Text(isEnglish ? 'App UI' : 'アプリUI'),
                      subtitle: Text(isEnglish
                          ? 'Optimized for quick entry and tab navigation'
                          : 'タブ中心で素早く入力する通常レイアウト'),
                      leading: const Radio<bool>(value: false),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 8.0, vertical: 4.0),
                      onTap: _isEditorLayoutMutationInFlight
                          ? null
                          : () async {
                              if (!usePaperStyleEditor) {
                                Navigator.of(context).pop();
                                return;
                              }
                              final changed = await _setEditorLayout(
                                context,
                                setDialogState,
                                settingsProvider,
                                false,
                                isEnglish,
                              );
                              if (!context.mounted || !changed) return;
                              Navigator.of(context).pop();
                            },
                    ),
                    const SizedBox(height: 8.0),
                    ListTile(
                      title: Text(isEnglish ? 'Paper UI' : '紙UI'),
                      subtitle: Text(isEnglish
                          ? 'Closer to a real setup sheet for paper users'
                          : '紙のセットアップシートに近い見た目'),
                      leading: const Radio<bool>(value: true),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 8.0, vertical: 4.0),
                      onTap: _isEditorLayoutMutationInFlight
                          ? null
                          : () async {
                              if (usePaperStyleEditor) {
                                Navigator.of(context).pop();
                                return;
                              }
                              final changed = await _setEditorLayout(
                                context,
                                setDialogState,
                                settingsProvider,
                                true,
                                isEnglish,
                              );
                              if (!context.mounted || !changed) return;
                              Navigator.of(context).pop();
                            },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: _isEditorLayoutMutationInFlight
                      ? null
                      : () {
                          Navigator.of(context).pop();
                        },
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16.0, vertical: 10.0),
                  ),
                  child: Text(isEnglish ? 'Close' : '閉じる'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showLanguageDialog(BuildContext context) {
    final settingsProvider =
        Provider.of<SettingsProvider>(context, listen: false);
    final isEnglish = settingsProvider.isEnglish;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setDialogState) => PopScope(
            canPop: !_isLanguageMutationInFlight,
            child: AlertDialog(
              title: Text(isEnglish ? 'Select Language' : '言語を選択'),
              contentPadding: const EdgeInsets.fromLTRB(24.0, 20.0, 24.0, 24.0),
              content: RadioGroup<bool>(
                groupValue: isEnglish,
                onChanged: (value) async {
                  if (_isLanguageMutationInFlight) return;
                  if (value == isEnglish) {
                    Navigator.of(context).pop();
                    return;
                  }
                  final changed = await _toggleLanguage(
                    context,
                    setDialogState,
                    settingsProvider,
                    isEnglish,
                  );
                  if (!context.mounted || !changed) return;
                  Navigator.of(context).pop();
                },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ListTile(
                      title: const Text('日本語'),
                      leading: const Radio<bool>(value: false),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 8.0, vertical: 4.0),
                      onTap: _isLanguageMutationInFlight
                          ? null
                          : () async {
                              if (isEnglish) {
                                final changed = await _toggleLanguage(
                                  context,
                                  setDialogState,
                                  settingsProvider,
                                  isEnglish,
                                );
                                if (!context.mounted || !changed) return;
                                Navigator.of(context).pop();
                              } else {
                                Navigator.of(context).pop();
                              }
                            },
                    ),
                    const SizedBox(height: 8.0),
                    ListTile(
                      title: const Text('English'),
                      leading: const Radio<bool>(value: true),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 8.0, vertical: 4.0),
                      onTap: _isLanguageMutationInFlight
                          ? null
                          : () async {
                              if (!isEnglish) {
                                final changed = await _toggleLanguage(
                                  context,
                                  setDialogState,
                                  settingsProvider,
                                  isEnglish,
                                );
                                if (!context.mounted || !changed) return;
                                Navigator.of(context).pop();
                              } else {
                                Navigator.of(context).pop();
                              }
                            },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: _isLanguageMutationInFlight
                      ? null
                      : () {
                          Navigator.of(context).pop();
                        },
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16.0, vertical: 10.0),
                  ),
                  child: Text(isEnglish ? 'Close' : '閉じる'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildExternalLink(
    BuildContext context, {
    required String label,
    required String url,
    required bool isEnglish,
  }) {
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        onPressed: () async {
          try {
            final renderBox = context.findRenderObject();
            await openExternalUrl(
              url,
              sharePositionOrigin: renderBox is RenderBox && renderBox.hasSize
                  ? renderBox.localToGlobal(Offset.zero) & renderBox.size
                  : null,
            );
          } on Object {
            await Clipboard.setData(ClipboardData(text: url));
            if (!context.mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(isEnglish
                    ? 'URL copied to clipboard. Open it in your browser.'
                    : 'URLをコピーしました。ブラウザに貼り付けて開いてください。'),
              ),
            );
          }
        },
        icon: const Icon(Icons.open_in_new),
        label: Text(label),
      ),
    );
  }

  void _showAboutDialog(BuildContext context) {
    final parentContext = context;
    final settingsProvider =
        Provider.of<SettingsProvider>(context, listen: false);
    final isEnglish = settingsProvider.isEnglish;
    final versionFuture = AppMetadata.loadVersion();

    _versionTapCount = 0;
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(isEnglish ? 'About This App' : 'アプリについて'),
          contentPadding: const EdgeInsets.fromLTRB(24.0, 20.0, 24.0, 24.0),
          content: FutureBuilder<String>(
            future: versionFuture,
            builder: (context, snapshot) {
              final version = snapshot.hasError
                  ? (isEnglish ? 'Unavailable' : '取得不可')
                  : snapshot.data ?? (isEnglish ? 'Loading...' : '読み込み中...');
              return SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('RC Setting Manager'),
                    const SizedBox(height: 16),
                    Semantics(
                      button: true,
                      child: InkWell(
                        onTap: snapshot.hasData
                            ? () => _handleVersionTap(isEnglish)
                            : null,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 48),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text(isEnglish
                                ? 'Version: $version'
                                : 'バージョン: $version'),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(isEnglish
                        ? 'An app for managing RC car setups, run records, and telemetry.'
                        : 'RCカーのセッティング、走行記録、テレメトリーを管理するアプリです。'),
                    const SizedBox(height: 8),
                    Text(
                      isEnglish
                          ? 'Links open in a new tab on web and use the system share sheet on other platforms.'
                          : 'Webでは新しいタブで開き、その他の環境では共有シートを使います。',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 20),
                    _buildExternalLink(
                      context,
                      label: 'Privacy Policy',
                      isEnglish: isEnglish,
                      url:
                          'https://akiii2024.github.io/RC_Setting_Manager/privacy.html',
                    ),
                    _buildExternalLink(
                      context,
                      label: isEnglish ? 'GitHub Repository' : 'GitHubリポジトリ',
                      isEnglish: isEnglish,
                      url: 'https://github.com/akiii2024/RC_Setting_Manager',
                    ),
                    _buildExternalLink(
                      context,
                      label: isEnglish ? 'Report an issue' : '不具合を報告する',
                      isEnglish: isEnglish,
                      url:
                          'https://github.com/akiii2024/RC_Setting_Manager/issues',
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () async {
                          Navigator.of(context).pop();
                          await Future<void>.delayed(Duration.zero);
                          if (!parentContext.mounted) return;
                          showLicensePage(
                            context: parentContext,
                            applicationName: 'RC Setting Manager',
                            applicationVersion: version,
                          );
                        },
                        icon: const Icon(Icons.description_outlined),
                        label: Text(isEnglish
                            ? 'Open source licenses'
                            : 'オープンソースライセンス'),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
              },
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                    horizontal: 16.0, vertical: 10.0),
              ),
              child: Text(isEnglish ? 'Close' : '閉じる'),
            ),
          ],
        );
      },
    ).whenComplete(() {
      _versionTapCount = 0;
    });
  }

  Future<void> _handleVersionTap(bool isEnglish) async {
    if (_versionTapCount >= 7) return;
    _versionTapCount++;
    if (_versionTapCount != 7) return;
    try {
      await AiConfigurationService().unlockDeveloperMode();
      if (!mounted) return;
      setState(() => _isDeveloperModeUnlocked = true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isEnglish
              ? 'Developer mode is now available in Settings.'
              : '開発者モードの設定が利用できるようになりました。'),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isEnglish
              ? 'Developer mode could not be unlocked.'
              : '開発者モードを解放できませんでした。'),
        ),
      );
    }
  }
}
