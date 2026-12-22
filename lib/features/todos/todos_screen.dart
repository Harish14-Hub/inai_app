import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/api_client.dart';
import '../../core/endpoints.dart';
import '../../core/file_export.dart';
import '../../theme/app_theme.dart';
import '../../widgets/premium_widgets.dart';

Map<String, dynamic> _map(dynamic v) =>
    v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
String _key(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

/// Daily To-Do: calendar on top, selected date's tasks below.
/// Free for all plans. Checklist items tick / edit / star individually.
class TodosScreen extends StatefulWidget {
  const TodosScreen({super.key});

  @override
  State<TodosScreen> createState() => _TodosScreenState();
}

class _TodosScreenState extends State<TodosScreen> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _selected = DateTime.now();
  Map<String, Map<String, dynamic>> _calendar = {};
  List<Map<String, dynamic>> _tasks = [];
  List<Map<String, dynamic>> _members = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadAll();
    _loadTeam();
  }

  Future<void> _loadTeam() async {
    try {
      final data = await ApiClient.instance.get(Endpoints.todosTeam);
      final members = _map(data)['members'];
      if (members is List && mounted) {
        setState(() => _members = members.whereType<Map>().map(_map).toList());
      }
    } catch (_) {}
  }

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await Future.wait([_loadCalendar(), _loadTasks()]);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadCalendar() async {
    final data = await ApiClient.instance.get(
      Endpoints.todosCalendar,
      query: {'month': DateFormat('yyyy-MM').format(_month)},
    );
    final days = _map(data)['days'];
    _calendar = {
      if (days is List)
        for (final d in days.whereType<Map>())
          d['date'].toString(): _map(d),
    };
  }

  Future<void> _loadTasks() async {
    final data = await ApiClient.instance
        .get(Endpoints.todos, query: {'date': _key(_selected)});
    final tasks = _map(data)['tasks'];
    _tasks =
        tasks is List ? tasks.whereType<Map>().map(_map).toList() : [];
  }

  Future<void> _refresh() async {
    try {
      await Future.wait([_loadCalendar(), _loadTasks()]);
      if (mounted) setState(() {});
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    }
  }

  void _selectDay(DateTime day) {
    setState(() => _selected = day);
    _refresh();
  }

  void _changeMonth(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta);
      _selected = DateTime(_month.year, _month.month, 1);
    });
    _loadAll();
  }

  Future<void> _pickMonthYear() async {
    final now = DateTime.now();
    var month = _month.month;
    var year = _month.year;
    final picked = await showModalBottomSheet<DateTime>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) => Container(
          margin: const EdgeInsets.all(14),
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 22),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(32),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Month',
                  style:
                      TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: InaaiDropdown<int>(
                      label: 'Month',
                      value: month,
                      options: [
                        for (var m = 1; m <= 12; m++)
                          (m, DateFormat('MMMM').format(DateTime(2024, m))),
                      ],
                      onChanged: (v) => setSheet(() => month = v),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: InaaiDropdown<int>(
                      label: 'Year',
                      value: year,
                      options: [
                        for (var y = now.year - 20; y <= now.year + 20; y++)
                          (y, '$y'),
                      ],
                      onChanged: (v) => setSheet(() => year = v),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              PremiumButton(
                label: 'Go',
                yellow: true,
                onPressed: () =>
                    Navigator.pop(sheetContext, DateTime(year, month)),
              ),
            ],
          ),
        ),
      ),
    );
    if (picked != null) {
      setState(() {
        _month = picked;
        _selected = DateTime(picked.year, picked.month, 1);
      });
      _loadAll();
    }
  }

  // ── Mutations (occurrenceDate handles repeating tasks) ─────────────────
  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
      await _refresh();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    } catch (_) {
      if (mounted) showSnack(context, 'Something went wrong. Try again.');
    }
  }

  Future<void> _toggleItem(
          Map<String, dynamic> task, Map<String, dynamic> item) =>
      _run(() async {
        await ApiClient.instance.patch(
          Endpoints.todoItem(task['id'], item['id']),
          {
            'isDone': item['isDone'] != true,
            'occurrenceDate': _key(_selected),
          },
        );
      });

  Future<void> _starItem(
          Map<String, dynamic> task, Map<String, dynamic> item) =>
      _run(() async {
        await ApiClient.instance.patch(
          Endpoints.todoItem(task['id'], item['id']),
          {
            'isImportant': item['isImportant'] != true,
            'occurrenceDate': _key(_selected),
          },
        );
      });

  Future<String?> _textSheet(String title, String label,
      {String initial = '', String action = 'Save'}) {
    final controller = TextEditingController(text: initial);
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Container(
        margin: const EdgeInsets.all(14),
        padding: EdgeInsets.fromLTRB(
            22, 22, 22, 22 + MediaQuery.of(sheetContext).viewInsets.bottom),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(32),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: const TextStyle(
                    fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: label),
              onSubmitted: (v) => Navigator.pop(sheetContext, v.trim()),
            ),
            const SizedBox(height: 18),
            PremiumButton(
              label: action,
              yellow: true,
              onPressed: () =>
                  Navigator.pop(sheetContext, controller.text.trim()),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addItem(Map<String, dynamic> task) async {
    final title = await _textSheet('Add item', 'Item', action: 'Add item');
    if (title == null || title.isEmpty) return;
    await _run(() async {
      await ApiClient.instance.post(Endpoints.todoItems(task['id']), {
        'title': title,
        'occurrenceDate': _key(_selected),
      });
    });
  }

  Future<void> _editItem(
      Map<String, dynamic> task, Map<String, dynamic> item) async {
    final title = await _textSheet('Edit item', 'Item',
        initial: item['title']?.toString() ?? '');
    if (title == null || title.isEmpty) return;
    await _run(() async {
      await ApiClient.instance.patch(
        Endpoints.todoItem(task['id'], item['id']),
        {'title': title, 'occurrenceDate': _key(_selected)},
      );
    });
  }

  Future<void> _deleteItem(
          Map<String, dynamic> task, Map<String, dynamic> item) =>
      _run(() async {
        await ApiClient.instance.delete(
          Endpoints.todoItem(task['id'], item['id']),
          query: {'occurrenceDate': _key(_selected)},
        );
      });

  Future<void> _addTask() async {
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _TaskSheet(
        dateLabel: DateFormat('EEE, d MMM yyyy').format(_selected),
        members: _members,
      ),
    );
    if (result == null) return;
    await _run(() async {
      await ApiClient.instance.post(Endpoints.todos, {
        ...result,
        'date': _key(_selected),
      });
    });
  }

  Future<void> _editTask(Map<String, dynamic> task) async {
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _TaskSheet(
        dateLabel: DateFormat('EEE, d MMM yyyy').format(_selected),
        members: _members,
        initial: task,
      ),
    );
    if (result == null) return;
    await _run(() async {
      await ApiClient.instance.patch(Endpoints.todo(task['id']), {
        ...result,
        'occurrenceDate': _key(_selected),
      });
    });
  }

  Future<void> _deleteTask(Map<String, dynamic> task) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Delete task?'),
        content: Text(task['title']?.toString() ?? ''),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Keep')),
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Delete',
                  style: TextStyle(color: AppColors.red))),
        ],
      ),
    );
    if (ok != true) return;
    await _run(() async {
      await ApiClient.instance.delete(
        Endpoints.todo(task['id']),
        query: {'occurrenceDate': _key(_selected)},
      );
    });
  }

  // ── Export ────────────────────────────────────────────────────────────
  Future<void> _exportSheet() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Container(
        margin: const EdgeInsets.all(14),
        padding: const EdgeInsets.fromLTRB(10, 18, 10, 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: Text('Export To-Do',
                  style:
                      TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            ),
            for (final (value, label, icon) in [
              ('weekPdf', 'Week PDF', Icons.picture_as_pdf_rounded),
              ('weekCsv', 'Week CSV', Icons.table_chart_rounded),
              ('monthPdf', 'Month PDF', Icons.picture_as_pdf_rounded),
              ('monthCsv', 'Month CSV', Icons.table_chart_rounded),
              ('datePdf', 'By date PDF', Icons.date_range_rounded),
              ('dateCsv', 'By date CSV', Icons.date_range_rounded),
            ])
              ListTile(
                leading: Icon(icon),
                title: Text(label,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                onTap: () => Navigator.pop(sheetContext, value),
              ),
          ],
        ),
      ),
    );
    if (choice == null) return;
    DateTime from;
    DateTime to;
    if (choice.startsWith('week')) {
      from = _selected.subtract(Duration(days: _selected.weekday - 1));
      to = from.add(const Duration(days: 6));
    } else if (choice.startsWith('month')) {
      from = DateTime(_month.year, _month.month, 1);
      to = DateTime(_month.year, _month.month + 1, 0);
    } else {
      final range = await showDateRangePicker(
        context: context,
        firstDate: DateTime.now().subtract(const Duration(days: 730)),
        lastDate: DateTime.now().add(const Duration(days: 730)),
        initialDateRange:
            DateTimeRange(start: _selected, end: _selected),
      );
      if (range == null) return;
      from = range.start;
      to = range.end;
    }
    final pdf = choice.endsWith('Pdf');
    try {
      await downloadAndShare(
        pdf ? Endpoints.todosExportPdf : Endpoints.todosExportCsv,
        query: {'from': _key(from), 'to': _key(to)},
        filename:
            'inaai-todos-${_key(from)}-to-${_key(to)}.${pdf ? 'pdf' : 'csv'}',
        mimeType: pdf ? 'application/pdf' : 'text/csv',
      );
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    } catch (_) {
      if (mounted) showSnack(context, 'Export failed. Try again.');
    }
  }

  // ── UI ────────────────────────────────────────────────────────────────
  Widget _calendarCard() {
    final first = DateTime(_month.year, _month.month, 1);
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    final lead = first.weekday - 1; // Monday first
    final today = DateTime.now();
    return PremiumCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () => _changeMonth(-1),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Expanded(
                child: GestureDetector(
                  onTap: _pickMonthYear,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(DateFormat('MMMM yyyy').format(_month),
                          style: const TextStyle(
                              fontSize: 17, fontWeight: FontWeight.w800)),
                      const Icon(Icons.keyboard_arrow_down_rounded, size: 20),
                    ],
                  ),
                ),
              ),
              IconButton(
                onPressed: () => _changeMonth(1),
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final day in ['Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su'])
                Expanded(
                  child: Text(day,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.grey)),
                ),
            ],
          ),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 4,
              crossAxisSpacing: 4,
            ),
            itemCount: lead + daysInMonth,
            itemBuilder: (context, index) {
              if (index < lead) return const SizedBox.shrink();
              final day = DateTime(
                  _month.year, _month.month, index - lead + 1);
              final info = _calendar[_key(day)];
              final total = (info?['total'] as num?)?.toInt() ?? 0;
              final done = (info?['done'] as num?)?.toInt() ?? 0;
              final isSelected = _key(day) == _key(_selected);
              final isToday = _key(day) == _key(today);
              return GestureDetector(
                onTap: () => _selectDay(day),
                child: Container(
                  decoration: BoxDecoration(
                    color: isSelected ? AppColors.black : Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                    border: isToday && !isSelected
                        ? Border.all(color: AppColors.yellow, width: 1.6)
                        : null,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('${day.day}',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color:
                                isSelected ? AppColors.yellow : AppColors.ink,
                          )),
                      if (total > 0)
                        Text('$done/$total',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              color: isSelected
                                  ? Colors.white70
                                  : AppColors.grey,
                            )),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _taskCard(Map<String, dynamic> task) {
    final items = (task['items'] as List? ?? const [])
        .whereType<Map>()
        .map(_map)
        .toList();
    final done = task['status'] == 'DONE';
    final assigned = _map(task['assignedTo'])['name']?.toString();
    return PremiumCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  task['title']?.toString() ?? 'Task',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    decoration: done ? TextDecoration.lineThrough : null,
                  ),
                ),
              ),
              StatusDotBadge(status: task['status']?.toString() ?? 'PENDING'),
              IconButton(
                icon: const Icon(Icons.more_vert_rounded, size: 20),
                onPressed: () async {
                  final value = await showModalBottomSheet<String>(
                    context: context,
                    backgroundColor: Colors.transparent,
                    builder: (sheetContext) => Container(
                      margin: const EdgeInsets.all(14),
                      padding: const EdgeInsets.fromLTRB(10, 18, 10, 14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(28),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ListTile(
                            leading: const Icon(Icons.edit_rounded),
                            title: const Text('Edit task'),
                            onTap: () => Navigator.pop(sheetContext, 'edit'),
                          ),
                          ListTile(
                            leading: const Icon(Icons.delete_outline_rounded,
                                color: Colors.red),
                            title: const Text('Delete task',
                                style: TextStyle(color: Colors.red)),
                            onTap: () =>
                                Navigator.pop(sheetContext, 'delete'),
                          ),
                        ],
                      ),
                    ),
                  );
                  if (!mounted || value == null) return;
                  if (value == 'edit') _editTask(task);
                  if (value == 'delete') _deleteTask(task);
                },
              ),
            ],
          ),
          Text(
            [
              if ((task['category']?.toString() ?? '').isNotEmpty)
                task['category'].toString(),
              (task['priority']?.toString() ?? 'MEDIUM').toLowerCase(),
              if (task['repeat'] != null && task['repeat'] != 'NONE')
                'repeats ${task['repeat'].toString().toLowerCase()}',
              if (assigned != null) assigned,
              '${task['itemsDone'] ?? 0}/${task['itemsTotal'] ?? items.length} items',
            ].join(' · '),
            style: const TextStyle(color: AppColors.grey, fontSize: 12),
          ),
          if (items.isNotEmpty) const SizedBox(height: 10),
          for (var i = 0; i < items.length; i++) ...[
            _itemRow(task, items[i], i + 1),
            if (i < items.length - 1)
              const Divider(height: 14, color: AppColors.line),
          ],
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () => _addItem(task),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Add item',
                style: TextStyle(fontWeight: FontWeight.w800)),
            style: TextButton.styleFrom(foregroundColor: AppColors.black),
          ),
        ],
      ),
    );
  }

  Widget _itemRow(
      Map<String, dynamic> task, Map<String, dynamic> item, int number) {
    final isDone = item['isDone'] == true;
    final important = item['isImportant'] == true;
    final completedBy = _map(item['completedBy'])['name']?.toString();
    final completedAt =
        DateTime.tryParse(item['completedAt']?.toString() ?? '');
    return Container(
      padding: important
          ? const EdgeInsets.symmetric(horizontal: 8, vertical: 4)
          : EdgeInsets.zero,
      decoration: important
          ? BoxDecoration(
              color: AppColors.yellow.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(12),
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 34,
                height: 34,
                child: Checkbox(
                  value: isDone,
                  activeColor: AppColors.black,
                  checkColor: AppColors.yellow,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                  onChanged: (_) => _toggleItem(task, item),
                ),
              ),
              Text('$number.',
                  style: const TextStyle(
                      color: AppColors.grey, fontWeight: FontWeight.w700)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  item['title']?.toString() ?? '',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    decoration: isDone ? TextDecoration.lineThrough : null,
                    color: isDone ? AppColors.grey : AppColors.ink,
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () => _starItem(task, item),
                icon: Icon(
                  important
                      ? Icons.star_rounded
                      : Icons.star_border_rounded,
                  color: important ? AppColors.amber : AppColors.grey,
                  size: 21,
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () => _editItem(task, item),
                icon: const Icon(Icons.edit_outlined, size: 19),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () => _deleteItem(task, item),
                icon: const Icon(Icons.delete_outline_rounded,
                    size: 19, color: AppColors.red),
              ),
            ],
          ),
          if (isDone && (completedBy != null || completedAt != null))
            Padding(
              padding: const EdgeInsets.only(left: 44),
              child: Text(
                'Done${completedAt != null ? ' ${DateFormat('d MMM, h:mm a').format(completedAt.toLocal())}' : ''}${completedBy != null ? ' · $completedBy' : ''}',
                style:
                    const TextStyle(fontSize: 11, color: AppColors.grey),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addTask,
        backgroundColor: AppColors.yellow,
        foregroundColor: AppColors.black,
        icon: const Icon(Icons.add_rounded),
        label:
            const Text('Add task', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadAll,
          color: AppColors.black,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 110),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('Daily To-Do',
                        style: Theme.of(context).textTheme.headlineMedium),
                  ),
                  OutlinedButton.icon(
                    onPressed: _exportSheet,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.black,
                      side: const BorderSide(color: AppColors.line),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24)),
                    ),
                    icon: const Icon(Icons.ios_share_rounded, size: 18),
                    label: const Text('Export',
                        style: TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _calendarCard(),
              const SizedBox(height: 20),
              Text(
                DateFormat('EEEE, d MMM').format(_selected),
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              if (_loading)
                const Column(
                  children: [
                    ShimmerBox(height: 130),
                    SizedBox(height: 12),
                    ShimmerBox(height: 130),
                  ],
                )
              else if (_error != null)
                EmptyState(
                  icon: Icons.cloud_off_rounded,
                  title: "Can't load To-Do",
                  message: _error!,
                  actionLabel: 'Retry',
                  onAction: _loadAll,
                )
              else if (_tasks.isEmpty)
                EmptyState(
                  icon: Icons.checklist_rounded,
                  title: 'No tasks',
                  message: 'Add a task for this date.',
                  actionLabel: 'Add task',
                  onAction: _addTask,
                )
              else
                Column(
                  children: [
                    for (final task in _tasks) ...[
                      _taskCard(task),
                      const SizedBox(height: 12),
                    ],
                  ].staggered(),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Add / edit task sheet. Save creates a TASK for the selected date.
class _TaskSheet extends StatefulWidget {
  const _TaskSheet({
    required this.dateLabel,
    required this.members,
    this.initial,
  });

  final String dateLabel;
  final List<Map<String, dynamic>> members;
  final Map<String, dynamic>? initial;

  @override
  State<_TaskSheet> createState() => _TaskSheetState();
}

class _TaskSheetState extends State<_TaskSheet> {
  late final TextEditingController _title;
  late final TextEditingController _category;
  late final TextEditingController _firstItem;
  String _priority = 'MEDIUM';
  String _repeat = 'NONE';
  int? _assignedToId;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _title = TextEditingController(text: initial?['title']?.toString() ?? '');
    _category =
        TextEditingController(text: initial?['category']?.toString() ?? '');
    _firstItem = TextEditingController();
    _priority = initial?['priority']?.toString() ?? 'MEDIUM';
    _repeat = initial?['repeat']?.toString() ?? 'NONE';
    _assignedToId = (initial?['assignedToId'] as num?)?.toInt();
  }

  @override
  void dispose() {
    _title.dispose();
    _category.dispose();
    _firstItem.dispose();
    super.dispose();
  }

  void _save() {
    if (_title.text.trim().isEmpty) {
      showSnack(context, 'Enter a task title.');
      return;
    }
    Navigator.pop(context, <String, dynamic>{
      'title': _title.text.trim(),
      if (_category.text.trim().isNotEmpty)
        'category': _category.text.trim(),
      'priority': _priority,
      'repeat': _repeat,
      'assignedToId': _assignedToId,
      if (widget.initial == null && _firstItem.text.trim().isNotEmpty)
        'items': [
          {'title': _firstItem.text.trim()},
        ],
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(14),
      padding: EdgeInsets.fromLTRB(
          22, 22, 22, 22 + MediaQuery.of(context).viewInsets.bottom),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(32),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.initial == null ? 'Add task' : 'Edit task',
                style: const TextStyle(
                    fontSize: 22, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text('For ${widget.dateLabel}',
                style: const TextStyle(color: AppColors.grey)),
            const SizedBox(height: 18),
            TextField(
              controller: _title,
              autofocus: widget.initial == null,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Task title'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _category,
              textCapitalization: TextCapitalization.words,
              decoration:
                  const InputDecoration(labelText: 'Category (optional)'),
            ),
            if (widget.initial == null) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _firstItem,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                    labelText: 'First checklist item (optional)'),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: InaaiDropdown<String>(
                    label: 'Priority',
                    value: _priority,
                    options: const [
                      ('LOW', 'Low'),
                      ('MEDIUM', 'Medium'),
                      ('HIGH', 'High'),
                    ],
                    onChanged: (v) => setState(() => _priority = v),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: InaaiDropdown<String>(
                    label: 'Repeat',
                    value: _repeat,
                    options: const [
                      ('NONE', 'No repeat'),
                      ('DAILY', 'Daily'),
                      ('WEEKLY', 'Weekly'),
                      ('MONTHLY', 'Monthly'),
                    ],
                    onChanged: (v) => setState(() => _repeat = v),
                  ),
                ),
              ],
            ),
            if (widget.members.isNotEmpty) ...[
              const SizedBox(height: 12),
              InaaiDropdown<int?>(
                label: 'Assign to',
                value: _assignedToId,
                options: [
                  (null, 'Anyone'),
                  for (final member in widget.members)
                    (
                      (member['id'] as num?)?.toInt(),
                      member['name']?.toString() ?? 'Member',
                    ),
                ],
                onChanged: (v) => setState(() => _assignedToId = v),
              ),
            ],
            const SizedBox(height: 20),
            PremiumButton(
              label: widget.initial == null ? 'Save task' : 'Save changes',
              yellow: true,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}
