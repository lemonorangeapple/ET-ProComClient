import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/app_mode.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import 'motion.dart';

class LogsPage extends StatefulWidget {
  const LogsPage({super.key, required this.controller});

  final AppController controller;

  @override
  State<LogsPage> createState() => _LogsPageState();
}

class _LogsPageState extends State<LogsPage> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  LogLevel? _levelFilter;
  bool _autoScroll = true;
  int _lastSeenCount = 0;

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final query = _searchController.text.trim().toLowerCase();
        final allLogs = widget.controller.logs;
        final filtered = allLogs
            .where((entry) {
              if (_levelFilter != null && entry.level != _levelFilter) {
                return false;
              }
              if (query.isEmpty) return true;
              return entry.message.toLowerCase().contains(query) ||
                  entry.source.toLowerCase().contains(query);
            })
            .toList(growable: false);

        if (_autoScroll && allLogs.length != _lastSeenCount) {
          _lastSeenCount = allLogs.length;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (_scrollController.hasClients) {
              _scrollController.jumpTo(
                _scrollController.position.maxScrollExtent,
              );
            }
          });
        }

        final scheme = Theme.of(context).colorScheme;
        final tonalIconStyle = IconButton.styleFrom(
          backgroundColor: scheme.surfaceContainerHigh,
          foregroundColor: scheme.onSurfaceVariant,
          minimumSize: const Size(36, 36),
          fixedSize: const Size(36, 36),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          padding: EdgeInsets.zero,
        );

        return Scaffold(
          appBar: AppBar(
            title: const Text(
              '运行日志',
              style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700),
            ),
            actions: <Widget>[
              IconButton.filledTonal(
                tooltip: _autoScroll ? '自动滚动：开' : '自动滚动：关',
                style: tonalIconStyle,
                onPressed: () {
                  setState(() => _autoScroll = !_autoScroll);
                },
                icon: AnimatedSwitcher(
                  duration: AppMotion.fast,
                  switchInCurve: AppMotion.emphasizedDecelerate,
                  switchOutCurve: AppMotion.emphasizedAccelerate,
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: ScaleTransition(
                      scale: Tween<double>(
                        begin: 0.72,
                        end: 1.0,
                      ).animate(animation),
                      child: child,
                    ),
                  ),
                  child: Icon(
                    _autoScroll
                        ? Icons.vertical_align_bottom_rounded
                        : Icons.pause_circle_outline_rounded,
                    key: ValueKey<bool>(_autoScroll),
                    size: 19,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              IconButton.filledTonal(
                tooltip: '复制全部日志',
                style: tonalIconStyle,
                onPressed: filtered.isEmpty
                    ? null
                    : () async {
                        final text = filtered
                            .map((e) => e.formatLine())
                            .join('\n');
                        await Clipboard.setData(ClipboardData(text: text));
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('已复制日志到剪贴板')),
                          );
                        }
                      },
                icon: const Icon(Icons.copy_all_rounded, size: 19),
              ),
              const SizedBox(width: 6),
              IconButton.filledTonal(
                tooltip: '清空日志',
                style: tonalIconStyle,
                onPressed: allLogs.isEmpty
                    ? null
                    : () => widget.controller.clearLogs(),
                icon: const Icon(Icons.delete_outline_rounded, size: 19),
              ),
              const SizedBox(width: 12),
            ],
          ),
          body: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: '搜索关键词或模块名...',
                          filled: true,
                          fillColor: scheme.surfaceContainerHigh,
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            size: 18,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(999),
                            borderSide: BorderSide.none,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(999),
                            borderSide: BorderSide.none,
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(999),
                            borderSide: BorderSide(
                              color: scheme.primary,
                              width: 1.5,
                            ),
                          ),
                          suffixIcon: _searchController.text.isEmpty
                              ? null
                              : IconButton(
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() {});
                                  },
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    size: 16,
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    _LevelChip(
                      label: '全部 (${allLogs.length})',
                      selected: _levelFilter == null,
                      onTap: () => setState(() => _levelFilter = null),
                    ),
                    _LevelChip(
                      label: 'INFO',
                      selected: _levelFilter == LogLevel.info,
                      onTap: () => setState(() => _levelFilter = LogLevel.info),
                    ),
                    _LevelChip(
                      label: 'WARN',
                      selected: _levelFilter == LogLevel.warn,
                      onTap: () => setState(() => _levelFilter = LogLevel.warn),
                    ),
                    _LevelChip(
                      label: 'ERROR',
                      selected: _levelFilter == LogLevel.error,
                      onTap: () =>
                          setState(() => _levelFilter = LogLevel.error),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: Card(
                    child: AnimatedSwitcher(
                      duration: AppMotion.fast,
                      switchInCurve: AppMotion.emphasizedDecelerate,
                      switchOutCurve: AppMotion.emphasizedAccelerate,
                      child: filtered.isEmpty
                          ? Center(
                              key: const ValueKey<String>('empty'),
                              child: Text(
                                '暂无日志记录',
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(color: scheme.onSurfaceVariant),
                              ),
                            )
                          : SelectionArea(
                              key: const ValueKey<String>('list'),
                              child: ListView.builder(
                                controller: _scrollController,
                                padding: const EdgeInsets.all(14),
                                itemCount: filtered.length,
                                itemBuilder: (context, index) {
                                  final entry = filtered[index];
                                  final levelColor = switch (entry.level) {
                                    LogLevel.error => scheme.error,
                                    LogLevel.warn => AppColors.warning,
                                    LogLevel.info => AppColors.communityAccent,
                                    LogLevel.debug => scheme.outline,
                                  };
                                  return Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 2,
                                    ),
                                    child: Text.rich(
                                      TextSpan(
                                        style: const TextStyle(
                                          fontFamily: AppTheme.monoFontFamily,
                                          fontFamilyFallback:
                                              AppTheme.monoFontFallback,
                                          fontSize: 11.5,
                                          height: 1.38,
                                        ),
                                        children: <InlineSpan>[
                                          TextSpan(
                                            text: '[${entry.level.label}] ',
                                            style: TextStyle(
                                              color: levelColor,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          TextSpan(
                                            text: entry
                                                .formatLine()
                                                .replaceFirst(
                                                  '[${entry.level.label}]',
                                                  '',
                                                ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _LevelChip extends StatelessWidget {
  const _LevelChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontFamily: 'Microsoft YaHei',
          fontFamilyFallback: AppTheme.fontFallback,
          fontSize: 11.5,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
      selected: selected,
      showCheckmark: false,
      shape: const StadiumBorder(),
      side: BorderSide.none,
      backgroundColor: scheme.surfaceContainerHigh,
      selectedColor: scheme.secondaryContainer,
      onSelected: (_) => onTap(),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }
}
