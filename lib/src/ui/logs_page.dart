import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/app_mode.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';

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

        return Scaffold(
          appBar: AppBar(
            title: const Text(
              '运行日志',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            actions: <Widget>[
              IconButton(
                tooltip: _autoScroll ? '自动滚动：开' : '自动滚动：关',
                onPressed: () {
                  setState(() => _autoScroll = !_autoScroll);
                },
                icon: Icon(
                  _autoScroll
                      ? Icons.vertical_align_bottom_rounded
                      : Icons.pause_circle_outline_rounded,
                  size: 20,
                ),
              ),
              IconButton(
                tooltip: '复制全部日志',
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
                icon: const Icon(Icons.copy_all_rounded, size: 20),
              ),
              IconButton(
                tooltip: '清空日志',
                onPressed: allLogs.isEmpty
                    ? null
                    : () => widget.controller.clearLogs(),
                icon: const Icon(Icons.delete_outline_rounded, size: 20),
              ),
              const SizedBox(width: 4),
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
                          prefixIcon: const Icon(Icons.search_rounded, size: 18),
                          suffixIcon: _searchController.text.isEmpty
                              ? null
                              : IconButton(
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() {});
                                  },
                                  icon: const Icon(Icons.close_rounded, size: 16),
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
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
                      onTap: () => setState(() => _levelFilter = LogLevel.error),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: Card(
                    child: filtered.isEmpty
                        ? Center(
                            child: Text(
                              '暂无日志记录',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          )
                        : SelectionArea(
                            child: ListView.builder(
                              controller: _scrollController,
                              padding: const EdgeInsets.all(10),
                              itemCount: filtered.length,
                              itemBuilder: (context, index) {
                                final entry = filtered[index];
                                final levelColor = switch (entry.level) {
                                  LogLevel.error => AppColors.error,
                                  LogLevel.warn => AppColors.warning,
                                  LogLevel.info => AppColors.communityAccent,
                                  LogLevel.debug => Theme.of(
                                    context,
                                  ).colorScheme.outline,
                                };
                                return Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 2,
                                  ),
                                  child: Text.rich(
                                    TextSpan(
                                      style: const TextStyle(
                                        fontFamily: 'Consolas',
                                        fontSize: 11.5,
                                        height: 1.35,
                                      ),
                                      children: <InlineSpan>[
                                        TextSpan(
                                          text: '[${entry.level.label}] ',
                                          style: TextStyle(
                                            color: levelColor,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        TextSpan(
                                          text: entry.formatLine().replaceFirst(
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
    return ChoiceChip(
      label: Text(label, style: const TextStyle(fontSize: 11.5)),
      selected: selected,
      onSelected: (_) => onTap(),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }
}
