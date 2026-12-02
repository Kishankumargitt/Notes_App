import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:notes_app/database/notes_database.dart';
import 'package:notes_app/screens/notes_dialog.dart';

class NotesScreen extends StatefulWidget {
  const NotesScreen({super.key});

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen>
    with TickerProviderStateMixin {
  late final TabController _tabController;

  static final List<Color> _noteColors = [
    Colors.white,
    Colors.yellow[100]!,
    Colors.green[100]!,
    Colors.blue[100]!,
    Colors.purple[100]!,
    Colors.orange[100]!,
    Colors.red[100]!,
    Colors.teal[100]!,
    Colors.pink[100]!,
    Colors.cyan[100]!,
    Colors.lime[100]!,
    Colors.indigo[100]!,
    Colors.brown[100]!,
    Colors.grey[300]!,
  ];

  List<Map<String, dynamic>> notes = [];
  List<Map<String, dynamic>> checklistItems = [];
  int _selectedTabIndex = 0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this)
      ..addListener(_handleTabChange);
    fetchNotes();
    fetchChecklistItems();
  }

  @override
  void dispose() {
    _tabController
      ..removeListener(_handleTabChange)
      ..dispose();
    super.dispose();
  }

  void _handleTabChange() {
    if (_selectedTabIndex == _tabController.index) return;
    setState(() {
      _selectedTabIndex = _tabController.index;
    });
  }

  String _formatNoteDate(String? date) {
    if (date == null) return '';
    final parsedDate = DateTime.tryParse(date);
    return parsedDate == null
        ? date
        : DateFormat('dd/MM/yyyy').format(parsedDate);
  }

  Future<void> fetchNotes() async {
    final fetchedNotes = await getNotes();
    if (!mounted) return;
    setState(() {
      notes = fetchedNotes;
    });
  }

  Future<void> fetchChecklistItems() async {
    try {
      final groups = await getChecklistGroups();
      final fetchedGroups = <Map<String, dynamic>>[];
      for (final group in groups) {
        final items = await getChecklistItems(groupId: group['id'] as int);
        fetchedGroups.add({...group, 'items': items});
      }
      if (!mounted) return;
      setState(() {
        checklistItems = fetchedGroups;
      });
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unable to load checklist: $error')),
        );
      }
    }
  }

  Future<void> showNoteDialog({Map<String, dynamic>? note}) async {
    var noteWasSaved = false;
    await showDialog<void>(
      context: context,
      builder: (context) => NotesDialog(
        noteId: note?['id'] as int?,
        title: note?['title'] as String?,
        content: note?['description'] as String?,
        colorIndex: note?['color'] as int?,
        noteColor: _noteColors,
        onNoteSaved: (title, description, colorIndex, date) async {
          final id = note?['id'] as int?;
          if (id == null) {
            await addNote(title, description, date, colorIndex);
          } else {
            await updateNote(id, title, description, date, colorIndex);
          }
          noteWasSaved = true;
        },
      ),
    );

    if (!mounted || !noteWasSaved) return;
    try {
      await fetchNotes();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Note saved, but unable to refresh: $error')),
        );
      }
    }
  }

  Future<void> _deleteNote(Map<String, dynamic> note) async {
    final id = note['id'] as int;
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete note?'),
        content: Text('Delete ${note['title']}, This cannot be Undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (shouldDelete != true) return;

    try {
      await deleteNote(id);
      await fetchNotes();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unable to delete note: $error')),
        );
      }
    }
  }

  Future<void> _showChecklistItemDialog() async {
    final checklist = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => const _ChecklistItemsDialog(),
    );
    if (checklist == null) return;
    final title = checklist['title'] as String;
    final items = checklist['items'] as List<String>;
    if (title.isEmpty || items.isEmpty) return;

    try {
      await addChecklistGroup(title, items, DateTime.now().toIso8601String());
      await fetchChecklistItems();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unable to add checklist item: $error')),
        );
      }
    }
  }

  Future<void> _toggleChecklistItem(Map<String, dynamic> item) async {
    final id = item['id'] as int;
    final isDone = (item['is_done'] as int? ?? 0) == 1;
    try {
      await updateChecklistItemStatus(id, !isDone);
      await fetchChecklistItems();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unable to update checklist item: $error')),
        );
      }
    }
  }

  Future<void> _deleteChecklistItem(Map<String, dynamic> item) async {
    try {
      await deleteChecklistItem(item['id'] as int);
      await fetchChecklistItems();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unable to delete checklist item: $error')),
        );
      }
    }
  }

  Future<void> _deleteChecklistGroup(Map<String, dynamic> group) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete checklist?'),
        content: Text('Delete "${group['title']}" and all its items?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (shouldDelete != true) return;

    try {
      await deleteChecklistGroup(group['id'] as int);
      await fetchChecklistItems();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unable to delete checklist: $error')),
        );
      }
    }
  }

  Widget _buildNotesList() {
    if (notes.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.notes_outlined, size: 80, color: Colors.grey[600]),
            const SizedBox(height: 20),
            Text(
              'No notes available',
              style: TextStyle(fontSize: 24, color: Colors.grey[600]),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(16),
      child: GridView.builder(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
          childAspectRatio: 0.85,
        ),
        itemCount: notes.length,
        itemBuilder: (context, index) {
          final note = notes[index];
          final colorIndex = note['color'] as int? ?? 0;
          final noteColor = colorIndex >= 0 && colorIndex < _noteColors.length
              ? _noteColors[colorIndex]
              : _noteColors[0];

          return Card(
            color: noteColor,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 12, top: 4, right: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          note['title'] as String? ?? '',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline),
                        iconSize: 20,
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 32,
                          minHeight: 32,
                        ),
                        tooltip: 'Delete note',
                        onPressed: () => _deleteNote(note),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => showNoteDialog(note: note),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              note['description'] as String? ?? '',
                              overflow: TextOverflow.fade,
                            ),
                          ),
                          Text(
                            _formatNoteDate(note['date'] as String?),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildChecklist() {
    if (checklistItems.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.checklist, size: 80, color: Colors.grey[600]),
            const SizedBox(height: 20),
            Text(
              'No checklist items',
              style: TextStyle(fontSize: 24, color: Colors.grey[600]),
            ),
            const SizedBox(height: 8),
            Text('Tap + to add one', style: TextStyle(color: Colors.grey[600])),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: checklistItems.length,
      itemBuilder: (context, index) {
        final group = checklistItems[index];
        final items =
            (group['items'] as List<Map<String, dynamic>>? ?? const []);
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ListTile(
                  title: Text(
                    group['title'] as String? ?? 'Checklist',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  trailing: IconButton(
                    tooltip: 'Delete checklist',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _deleteChecklistGroup(group),
                  ),
                ),
                ...items.map((item) {
                  final isDone = (item['is_done'] as int? ?? 0) == 1;
                  return ListTile(
                    dense: true,
                    leading: Checkbox(
                      value: isDone,
                      onChanged: (_) => _toggleChecklistItem(item),
                    ),
                    title: Text(
                      item['text'] as String? ?? '',
                      style: TextStyle(
                        decoration: isDone ? TextDecoration.lineThrough : null,
                        color: isDone ? Colors.grey : null,
                      ),
                    ),
                    trailing: IconButton(
                      tooltip: 'Delete checklist item',
                      icon: const Icon(Icons.close, size: 20),
                      onPressed: () => _deleteChecklistItem(item),
                    ),
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black26,
                    blurRadius: 4,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: const Icon(
                Icons.edit_note_rounded,
                color: Colors.blueAccent,
                size: 34,
              ),
            ),
            const SizedBox(width: 12),
            const Text(
              'Notes',
              style: TextStyle(
                color: Colors.white,
                fontSize: 34,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        backgroundColor: Colors.blueAccent,
        elevation: 0,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          labelStyle: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
          unselectedLabelStyle: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
          tabs: const [
            Tab(text: 'Notes'),
            Tab(text: 'Checklist'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _selectedTabIndex == 0
            ? () => showNoteDialog()
            : _showChecklistItemDialog,
        backgroundColor: Colors.blueAccent,
        child: const Icon(Icons.add, color: Colors.white),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [_buildNotesList(), _buildChecklist()],
      ),
    );
  }
}

class _ChecklistItemsDialog extends StatefulWidget {
  const _ChecklistItemsDialog();

  @override
  State<_ChecklistItemsDialog> createState() => _ChecklistItemsDialogState();
}

class _ChecklistItemsDialogState extends State<_ChecklistItemsDialog> {
  final TextEditingController _titleController = TextEditingController();
  final List<TextEditingController> _controllers = [TextEditingController()];
  final List<FocusNode> _focusNodes = [FocusNode()];

  @override
  void dispose() {
    _titleController.dispose();
    for (final controller in _controllers) {
      controller.dispose();
    }
    for (final focusNode in _focusNodes) {
      focusNode.dispose();
    }
    super.dispose();
  }

  void _focusNextField(int index) {
    final nextIndex = index + 1;
    if (nextIndex < _focusNodes.length) {
      _focusNodes[nextIndex].requestFocus();
      return;
    }

    setState(() {
      _controllers.add(TextEditingController());
      _focusNodes.add(FocusNode());
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNodes[nextIndex].requestFocus();
    });
  }

  void _saveItems() {
    final title = _titleController.text.trim();
    final items = _controllers
        .map((controller) => controller.text.trim())
        .where((item) => item.isNotEmpty)
        .toList();
    if (title.isNotEmpty && items.isNotEmpty) {
      Navigator.of(context).pop({'title': title, 'items': items});
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasItems = _controllers.any(
      (controller) => controller.text.trim().isNotEmpty,
    );

    return AlertDialog(
      title: const Text('Add checklist'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 300),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _titleController,
                autofocus: true,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Checklist title',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              ...List.generate(_controllers.length, (index) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.check_box_outline_blank,
                        size: 20,
                        color: Colors.grey,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _controllers[index],
                          focusNode: _focusNodes[index],
                          textInputAction: TextInputAction.next,
                          decoration: InputDecoration(
                            hintText: 'Item ${index + 1}',
                            border: const OutlineInputBorder(),
                            isDense: true,
                          ),
                          onChanged: (_) => setState(() {}),
                          onSubmitted: (_) => _focusNextField(index),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: hasItems && _titleController.text.trim().isNotEmpty
              ? _saveItems
              : null,
          child: const Text('Add checklist'),
        ),
      ],
    );
  }
}
