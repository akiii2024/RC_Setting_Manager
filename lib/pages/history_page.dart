import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/run_feel_tags.dart';
import '../models/car.dart';
import '../models/run_log.dart';
import '../models/saved_setting.dart';
import '../models/settings_operation_result.dart';
import '../models/telemetry.dart';
import '../providers/settings_provider.dart';
import '../services/telemetry_repository.dart';
import '../utils/run_log_formatters.dart';
import '../utils/settings_operation_feedback.dart';
import 'car_selection_page.dart';
import 'car_setting_page.dart';
import 'quick_run_log_page.dart';
import 'telemetry_analysis_page.dart';

class HistoryPage extends StatefulWidget {
  final Car? filterCar;

  const HistoryPage({
    super.key,
    this.filterCar,
  });

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

enum _HistoryView {
  settings,
  runLogs,
}

enum _SettingSort {
  newest,
  oldest,
  name,
}

enum _RunLogSort {
  newest,
  fastest,
}

class _HistoryPageState extends State<HistoryPage> {
  final Set<String> _runLogDeletesInFlight = <String>{};
  final Set<String> _settingDeletesInFlight = <String>{};
  final TextEditingController _settingSearchController =
      TextEditingController();
  _HistoryView _selectedView = _HistoryView.settings;
  _SettingSort _settingSort = _SettingSort.newest;
  _RunLogSort _runLogSort = _RunLogSort.newest;
  String _settingSearchQuery = '';
  String? _settingCarId;
  String? _runLogCarId;
  String? _runLogTagId;
  bool _showSettingFilters = false;
  bool _showRunLogFilters = false;

  @override
  void dispose() {
    _settingSearchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<SettingsProvider>(
      builder: (context, settingsProvider, child) {
        final sourceSavedSettings = widget.filterCar == null
            ? settingsProvider.savedSettings
            : settingsProvider.savedSettings
                .where((setting) => setting.car.id == widget.filterCar!.id)
                .toList(growable: false);
        final savedSettings = _applySettingFilters(sourceSavedSettings);
        final sourceRunLogs = widget.filterCar == null
            ? settingsProvider.runLogs
            : settingsProvider.runLogs
                .where((runLog) => runLog.car.id == widget.filterCar!.id)
                .toList(growable: false);
        final runLogs = _applyRunLogFilters(sourceRunLogs);
        final isEnglish = settingsProvider.isEnglish;

        return SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: SegmentedButton<_HistoryView>(
                      segments: [
                        ButtonSegment<_HistoryView>(
                          value: _HistoryView.settings,
                          icon: const Icon(Icons.tune_rounded),
                          label: Text(isEnglish ? 'Settings' : '設定履歴'),
                        ),
                        ButtonSegment<_HistoryView>(
                          value: _HistoryView.runLogs,
                          icon: const Icon(Icons.timer_rounded),
                          label: Text(isEnglish ? 'Run Logs' : '走行ログ'),
                        ),
                      ],
                      selected: {_selectedView},
                      onSelectionChanged: (selection) {
                        setState(() {
                          _selectedView = selection.first;
                        });
                      },
                    ),
                  ),
                  Expanded(
                    child: _selectedView == _HistoryView.settings
                        ? _buildSettingsView(
                            context,
                            savedSettings,
                            sourceSavedSettings,
                            settingsProvider,
                            isEnglish,
                          )
                        : _buildRunLogsView(
                            context,
                            runLogs,
                            sourceRunLogs,
                            settingsProvider,
                            isEnglish,
                          ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  List<SavedSetting> _applySettingFilters(
    List<SavedSetting> sourceSavedSettings,
  ) {
    final query = _settingSearchQuery.trim().toLowerCase();
    final filtered = sourceSavedSettings.where((setting) {
      if (widget.filterCar == null &&
          _settingCarId != null &&
          setting.car.id != _settingCarId) {
        return false;
      }
      if (query.isNotEmpty) {
        final track = setting.settings['track']?.toString() ?? '';
        final haystack =
            '${setting.name} ${setting.car.name} ${setting.car.manufacturer.name} $track'
                .toLowerCase();
        if (!haystack.contains(query)) {
          return false;
        }
      }
      return true;
    }).toList();

    switch (_settingSort) {
      case _SettingSort.newest:
        filtered.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      case _SettingSort.oldest:
        filtered.sort((a, b) => a.createdAt.compareTo(b.createdAt));
      case _SettingSort.name:
        filtered.sort((a, b) {
          final compare = a.name.toLowerCase().compareTo(b.name.toLowerCase());
          if (compare != 0) return compare;
          return b.createdAt.compareTo(a.createdAt);
        });
    }

    return filtered;
  }

  List<RunLog> _applyRunLogFilters(List<RunLog> sourceRunLogs) {
    var filtered = sourceRunLogs.where((runLog) {
      if (widget.filterCar == null &&
          _runLogCarId != null &&
          runLog.car.id != _runLogCarId) {
        return false;
      }
      if (_runLogTagId != null && !runLog.feelTagIds.contains(_runLogTagId)) {
        return false;
      }
      return true;
    }).toList(growable: false);

    filtered = List<RunLog>.from(filtered);
    if (_runLogSort == _RunLogSort.fastest) {
      filtered.sort((a, b) {
        final aHasTime = a.bestLapMillis > 0;
        final bHasTime = b.bestLapMillis > 0;
        if (aHasTime != bHasTime) {
          return aHasTime ? -1 : 1;
        }
        if (aHasTime && bHasTime) {
          final lapComparison = a.bestLapMillis.compareTo(b.bestLapMillis);
          if (lapComparison != 0) {
            return lapComparison;
          }
        }
        return b.runAt.compareTo(a.runAt);
      });
    } else {
      filtered.sort((a, b) => b.runAt.compareTo(a.runAt));
    }

    return filtered;
  }

  Widget _buildSettingsView(
    BuildContext context,
    List<SavedSetting> savedSettings,
    List<SavedSetting> sourceSavedSettings,
    SettingsProvider settingsProvider,
    bool isEnglish,
  ) {
    final bottomPadding = widget.filterCar == null ? 120.0 : 24.0;
    if (sourceSavedSettings.isEmpty) {
      return _buildEmptyState(
        context,
        icon: Icons.history_rounded,
        title: widget.filterCar == null
            ? (isEnglish ? 'No history available' : '履歴がありません')
            : (isEnglish
                ? 'No history for ${widget.filterCar!.name}'
                : '${widget.filterCar!.name} の履歴がありません'),
        message: widget.filterCar == null
            ? (isEnglish
                ? 'Your saved settings will appear here'
                : '保存された設定がここに表示されます')
            : (isEnglish
                ? 'Saved settings for this car will appear here'
                : 'この車両の保存済み設定がここに表示されます'),
        actionLabel: isEnglish ? 'Create Setting' : '設定を作成',
        actionIcon: Icons.add_rounded,
        onAction: () {
          final targetCar = widget.filterCar;
          Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => targetCar == null
                  ? const CarSelectionPage()
                  : CarSettingPage(originalCar: targetCar),
            ),
          );
        },
        bottomPadding: bottomPadding,
      );
    }

    return Column(
      children: [
        _buildSettingControls(context, sourceSavedSettings, isEnglish),
        Expanded(
          child: savedSettings.isEmpty
              ? _buildEmptyState(
                  context,
                  icon: Icons.filter_alt_off_rounded,
                  title: isEnglish ? 'No matching settings' : '条件に合う設定履歴がありません',
                  message: isEnglish
                      ? 'Change the search keyword or car filter.'
                      : '検索キーワードや車種の絞り込み条件を変更してください。',
                  actionLabel: isEnglish ? 'Reset Filters' : '条件をリセット',
                  actionIcon: Icons.refresh_rounded,
                  onAction: _resetSettingFilters,
                  bottomPadding: bottomPadding,
                )
              : ListView.builder(
                  padding: EdgeInsets.only(top: 8, bottom: bottomPadding),
                  itemCount: savedSettings.length,
                  itemBuilder: (context, index) {
                    final setting = savedSettings[index];
                    return _buildHistoryItem(
                      context,
                      setting,
                      settingsProvider,
                      isEnglish,
                    );
                  },
                ),
        ),
      ],
    );
  }

  void _resetSettingFilters() {
    _settingSearchController.clear();
    setState(() {
      _settingSearchQuery = '';
      _settingCarId = null;
      _settingSort = _SettingSort.newest;
    });
  }

  Widget _buildSettingControls(
    BuildContext context,
    List<SavedSetting> sourceSavedSettings,
    bool isEnglish,
  ) {
    final cars = _uniqueCarsFromSavedSettings(sourceSavedSettings);
    final selectedCarValue =
        cars.any((car) => car.id == _settingCarId) ? (_settingCarId ?? '') : '';
    final activeFilterCount =
        (widget.filterCar == null && selectedCarValue.isNotEmpty ? 1 : 0) +
            (_settingSort != _SettingSort.newest ? 1 : 0);

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('history-setting-search-field'),
                    controller: _settingSearchController,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      labelText: isEnglish ? 'Search settings' : '設定を検索',
                      hintText:
                          isEnglish ? 'Name, car, or track' : '設定名・車種・トラック名',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _settingSearchQuery.isNotEmpty
                          ? IconButton(
                              tooltip: isEnglish ? 'Clear' : 'クリア',
                              icon: const Icon(Icons.close_rounded),
                              onPressed: () {
                                _settingSearchController.clear();
                                setState(() {
                                  _settingSearchQuery = '';
                                });
                              },
                            )
                          : null,
                    ),
                    onChanged: (value) {
                      setState(() {
                        _settingSearchQuery = value;
                      });
                    },
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  key: const Key('history-setting-filter-toggle'),
                  tooltip: isEnglish ? 'Sort and filter' : '並び替え・絞り込み',
                  isSelected: _showSettingFilters || activeFilterCount > 0,
                  onPressed: () {
                    setState(() {
                      _showSettingFilters = !_showSettingFilters;
                    });
                  },
                  icon: Badge(
                    isLabelVisible: activeFilterCount > 0,
                    label: Text('$activeFilterCount'),
                    child: Icon(
                      _showSettingFilters
                          ? Icons.expand_less_rounded
                          : Icons.filter_list_rounded,
                    ),
                  ),
                ),
              ],
            ),
            if (_showSettingFilters) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: Text(isEnglish ? 'Newest' : '新しい順'),
                    selected: _settingSort == _SettingSort.newest,
                    onSelected: (_) {
                      setState(() => _settingSort = _SettingSort.newest);
                    },
                  ),
                  ChoiceChip(
                    label: Text(isEnglish ? 'Oldest' : '古い順'),
                    selected: _settingSort == _SettingSort.oldest,
                    onSelected: (_) {
                      setState(() => _settingSort = _SettingSort.oldest);
                    },
                  ),
                  ChoiceChip(
                    label: Text(isEnglish ? 'Name' : '名前順'),
                    selected: _settingSort == _SettingSort.name,
                    onSelected: (_) {
                      setState(() => _settingSort = _SettingSort.name);
                    },
                  ),
                ],
              ),
              if (widget.filterCar == null) ...[
                const SizedBox(height: 12),
                KeyedSubtree(
                  key: const Key('history-setting-car-filter'),
                  child: DropdownButtonFormField<String>(
                    key: ValueKey('history-setting-car-$selectedCarValue'),
                    initialValue: selectedCarValue,
                    decoration: InputDecoration(
                      labelText: isEnglish ? 'Car' : '車種',
                      prefixIcon: const Icon(Icons.directions_car_rounded),
                    ),
                    items: [
                      DropdownMenuItem<String>(
                        value: '',
                        child: Text(isEnglish ? 'All cars' : 'すべての車種'),
                      ),
                      ...cars.map(
                        (car) => DropdownMenuItem<String>(
                          value: car.id,
                          child: Text(car.name),
                        ),
                      ),
                    ],
                    onChanged: (value) {
                      setState(() {
                        _settingCarId =
                            value == null || value.isEmpty ? null : value;
                      });
                    },
                  ),
                ),
              ],
              if (activeFilterCount > 0 || _settingSearchQuery.isNotEmpty) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: _resetSettingFilters,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: Text(isEnglish ? 'Reset' : '条件をリセット'),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  List<Car> _uniqueCarsFromSavedSettings(List<SavedSetting> settings) {
    final seen = <String>{};
    final cars = <Car>[];
    for (final setting in settings) {
      if (seen.add(setting.car.id)) {
        cars.add(setting.car);
      }
    }
    cars.sort((a, b) => a.name.compareTo(b.name));
    return cars;
  }

  Widget _buildRunLogsView(
    BuildContext context,
    List<RunLog> runLogs,
    List<RunLog> sourceRunLogs,
    SettingsProvider settingsProvider,
    bool isEnglish,
  ) {
    final bottomPadding = widget.filterCar == null ? 120.0 : 24.0;
    if (sourceRunLogs.isEmpty) {
      return _buildEmptyState(
        context,
        icon: Icons.timer_rounded,
        title: widget.filterCar == null
            ? (isEnglish ? 'No run logs yet' : '走行ログがありません')
            : (isEnglish
                ? 'No run logs for ${widget.filterCar!.name}'
                : '${widget.filterCar!.name} の走行ログがありません'),
        message: isEnglish
            ? 'Quick run logs will appear here after each run.'
            : '走行後に記録したタイムと感触がここに表示されます',
        actionLabel: isEnglish ? 'Record Run Memo' : '走行メモを記録',
        actionIcon: Icons.add_rounded,
        onAction: () {
          Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => QuickRunLogPage(initialCar: widget.filterCar),
            ),
          );
        },
        bottomPadding: bottomPadding,
      );
    }

    return Column(
      children: [
        _buildRunLogControls(
          context,
          sourceRunLogs,
          isEnglish,
        ),
        Expanded(
          child: runLogs.isEmpty
              ? _buildEmptyState(
                  context,
                  icon: Icons.filter_alt_off_rounded,
                  title: isEnglish ? 'No matching run logs' : '条件に合う走行ログがありません',
                  message: isEnglish
                      ? 'Change the car, tag, or sort filters.'
                      : '車種やタグの絞り込み条件を変更してください。',
                  actionLabel: isEnglish ? 'Reset Filters' : '条件をリセット',
                  actionIcon: Icons.refresh_rounded,
                  onAction: () {
                    setState(() {
                      _runLogCarId = null;
                      _runLogTagId = null;
                    });
                  },
                  bottomPadding: bottomPadding,
                )
              : ListView.builder(
                  padding: EdgeInsets.only(top: 8, bottom: bottomPadding),
                  itemCount: runLogs.length,
                  itemBuilder: (context, index) {
                    final runLog = runLogs[index];
                    return _buildRunLogItem(
                      context,
                      runLog,
                      settingsProvider,
                      isEnglish,
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildRunLogControls(
    BuildContext context,
    List<RunLog> sourceRunLogs,
    bool isEnglish,
  ) {
    final cars = _uniqueCarsFromRunLogs(sourceRunLogs);
    final tagIds =
        sourceRunLogs.expand((runLog) => runLog.feelTagIds).toSet().toList()
          ..sort(
            (a, b) => runFeelTagLabel(a, isEnglish).compareTo(
              runFeelTagLabel(b, isEnglish),
            ),
          );
    final selectedCarValue =
        cars.any((car) => car.id == _runLogCarId) ? (_runLogCarId ?? '') : '';
    final selectedTagValue =
        tagIds.contains(_runLogTagId) ? (_runLogTagId ?? '') : '';
    final activeFilterCount =
        (widget.filterCar == null && selectedCarValue.isNotEmpty ? 1 : 0) +
            (selectedTagValue.isNotEmpty ? 1 : 0);

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SegmentedButton<_RunLogSort>(
                  segments: [
                    ButtonSegment<_RunLogSort>(
                      value: _RunLogSort.newest,
                      icon: const Icon(Icons.schedule_rounded),
                      label: Text(isEnglish ? 'Newest' : '新しい順'),
                    ),
                    ButtonSegment<_RunLogSort>(
                      value: _RunLogSort.fastest,
                      icon: const Icon(Icons.speed_rounded),
                      label: Text(isEnglish ? 'Fastest' : 'タイム順'),
                    ),
                  ],
                  selected: {_runLogSort},
                  onSelectionChanged: (selection) {
                    setState(() {
                      _runLogSort = selection.first;
                    });
                  },
                ),
                FilterChip(
                  key: const Key('history-runlog-filter-toggle'),
                  avatar: Icon(
                    _showRunLogFilters
                        ? Icons.expand_less_rounded
                        : Icons.filter_list_rounded,
                    size: 18,
                  ),
                  label: Text(
                    activeFilterCount > 0
                        ? (isEnglish
                            ? 'Filters ($activeFilterCount)'
                            : '絞り込み ($activeFilterCount)')
                        : (isEnglish ? 'Filters' : '絞り込み'),
                  ),
                  selected: _showRunLogFilters || activeFilterCount > 0,
                  onSelected: (_) {
                    setState(() {
                      _showRunLogFilters = !_showRunLogFilters;
                    });
                  },
                ),
              ],
            ),
            if (_showRunLogFilters) ...[
              const SizedBox(height: 12),
              if (widget.filterCar == null) ...[
                DropdownButtonFormField<String>(
                  key: ValueKey('history-runlog-car-$selectedCarValue'),
                  initialValue: selectedCarValue,
                  decoration: InputDecoration(
                    labelText: isEnglish ? 'Car' : '車種',
                    prefixIcon: const Icon(Icons.directions_car_rounded),
                  ),
                  items: [
                    DropdownMenuItem<String>(
                      value: '',
                      child: Text(isEnglish ? 'All cars' : 'すべての車種'),
                    ),
                    ...cars.map(
                      (car) => DropdownMenuItem<String>(
                        value: car.id,
                        child: Text(car.name),
                      ),
                    ),
                  ],
                  onChanged: (value) {
                    setState(() {
                      _runLogCarId =
                          value == null || value.isEmpty ? null : value;
                    });
                  },
                ),
                const SizedBox(height: 12),
              ],
              DropdownButtonFormField<String>(
                key: ValueKey('history-runlog-tag-$selectedTagValue'),
                initialValue: selectedTagValue,
                decoration: InputDecoration(
                  labelText: isEnglish ? 'Feel tag' : 'フィーリングタグ',
                  prefixIcon: const Icon(Icons.sell_rounded),
                ),
                items: [
                  DropdownMenuItem<String>(
                    value: '',
                    child: Text(isEnglish ? 'All tags' : 'すべてのタグ'),
                  ),
                  ...tagIds.map(
                    (tagId) => DropdownMenuItem<String>(
                      value: tagId,
                      child: Text(runFeelTagLabel(tagId, isEnglish)),
                    ),
                  ),
                ],
                onChanged: (value) {
                  setState(() {
                    _runLogTagId =
                        value == null || value.isEmpty ? null : value;
                  });
                },
              ),
              if (activeFilterCount > 0) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () {
                      setState(() {
                        _runLogCarId = null;
                        _runLogTagId = null;
                      });
                    },
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: Text(isEnglish ? 'Reset' : '条件をリセット'),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  List<Car> _uniqueCarsFromRunLogs(List<RunLog> runLogs) {
    final seen = <String>{};
    final cars = <Car>[];
    for (final runLog in runLogs) {
      if (seen.add(runLog.car.id)) {
        cars.add(runLog.car);
      }
    }
    cars.sort((a, b) => a.name.compareTo(b.name));
    return cars;
  }

  Widget _buildEmptyState(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String message,
    String? actionLabel,
    IconData? actionIcon,
    VoidCallback? onAction,
    double bottomPadding = 24,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(32, 32, 32, 32 + bottomPadding),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              decoration: BoxDecoration(
                color: colorScheme.secondaryContainer,
                shape: BoxShape.circle,
              ),
              padding: const EdgeInsets.all(24),
              child: Icon(
                icon,
                size: 64,
                color: colorScheme.onSecondaryContainer,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: onAction,
                icon: Icon(actionIcon ?? Icons.add_rounded),
                label: Text(actionLabel),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildHistoryItem(
    BuildContext context,
    SavedSetting setting,
    SettingsProvider settingsProvider,
    bool isEnglish,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: () => _openSavedSetting(context, setting),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: colorScheme.secondaryContainer,
                radius: 28,
                child: Icon(
                  Icons.sports_motorsports_rounded,
                  color: colorScheme.onSecondaryContainer,
                  size: 28,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      setting.name,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (setting.kind == SavedSettingKind.runResult) ...[
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Chip(
                          avatar: const Icon(Icons.timer_rounded, size: 16),
                          visualDensity: VisualDensity.compact,
                          label: Text(
                            isEnglish ? 'Run result' : '走行結果',
                          ),
                        ),
                      ),
                    ],
                    if (setting.kind == SavedSettingKind.aiSuggestion) ...[
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Chip(
                          avatar: const Icon(Icons.auto_awesome, size: 16),
                          visualDensity: VisualDensity.compact,
                          label: Text(
                            isEnglish ? 'AI suggestion' : 'AI提案',
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          Icons.directions_car_rounded,
                          size: 18,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            setting.car.name,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          Icons.calendar_today_rounded,
                          size: 16,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _formatDate(setting.createdAt, isEnglish),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: isEnglish ? 'More actions' : 'メニュー',
                icon: Icon(
                  Icons.more_vert_rounded,
                  color: colorScheme.onSurfaceVariant,
                ),
                onSelected: (value) {
                  if (value == 'edit') {
                    _openSavedSetting(context, setting);
                  } else if (value == 'duplicate') {
                    _duplicateSavedSetting(context, setting, isEnglish);
                  } else if (value == 'delete') {
                    _confirmDeleteSetting(
                      context,
                      settingsProvider,
                      setting,
                      isEnglish,
                    );
                  }
                },
                itemBuilder: (context) => [
                  PopupMenuItem<String>(
                    value: 'edit',
                    child: Row(
                      children: [
                        Icon(
                          Icons.edit_rounded,
                          size: 20,
                          color: colorScheme.primary,
                        ),
                        const SizedBox(width: 10),
                        Text(isEnglish ? 'Edit' : '編集'),
                      ],
                    ),
                  ),
                  PopupMenuItem<String>(
                    value: 'duplicate',
                    child: Row(
                      children: [
                        Icon(
                          Icons.copy_rounded,
                          size: 20,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            isEnglish ? 'Duplicate as new' : '複製して新規作成',
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuItem<String>(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(
                          Icons.delete_outline_rounded,
                          size: 20,
                          color: colorScheme.error,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          isEnglish ? 'Delete' : '削除',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colorScheme.error,
                          ),
                        ),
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

  void _duplicateSavedSetting(
    BuildContext context,
    SavedSetting setting,
    bool isEnglish,
  ) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CarSettingPage(
          originalCar: setting.car,
          savedSettings: _deepCopySettingsMap(setting.settings),
          settingName:
              isEnglish ? '${setting.name} (Copy)' : '${setting.name} (コピー)',
          savedSettingId: null,
        ),
      ),
    );
  }

  Map<String, dynamic> _deepCopySettingsMap(Map<String, dynamic> source) {
    return <String, dynamic>{
      for (final entry in source.entries)
        entry.key: _deepCopySettingValue(entry.value),
    };
  }

  dynamic _deepCopySettingValue(dynamic value) {
    if (value is Map<String, dynamic>) {
      return _deepCopySettingsMap(value);
    }
    if (value is Map) {
      return <dynamic, dynamic>{
        for (final entry in value.entries)
          entry.key: _deepCopySettingValue(entry.value),
      };
    }
    if (value is List) {
      return value.map(_deepCopySettingValue).toList();
    }
    if (value is Set) {
      return value.map(_deepCopySettingValue).toSet();
    }
    return value;
  }

  Future<void> _confirmDeleteSetting(
    BuildContext context,
    SettingsProvider settingsProvider,
    SavedSetting setting,
    bool isEnglish,
  ) async {
    if (_settingDeletesInFlight.contains(setting.id)) return;
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final colorScheme = Theme.of(dialogContext).colorScheme;
        return AlertDialog(
          title: Text(isEnglish ? 'Delete setting?' : '設定を削除しますか？'),
          content: Text(
            isEnglish
                ? 'Delete "${setting.name}"? This action cannot be undone.'
                : '「${setting.name}」を削除しますか？この操作は元に戻せません。',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(isEnglish ? 'Cancel' : 'キャンセル'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: colorScheme.error,
                foregroundColor: colorScheme.onError,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(isEnglish ? 'Delete' : '削除する'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) return;
    if (!_settingDeletesInFlight.add(setting.id)) return;
    try {
      final result = await settingsProvider.deleteSetting(setting.id);
      if (!context.mounted ||
          !handleSettingsOperationResult(
            context,
            result,
            isEnglish: isEnglish,
          )) {
        return;
      }
      final deleted = switch (result) {
        SettingsOperationSuccess<bool>(:final value) => value ?? false,
        SettingsOperationFailure<bool>() => false,
      };
      if (!deleted) return;

      messenger.showSnackBar(
        SnackBar(
          content: Text(isEnglish ? 'Setting deleted.' : '設定を削除しました。'),
        ),
      );
    } finally {
      _settingDeletesInFlight.remove(setting.id);
    }
  }

  Widget _buildRunLogItem(
    BuildContext context,
    RunLog runLog,
    SettingsProvider settingsProvider,
    bool isEnglish,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final feelLabels = runLog.feelTagIds
        .map((id) => runFeelTagLabel(id, isEnglish))
        .join(', ');
    final conditionText = formatRunConditions(runLog, isEnglish);
    final linkedSetting = _findLinkedSetting(settingsProvider, runLog);
    final linkedSettingName =
        runLog.resultSettingName ?? runLog.baseSettingName;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: colorScheme.primaryContainer,
                  child: Icon(
                    Icons.timer_rounded,
                    color: colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${formatBestLapMillis(runLog.bestLapMillis)} sec',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${runLog.car.name} / ${_formatDate(runLog.runAt, isEnglish)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      if (conditionText.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          conditionText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  tooltip: isEnglish ? 'Delete run log' : '走行ログを削除',
                  icon: const Icon(Icons.delete_outline_rounded),
                  onPressed: () => _confirmDeleteRunLog(
                    context,
                    settingsProvider,
                    runLog,
                    isEnglish,
                  ),
                ),
              ],
            ),
            if (feelLabels.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                feelLabels,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            if (runLog.memo.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                runLog.memo,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium,
              ),
            ],
            if (linkedSettingName != null ||
                runLog.changes.isNotEmpty ||
                runLog.telemetryAttachment != null) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (linkedSettingName != null)
                    linkedSetting == null
                        ? Chip(
                            avatar: const Icon(Icons.tune_rounded, size: 18),
                            label: Text(linkedSettingName),
                          )
                        : ActionChip(
                            avatar:
                                const Icon(Icons.open_in_new_rounded, size: 18),
                            label: Text(linkedSettingName),
                            onPressed: () =>
                                _openSavedSetting(context, linkedSetting),
                          ),
                  if (runLog.changes.isNotEmpty)
                    Chip(
                      avatar: const Icon(Icons.edit_rounded, size: 18),
                      label: Text(
                        isEnglish
                            ? '${runLog.changes.length} changes'
                            : '${runLog.changes.length}件の変更',
                      ),
                    ),
                  if (runLog.telemetryAttachment case final attachment?)
                    ActionChip(
                      avatar: Icon(
                        _telemetryIcon(attachment.syncState),
                        size: 18,
                      ),
                      label: Text(
                        _telemetryLabel(attachment.syncState, isEnglish),
                      ),
                      onPressed: () => _openTelemetry(context, runLog),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  SavedSetting? _findLinkedSetting(
    SettingsProvider settingsProvider,
    RunLog runLog,
  ) {
    final settingIds = [
      runLog.resultSettingId,
      runLog.baseSettingId,
    ].whereType<String>();

    for (final settingId in settingIds) {
      for (final setting in settingsProvider.savedSettings) {
        if (setting.id == settingId) {
          return setting;
        }
      }
    }
    return null;
  }

  void _openSavedSetting(BuildContext context, SavedSetting setting) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CarSettingPage(
          originalCar: setting.car,
          savedSettings: setting.settings,
          settingName: setting.name,
          savedSettingId: setting.id,
        ),
      ),
    );
  }

  void _openTelemetry(BuildContext context, RunLog runLog) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => TelemetryAnalysisPage(runLog: runLog),
      ),
    );
  }

  IconData _telemetryIcon(TelemetrySyncState state) => switch (state) {
        TelemetrySyncState.local => Icons.smartphone_rounded,
        TelemetrySyncState.pendingUpload => Icons.cloud_upload_outlined,
        TelemetrySyncState.synced => Icons.cloud_done_outlined,
        TelemetrySyncState.failed => Icons.sync_problem_outlined,
        TelemetrySyncState.unavailable => Icons.cloud_off_outlined,
      };

  String _telemetryLabel(TelemetrySyncState state, bool isEnglish) =>
      switch (state) {
        TelemetrySyncState.local =>
          isEnglish ? 'Telemetry: local' : 'テレメトリー: ローカル',
        TelemetrySyncState.pendingUpload =>
          isEnglish ? 'Telemetry: pending' : 'テレメトリー: 同期保留',
        TelemetrySyncState.synced =>
          isEnglish ? 'Telemetry: synced' : 'テレメトリー: 同期済み',
        TelemetrySyncState.failed =>
          isEnglish ? 'Telemetry: retry' : 'テレメトリー: 再試行',
        TelemetrySyncState.unavailable =>
          isEnglish ? 'Telemetry: reattach' : 'テレメトリー: 再添付必要',
      };

  Future<void> _confirmDeleteRunLog(
    BuildContext context,
    SettingsProvider settingsProvider,
    RunLog runLog,
    bool isEnglish,
  ) async {
    if (_runLogDeletesInFlight.contains(runLog.id)) return;
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(isEnglish ? 'Delete run log?' : '走行ログを削除しますか？'),
        content: Text(
          isEnglish
              ? 'This removes only the run log. Linked saved setups remain.'
              : '削除されるのは走行ログのみです。紐づく保存セットは残ります。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(isEnglish ? 'Cancel' : 'キャンセル'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(isEnglish ? 'Delete' : '削除'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) {
      return;
    }

    if (!_runLogDeletesInFlight.add(runLog.id)) return;
    try {
      final result = await settingsProvider.deleteRunLog(runLog.id);
      if (!context.mounted ||
          !handleSettingsOperationResult(
            context,
            result,
            isEnglish: isEnglish,
          )) {
        return;
      }
      final deleted = switch (result) {
        SettingsOperationSuccess<bool>(:final value) => value ?? false,
        SettingsOperationFailure<bool>() => false,
      };
      if (!deleted) return;

      final attachment = runLog.telemetryAttachment;
      if (attachment != null) {
        final repository = HiveTelemetryRepository.instance;
        try {
          await repository.deleteSession(attachment.sessionId);
          await repository.saveJob(
            TelemetrySyncJob(
              sessionId: attachment.sessionId,
              runLogId: runLog.id,
              operation: 'delete',
              ownerUid: attachment.ownerUid,
              createdAt: DateTime.now(),
            ),
          );
        } catch (_) {
          await repository.saveJob(
            TelemetrySyncJob(
              sessionId: attachment.sessionId,
              runLogId: runLog.id,
              operation: 'delete',
              ownerUid: attachment.ownerUid,
              createdAt: DateTime.now(),
              lastError: 'Local cleanup failed',
            ),
          );
        }
      }

      messenger.showSnackBar(
        SnackBar(
          content: Text(isEnglish ? 'Run log deleted.' : '走行ログを削除しました。'),
        ),
      );
    } finally {
      _runLogDeletesInFlight.remove(runLog.id);
    }
  }

  String _formatDate(DateTime dateTime, bool isEnglish) {
    if (isEnglish) {
      const months = [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec'
      ];
      final month = months[dateTime.month - 1];
      final day = dateTime.day.toString();
      final year = dateTime.year.toString();
      final hour = dateTime.hour > 12
          ? (dateTime.hour - 12).toString()
          : (dateTime.hour == 0 ? '12' : dateTime.hour.toString());
      final minute = dateTime.minute.toString().padLeft(2, '0');
      final period = dateTime.hour >= 12 ? 'PM' : 'AM';
      return '$month $day, $year $hour:$minute $period';
    }

    return '${dateTime.year}/${dateTime.month}/${dateTime.day} ${dateTime.hour}:${dateTime.minute.toString().padLeft(2, '0')}';
  }
}
