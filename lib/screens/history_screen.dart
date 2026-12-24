import 'package:flutter/material.dart';
import '../models/search_history_entry.dart';
import '../services/history_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ad_banner.dart';

class HistoryScreen extends StatefulWidget {
  final HistoryService historyService;
  final bool showAds;
  final bool enableRealAds;

  const HistoryScreen({
    super.key,
    required this.historyService,
    this.showAds = false,
    this.enableRealAds = true,
  });

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<SearchHistoryEntry> _entries = [];
  bool _loading = true;
  bool _selectionMode = false;
  final Set<String> _selectedIds = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final items = await widget.historyService.loadHistory();
    if (!mounted) return;
    setState(() {
      _entries = items;
      _loading = false;
    });
  }

  void _toggleSelection(String id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
        if (_selectedIds.isEmpty) {
          _selectionMode = false;
        }
      } else {
        _selectedIds.add(id);
      }
    });
  }

  Future<void> _deleteSingle(SearchHistoryEntry entry) async {
    final updated = await widget.historyService.deleteEntry(entry.id);
    if (!mounted) return;
    setState(() {
      _entries = updated;
      _selectedIds.remove(entry.id);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Removed "${entry.localityName}" from history'),
        backgroundColor: AppColors.forestGreen,
      ),
    );
  }

  Future<void> _deleteSelected() async {
    if (_selectedIds.isEmpty) return;
    final count = _selectedIds.length;
    final updated = await widget.historyService.deleteEntries(_selectedIds);
    if (!mounted) return;
    setState(() {
      _entries = updated;
      _selectedIds.clear();
      _selectionMode = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Deleted $count ${count == 1 ? 'item' : 'items'}'),
        backgroundColor: AppColors.forestGreen,
      ),
    );
  }

  Future<void> _confirmClearAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear All History?'),
        content: const Text(
          'This will permanently remove all saved locations from this phone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.dangerRed,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Clear All'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await widget.historyService.clearAll();
      if (!mounted) return;
      setState(() {
        _entries = [];
        _selectedIds.clear();
        _selectionMode = false;
      });
    }
  }

  String _formatTimestamp(DateTime dt) {
    final local = dt.toLocal();
    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    final amPm = local.hour >= 12 ? 'PM' : 'AM';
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
      'Dec',
    ];
    return '${months[local.month - 1]} ${local.day}, ${local.year} • $hour:$minute $amPm';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _selectionMode
              ? '${_selectedIds.length} selected'
              : 'Search History',
        ),
        leading: _selectionMode
            ? IconButton(
                icon: const Icon(Icons.close),
                tooltip: 'Cancel selection',
                onPressed: () {
                  setState(() {
                    _selectionMode = false;
                    _selectedIds.clear();
                  });
                },
              )
            : null,
        actions: [
          if (_selectionMode)
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded),
              tooltip: 'Delete selected',
              onPressed: _selectedIds.isEmpty ? null : _deleteSelected,
            )
          else if (_entries.isNotEmpty) ...[
            IconButton(
              icon: const Icon(Icons.checklist_rounded),
              tooltip: 'Select multiple',
              onPressed: () {
                setState(() {
                  _selectionMode = true;
                });
              },
            ),
            IconButton(
              icon: const Icon(Icons.delete_sweep_rounded),
              tooltip: 'Clear all history',
              onPressed: _confirmClearAll,
            ),
          ],
        ],
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.emeraldGreen),
            )
          : _entries.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 84,
                          height: 84,
                          decoration: const BoxDecoration(
                            color: AppColors.mintTint,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.history_rounded,
                            size: 42,
                            color: AppColors.emeraldGreen,
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'No saved searches yet',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textDark,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Tap "Where Am I?" on the home screen to detect your location. Everything stays stored locally on your phone.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.textMuted,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: _entries.length +
                      (widget.showAds ? (_entries.length ~/ 4) : 0),
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    if (widget.showAds && (index + 1) % 5 == 0) {
                      return ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: AdBanner(
                          showAds: true,
                          enableRealAds: widget.enableRealAds,
                        ),
                      );
                    }
                    final entryIndex =
                        widget.showAds ? index - (index ~/ 5) : index;
                    final entry = _entries[entryIndex];
                    final isSelected = _selectedIds.contains(entry.id);

                    return Dismissible(
                      key: ValueKey(entry.id),
                      direction: _selectionMode
                          ? DismissDirection.none
                          : DismissDirection.endToStart,
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 20),
                        decoration: BoxDecoration(
                          color: AppColors.dangerRed,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Icon(
                          Icons.delete_rounded,
                          color: AppColors.white,
                        ),
                      ),
                      onDismissed: (_) => _deleteSingle(entry),
                      child: Card(
                        color: isSelected
                            ? AppColors.mintTint
                            : AppColors.white,
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          leading: _selectionMode
                              ? Checkbox(
                                  value: isSelected,
                                  activeColor: AppColors.emeraldGreen,
                                  onChanged: (_) => _toggleSelection(entry.id),
                                )
                              : Container(
                                  width: 44,
                                  height: 44,
                                  decoration: const BoxDecoration(
                                    color: AppColors.mintTint,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.location_on_rounded,
                                    color: AppColors.emeraldGreen,
                                  ),
                                ),
                          title: Text(
                            entry.localityName,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppColors.textDark,
                            ),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (entry.fullAddress.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  entry.fullAddress,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.textMuted,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 4),
                              Text(
                                '${_formatTimestamp(entry.timestamp)} • ${entry.places.length} places',
                                style: const TextStyle(
                                  color: AppColors.emeraldGreen,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          trailing: _selectionMode
                              ? null
                              : IconButton(
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    color: AppColors.textMuted,
                                  ),
                                  tooltip: 'Delete',
                                  onPressed: () => _deleteSingle(entry),
                                ),
                          onLongPress: () {
                            if (!_selectionMode) {
                              setState(() {
                                _selectionMode = true;
                                _selectedIds.add(entry.id);
                              });
                            }
                          },
                          onTap: () {
                            if (_selectionMode) {
                              _toggleSelection(entry.id);
                            } else {
                              Navigator.of(context).pop(entry);
                            }
                          },
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
