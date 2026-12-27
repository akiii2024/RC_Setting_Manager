import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/settings_provider.dart';
import '../services/xml_service.dart';
import '../services/file_service.dart';
import '../utils/settings_operation_feedback.dart';
import '../utils/app_logger.dart';

class SimpleImportPage extends StatefulWidget {
  const SimpleImportPage({super.key});

  @override
  State<SimpleImportPage> createState() => _SimpleImportPageState();
}

class _SimpleImportPageState extends State<SimpleImportPage> {
  bool _includeCars = true;
  bool _includeSavedSettings = true;
  bool _includeRunLogs = true;
  bool _includeOwnedParts = true;
  bool _includeVisibilitySettings = true;
  bool _includeLanguageSettings = false;
  bool _isLoading = false;
  bool _isImporting = false;
  List<dynamic> _xmlFiles = [];
  dynamic _selectedFile;
  ImportResult? _previewData;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) {
      _loadXmlFiles();
    }
  }

  Future<void> _loadXmlFiles() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final files = await FileService.getXmlFiles();
      setState(() {
        _xmlFiles = files;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _selectFile(File file) async {
    setState(() {
      _isLoading = true;
      _selectedFile = file;
    });

    try {
      final xmlContent = await FileService.readFileContent(file);
      final previewResult = await XmlService.importFromXml(xmlContent);

      setState(() {
        _previewData = previewResult;
        _isLoading = false;
      });

      _adjustCheckboxesBasedOnFileContent();
    } catch (e) {
      debugLog('Failed to read import file: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              Provider.of<SettingsProvider>(context, listen: false).isEnglish
                  ? 'Failed to read the selected file.'
                  : '選択したファイルの読み込みに失敗しました。',
            ),
          ),
        );
        setState(() {
          _isLoading = false;
          _selectedFile = null;
          _previewData = null;
        });
      }
    }
  }

  void _adjustCheckboxesBasedOnFileContent() {
    if (_previewData == null) return;

    final exportedTypes = _previewData!.metadata.exportedTypes;

    setState(() {
      _includeCars =
          exportedTypes.contains('cars') && _previewData!.cars.isNotEmpty;
      _includeSavedSettings = exportedTypes.contains('savedSettings') &&
          _previewData!.savedSettings.isNotEmpty;
      _includeRunLogs =
          exportedTypes.contains('runLogs') && _previewData!.runLogs.isNotEmpty;
      _includeOwnedParts = exportedTypes.contains('ownedParts') &&
          _previewData!.ownedParts.isNotEmpty;
      _includeVisibilitySettings =
          exportedTypes.contains('visibilitySettings') &&
              _previewData!.visibilitySettings.isNotEmpty;
      _includeLanguageSettings = exportedTypes.contains('languageSettings');
    });
  }

  Future<void> _importSelectedData() async {
    if (_previewData == null) return;

    final settingsProvider =
        Provider.of<SettingsProvider>(context, listen: false);

    if (!_includeCars &&
        !_includeSavedSettings &&
        !_includeRunLogs &&
        !_includeOwnedParts &&
        !_includeVisibilitySettings &&
        !_includeLanguageSettings) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            settingsProvider.isEnglish
                ? 'Please select at least one data type to import.'
                : '少なくとも1つのデータタイプを選択してください。',
          ),
        ),
      );
      return;
    }

    final confirmed = await _showConfirmationDialog();
    if (!confirmed || !mounted) return;

    setState(() {
      _isLoading = true;
      _isImporting = true;
    });

    try {
      final result = await settingsProvider.replacePartialData(
        cars: _includeCars ? _previewData!.cars : null,
        savedSettings:
            _includeSavedSettings ? _previewData!.savedSettings : null,
        runLogs: _includeRunLogs ? _previewData!.runLogs : null,
        ownedParts: _includeOwnedParts ? _previewData!.ownedParts : null,
        visibilitySettings: _includeVisibilitySettings
            ? _previewData!.visibilitySettings
            : null,
        isEnglish: _includeLanguageSettings
            ? (_previewData!.metadata.language == 'en')
            : null,
      );

      if (!mounted ||
          !handleSettingsOperationResult(
            context,
            result,
            isEnglish: settingsProvider.isEnglish,
          )) {
        return;
      }

      if (mounted) {
        setState(() {
          _isLoading = false;
          _isImporting = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              settingsProvider.isEnglish
                  ? 'Selected data imported successfully!'
                  : '選択されたデータのインポートが完了しました！',
            ),
          ),
        );
        Navigator.of(context).pop();
        Navigator.of(context).pop();
      }
    } catch (e) {
      debugLog('Import failed: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              Provider.of<SettingsProvider>(context, listen: false).isEnglish
                  ? 'Import failed. No additional changes were applied.'
                  : 'インポートに失敗しました。追加の変更は適用されていません。',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isImporting = false;
        });
      }
    }
  }

  Future<bool> _showConfirmationDialog() async {
    final settingsProvider =
        Provider.of<SettingsProvider>(context, listen: false);
    final isEnglish = settingsProvider.isEnglish;

    return await showDialog<bool>(
          context: context,
          builder: (BuildContext context) {
            return AlertDialog(
              title: Text(isEnglish ? 'Confirm Import' : 'インポートの確認'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isEnglish
                        ? 'The following data will be replaced:'
                        : '以下のデータが置き換えられます:',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  if (_includeCars)
                    Text(
                        '• ${isEnglish ? "Cars" : "車種"} (${_previewData!.cars.length} ${isEnglish ? "items" : "件"})'),
                  if (_includeSavedSettings)
                    Text(
                        '• ${isEnglish ? "Saved Settings" : "保存された設定"} (${_previewData!.savedSettings.length} ${isEnglish ? "items" : "件"})'),
                  if (_includeRunLogs)
                    Text(
                        '• ${isEnglish ? "Run Logs" : "走行ログ"} (${_previewData!.runLogs.length} ${isEnglish ? "items" : "件"})'),
                  if (_includeOwnedParts)
                    Text(
                        '• Owned Parts (${_previewData!.ownedParts.length} parts)'),
                  if (_includeVisibilitySettings)
                    Text(
                        '• ${isEnglish ? "Visibility Settings" : "表示設定"} (${_previewData!.visibilitySettings.length} ${isEnglish ? "cars" : "台分"})'),
                  if (_includeLanguageSettings)
                    Text('• ${isEnglish ? "Language Settings" : "言語設定"}'),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.errorContainer,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Theme.of(context)
                            .colorScheme
                            .error
                            .withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.warning,
                          color: Theme.of(context).colorScheme.onErrorContainer,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            isEnglish
                                ? 'This action cannot be undone!'
                                : 'この操作は元に戻せません！',
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onErrorContainer,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: Text(isEnglish ? 'Cancel' : 'キャンセル'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  style: FilledButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.error,
                    foregroundColor: Theme.of(context).colorScheme.onError,
                  ),
                  child: Text(isEnglish ? 'Import' : 'インポート'),
                ),
              ],
            );
          },
        ) ??
        false;
  }

  Future<void> _deleteFile(File file) async {
    final settingsProvider =
        Provider.of<SettingsProvider>(context, listen: false);
    final isEnglish = settingsProvider.isEnglish;

    final confirmed = await showDialog<bool>(
          context: context,
          builder: (BuildContext context) {
            return AlertDialog(
              title: Text(isEnglish ? 'Delete File' : 'ファイルを削除'),
              content: Text(
                isEnglish
                    ? 'Are you sure you want to delete this file?'
                    : 'このファイルを削除してもよろしいですか？',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: Text(isEnglish ? 'Cancel' : 'キャンセル'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  style: FilledButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.error,
                    foregroundColor: Theme.of(context).colorScheme.onError,
                  ),
                  child: Text(isEnglish ? 'Delete' : '削除'),
                ),
              ],
            );
          },
        ) ??
        false;

    if (confirmed) {
      try {
        await FileService.deleteFile(file);
        await _loadXmlFiles();
        if (_selectedFile == file) {
          setState(() {
            _selectedFile = null;
            _previewData = null;
          });
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                isEnglish ? 'File deleted successfully' : 'ファイルを削除しました',
              ),
            ),
          );
        }
      } catch (e) {
        debugLog('Failed to delete import file: $e');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                isEnglish ? 'Failed to delete the file.' : 'ファイルの削除に失敗しました。',
              ),
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final settingsProvider = Provider.of<SettingsProvider>(context);
    final isEnglish = settingsProvider.isEnglish;

    // Web環境の場合は機能制限を表示
    if (kIsWeb) {
      return Scaffold(
        appBar: AppBar(title: Text(isEnglish ? 'Import Data' : 'データのインポート')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.web, size: 64),
                const SizedBox(height: 16),
                Text(
                  isEnglish
                      ? 'File import is unavailable on the web.'
                      : 'ファイルインポート機能はWeb版では利用できません',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  isEnglish
                      ? 'Use the Android or iOS app to import files.'
                      : 'この機能を使用するには、AndroidまたはiOSアプリをご利用ください。',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      );
    }

    return PopScope(
      canPop: !_isImporting,
      child: Scaffold(
        appBar: AppBar(
          title:
              Text(isEnglish ? 'Import from Saved Files' : '保存されたファイルからインポート'),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: _isLoading ? null : _loadXmlFiles,
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_xmlFiles.isEmpty && !_isLoading) ...[
                      SizedBox(
                        height: 300,
                        child: Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.folder_open,
                                size: 64,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                              const SizedBox(height: 16),
                              Text(
                                isEnglish
                                    ? 'No XML files found'
                                    : 'XMLファイルが見つかりません',
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                isEnglish
                                    ? 'Export some data first to create XML files.'
                                    : 'まずデータをエクスポートしてXMLファイルを作成してください。',
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ] else if (_selectedFile == null) ...[
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isEnglish ? 'Select XML File' : 'XMLファイルを選択',
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                isEnglish
                                    ? 'Choose an XML file to preview and import.'
                                    : 'プレビューとインポートするXMLファイルを選択してください。',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      _isLoading
                          ? const SizedBox(
                              height: 100,
                              child: Center(child: CircularProgressIndicator()),
                            )
                          : Column(
                              children: _xmlFiles.map((file) {
                                final fileName = file.path.split('/').last;
                                final stat = file.statSync();

                                return Card(
                                  child: ListTile(
                                    leading: Icon(
                                      Icons.description,
                                      color:
                                          Theme.of(context).colorScheme.primary,
                                    ),
                                    title: Text(fileName),
                                    subtitle: Text(
                                      '${isEnglish ? "Modified" : "更新日"}: ${stat.modified.toString().split('.')[0]}',
                                    ),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          tooltip: isEnglish
                                              ? 'Delete file'
                                              : 'ファイルを削除',
                                          icon: Icon(
                                            Icons.delete,
                                            color: Theme.of(context)
                                                .colorScheme
                                                .error,
                                          ),
                                          onPressed: () => _deleteFile(file),
                                        ),
                                        Icon(
                                          Icons.chevron_right_rounded,
                                          size: 22,
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onSurfaceVariant,
                                        ),
                                      ],
                                    ),
                                    onTap: () => _selectFile(file),
                                  ),
                                );
                              }).toList(),
                            ),
                    ] else ...[
                      // ファイルが選択されている場合のプレビューとインポート画面
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.preview,
                                    color:
                                        Theme.of(context).colorScheme.primary,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _selectedFile!.path.split('/').last,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleLarge,
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.close),
                                    onPressed: () {
                                      setState(() {
                                        _selectedFile = null;
                                        _previewData = null;
                                      });
                                    },
                                  ),
                                ],
                              ),
                              if (_previewData != null) ...[
                                const SizedBox(height: 8),
                                if (_previewData!.metadata.exportDate != null)
                                  Text(
                                      '${isEnglish ? "Export Date" : "エクスポート日"}: ${_previewData!.metadata.exportDate}'),
                                if (_previewData!.metadata.version != null)
                                  Text(
                                      '${isEnglish ? "Version" : "バージョン"}: ${_previewData!.metadata.version}'),
                                const SizedBox(height: 8),
                                Text(
                                  isEnglish ? 'Available Data:' : '利用可能なデータ:',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold),
                                ),
                                Text(
                                    '• ${isEnglish ? "Cars" : "車種"}: ${_previewData!.cars.length} ${isEnglish ? "items" : "件"}'),
                                Text(
                                    '• ${isEnglish ? "Saved Settings" : "保存された設定"}: ${_previewData!.savedSettings.length} ${isEnglish ? "items" : "件"}'),
                                Text(
                                    '• ${isEnglish ? "Run Logs" : "走行ログ"}: ${_previewData!.runLogs.length} ${isEnglish ? "items" : "件"}'),
                                Text(
                                    '• ${isEnglish ? "Visibility Settings" : "表示設定"}: ${_previewData!.visibilitySettings.length} ${isEnglish ? "cars" : "台分"}'),
                              ],
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (_previewData != null) ...[
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isEnglish
                                      ? 'Select Data to Import'
                                      : 'インポートするデータを選択',
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                                const SizedBox(height: 16),
                                CheckboxListTile(
                                  title: Text(isEnglish ? 'Cars' : '車種'),
                                  subtitle: Text(
                                      '${_previewData!.cars.length} ${isEnglish ? "items available" : "件利用可能"}'),
                                  value: _includeCars,
                                  onChanged: _previewData!.cars.isNotEmpty
                                      ? (value) {
                                          setState(() {
                                            _includeCars = value ?? false;
                                          });
                                        }
                                      : null,
                                ),
                                CheckboxListTile(
                                  title: Text(
                                      isEnglish ? 'Saved Settings' : '保存された設定'),
                                  subtitle: Text(
                                      '${_previewData!.savedSettings.length} ${isEnglish ? "items available" : "件利用可能"}'),
                                  value: _includeSavedSettings,
                                  onChanged:
                                      _previewData!.savedSettings.isNotEmpty
                                          ? (value) {
                                              setState(() {
                                                _includeSavedSettings =
                                                    value ?? false;
                                              });
                                            }
                                          : null,
                                ),
                                CheckboxListTile(
                                  title: Text(isEnglish ? 'Run Logs' : '走行ログ'),
                                  subtitle: Text(
                                      '${_previewData!.runLogs.length} ${isEnglish ? "items available" : "件利用可能"}'),
                                  value: _includeRunLogs,
                                  onChanged: _previewData!.runLogs.isNotEmpty
                                      ? (value) {
                                          setState(() {
                                            _includeRunLogs = value ?? false;
                                          });
                                        }
                                      : null,
                                ),
                                CheckboxListTile(
                                  title: const Text('Owned Parts'),
                                  subtitle: Text(
                                      '${_previewData!.ownedParts.length} parts available'),
                                  value: _includeOwnedParts,
                                  onChanged: _previewData!.ownedParts.isNotEmpty
                                      ? (value) {
                                          setState(() {
                                            _includeOwnedParts = value ?? false;
                                          });
                                        }
                                      : null,
                                ),
                                CheckboxListTile(
                                  title: Text(isEnglish
                                      ? 'Visibility Settings'
                                      : '表示設定'),
                                  subtitle: Text(
                                      '${_previewData!.visibilitySettings.length} ${isEnglish ? "cars available" : "台分利用可能"}'),
                                  value: _includeVisibilitySettings,
                                  onChanged: _previewData!
                                          .visibilitySettings.isNotEmpty
                                      ? (value) {
                                          setState(() {
                                            _includeVisibilitySettings =
                                                value ?? false;
                                          });
                                        }
                                      : null,
                                ),
                                CheckboxListTile(
                                  title: Text(
                                      isEnglish ? 'Language Settings' : '言語設定'),
                                  subtitle: Text(
                                    _previewData!.metadata.language != null
                                        ? '${isEnglish ? "Language" : "言語"}: ${_previewData!.metadata.language == "en" ? "English" : (isEnglish ? "Japanese" : "日本語")}'
                                        : (isEnglish
                                            ? 'No language data'
                                            : '言語データなし'),
                                  ),
                                  value: _includeLanguageSettings,
                                  onChanged:
                                      _previewData!.metadata.language != null
                                          ? (value) {
                                              setState(() {
                                                _includeLanguageSettings =
                                                    value ?? false;
                                              });
                                            }
                                          : null,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        FilledButton.icon(
                          onPressed: _isLoading ? null : _importSelectedData,
                          icon: _isLoading
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.upload),
                          label: Text(isEnglish
                              ? 'Import Selected Data'
                              : '選択されたデータをインポート'),
                          style: FilledButton.styleFrom(
                            backgroundColor:
                                Theme.of(context).colorScheme.error,
                            foregroundColor:
                                Theme.of(context).colorScheme.onError,
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
