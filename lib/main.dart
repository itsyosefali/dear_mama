import 'dart:async';
import 'package:flutter/material.dart';
import 'storage.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/services.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    const pastelPink = Color(0xFFF8BBD0); // soft pink
    return MaterialApp(
      title: 'MamaPop',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: pastelPink,
          brightness: Brightness.light,
        ),
        navigationBarTheme: NavigationBarThemeData(
          indicatorColor: pastelPink.withOpacity(0.35),
          labelTextStyle: WidgetStateProperty.all(
            const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        chipTheme: const ChipThemeData(
          labelStyle: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          padding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        ),
      ),
      home: const MamaHomePage(),
    );
  }
}

class MamaHomePage extends StatefulWidget {
  const MamaHomePage({super.key});

  @override
  State<MamaHomePage> createState() => _MamaHomePageState();
}

class _MamaHomePageState extends State<MamaHomePage>
    with WidgetsBindingObserver {
  final _storage = MessageStorage();
  final _notifier = NotificationsService();

  List<String> _messages = [];
  int? _activeIndex;
  bool _dialogShowing = false;
  bool _appActive = true;
  String? _pendingWelcomeContent;
  int _currentTab = 0; // 0=Messages, 1=Schedule
  Set<int> _activeDays = {1,2,3,4,5,6,7};
  Set<int> _selectedLines = <int>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _notifier.init();
    _loadData();
    // If launched by UnlockReceiver, trigger unlock flow soon after first frame
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      const channel = MethodChannel('com.example.dear_mama/intent');
      try {
        final extras = await channel.invokeMethod<Map<dynamic, dynamic>>(
          'getInitialIntentExtras',
        );
        final fromUnlock = (extras?['from_unlock'] as bool?) ?? false;
        if (fromUnlock) {
          _onUnlock();
        }
      } catch (_) {
        // ignore if channel not available
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appActive = state == AppLifecycleState.resumed;
    if (_appActive) {
      final content = _pendingWelcomeContent;
      if (content != null) {
        _pendingWelcomeContent = null;
        _showWelcome(content);
      }
    }
  }

  Future<void> _loadData() async {
    final msgs = await _storage.getMessages();
    final idx = await _storage.getActiveIndex();
    final days = await _storage.getActiveDays();
    final lines = await _storage.getActiveSelectedLines();
    if (!mounted) return;
    setState(() {
      _messages = msgs;
      _activeIndex = (idx != null && idx >= 0 && idx < msgs.length)
          ? idx
          : null;
      _activeDays = days;
      _selectedLines = lines;
    });
  // No-op; storage.refresh cache handled within storage setters
  }

  Future<void> _onUnlock() async {
    if (_dialogShowing) return;
    await _loadData();
    final content = await _storage.computePopupText();
    if (content == null || content.trim().isEmpty) return;
    if (_appActive && mounted) {
      await _showWelcome(content);
    } else {
      _pendingWelcomeContent = content;
  // Background path is fully handled natively via full-screen notification.
  // No-op here to avoid duplicate posts.
    }
  }

  Future<void> _showWelcome(String content) async {
    _dialogShowing = true;
    final nav = Navigator.of(context); // capture before await
    await Future<void>.delayed(const Duration(milliseconds: 120));
    if (!mounted) return;
    await nav.push(
      PageRouteBuilder(
        opaque: true,
        pageBuilder: (_, __, ___) => WelcomeScreen(content: content),
        transitionsBuilder: (_, anim, __, child) =>
            FadeTransition(opacity: anim, child: child),
      ),
    );
    _dialogShowing = false;
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _MessagesPage(
        messages: _messages,
        activeIndex: _activeIndex,
        onAdd: _addMessageDialog,
        onSetActive: _setActive,
        onEdit: _editMessageDialog,
        onDelete: _deleteMessage,
      ),
      _SchedulePage(
        activeDays: _activeDays,
        toggleDay: _toggleDay,
        selectedLines: _selectedLines,
        setSelectedLines: _setSelectedLines,
        activeMessage: _activeIndex != null && _activeIndex! >= 0 && _activeIndex! < _messages.length
            ? _messages[_activeIndex!]
            : null,
      ),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('MamaPop')),
      body: IndexedStack(index: _currentTab, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentTab,
        onDestinationSelected: (i) => setState(() => _currentTab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.message_outlined), selectedIcon: Icon(Icons.message), label: 'Messages'),
          NavigationDestination(icon: Icon(Icons.event_available_outlined), selectedIcon: Icon(Icons.event_available), label: 'Schedule'),
        ],
      ),
      floatingActionButton: _currentTab == 0
          ? FloatingActionButton.extended(
              onPressed: _addMessageDialog,
              icon: const Icon(Icons.add),
              label: const Text('Add message'),
            )
          : null,
    );
  }
}

class WelcomeScreen extends StatelessWidget {
  final String content;
  const WelcomeScreen({super.key, required this.content});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 12),
              Text(
                '🌸 Welcome back, Mama!\nHere’s your message:',
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              Expanded(
                child: Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                  elevation: 3,
                  child: Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.favorite,
                            color: Colors.pinkAccent,
                            size: 40,
                          ),
                          const SizedBox(height: 12),
                          Directionality(
                            textDirection: _rtlFor(content),
                            child: SelectableText(
                              content,
                              textAlign: TextAlign.start,
                              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600, height: 1.45),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.check_circle_outline),
                label: const Text('Close'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class NotificationsService {
  final _plugin = FlutterLocalNotificationsPlugin();

  Future<void> init() async {
    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const initSettings = InitializationSettings(android: androidSettings);
    await _plugin.initialize(initSettings);
    // Request notification permission on Android 13+
    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await androidPlugin?.requestNotificationsPermission();
  }

  Future<void> showFullScreen(String content) async {
    const androidDetails = AndroidNotificationDetails(
      'mama_fullscreen',
      'Mama Fullscreen',
      channelDescription: 'Unlock companion for Mama',
      importance: Importance.max,
      priority: Priority.high,
      fullScreenIntent: true,
      ticker: 'Mama reminder',
    );
    const details = NotificationDetails(android: androidDetails);
    await _plugin.show(1001, 'MamaPop', content, details, payload: 'welcome');
  }
}

// Helpers: dialogs and list widgets
extension on _MamaHomePageState {
  Future<void> _addMessageDialog() async {
  final saved = await _showEditSheet(title: 'Add message');
    if (saved != null && saved.isNotEmpty) {
      await _storage.addMessage(saved);
      await _loadData();
    }
  }

  Future<void> _editMessageDialog(int index) async {
  final updated = await _showEditSheet(title: 'Edit message', initial: _messages[index]);
    if (updated != null && updated.isNotEmpty) {
      await _storage.updateMessage(index, updated);
      await _loadData();
    }
  }

  Future<void> _deleteMessage(int index) async {
    await _storage.deleteMessage(index);
    await _loadData();
  }

  Future<void> _setActive(int index) async {
    await _storage.setActiveIndex(index);
    await _loadData();
  }

  Future<String?> _showEditSheet({required String title, String? initial}) async {
    final controller = TextEditingController(text: initial ?? '');
    final res = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
            left: 16,
            right: 16,
            top: 8,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 320),
                child: Scrollbar(
                  child: Directionality(
                    textDirection: _rtlFor(controller.text),
                    child: TextField(
                      controller: controller,
                      minLines: 5,
                      maxLines: 12,
                      textAlign: TextAlign.start,
                      decoration: const InputDecoration(
                        hintText: 'Paste or type your message…',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close),
                    label: const Text('Cancel'),
                  ),
                  const Spacer(),
                  FilledButton.icon(
                    onPressed: () => Navigator.pop(ctx, controller.text.trim()),
                    icon: const Icon(Icons.save_outlined),
                    label: const Text('Save'),
                  ),
                ],
              ),
              const SizedBox(height: 4),
            ],
          ),
        );
      },
    );
    return res;
  }

  Future<void> _toggleDay(int dayMon1Sun7) async {
    final next = Set<int>.from(_activeDays);
    if (next.contains(dayMon1Sun7)) {
      next.remove(dayMon1Sun7);
    } else {
      next.add(dayMon1Sun7);
    }
    await _storage.setActiveDays(next);
  await _loadData();
  }

  Future<void> _setSelectedLines(Set<int> lines) async {
    await _storage.setActiveSelectedLines(lines);
  await _loadData();
  }
}

class _EmptyState extends StatelessWidget {
  final VoidCallback onAdd;
  const _EmptyState({required this.onAdd});
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.favorite_border, size: 64, color: Colors.pinkAccent),
          const SizedBox(height: 12),
          const Text(
            'No messages yet',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: onAdd,
            icon: const Icon(Icons.add),
            label: const Text('Add message'),
          ),
        ],
      ),
    );
  }
}

class _MessagesList extends StatelessWidget {
  final List<String> messages;
  final int? activeIndex;
  final void Function(int) onSetActive;
  final void Function(int) onEdit;
  final void Function(int) onDelete;
  const _MessagesList({
    required this.messages,
    required this.activeIndex,
    required this.onSetActive,
    required this.onEdit,
    required this.onDelete,
  });
  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      itemCount: messages.length,
      itemBuilder: (context, index) {
        final msg = messages[index];
        return Card(
          child: ListTile(
            leading: Radio<int>(
              value: index,
              groupValue: activeIndex,
              onChanged: (_) => onSetActive(index),
            ),
            title: Text(
              msg,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(index == activeIndex ? 'Active' : 'Tap to activate'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => onEdit(index),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => onDelete(index),
                ),
              ],
            ),
            onTap: () => onSetActive(index),
          ),
        );
      },
    );
  }
}

// Messages tab
class _MessagesPage extends StatelessWidget {
  final List<String> messages;
  final int? activeIndex;
  final VoidCallback onAdd;
  final void Function(int) onSetActive;
  final void Function(int) onEdit;
  final void Function(int) onDelete;
  const _MessagesPage({
    required this.messages,
    required this.activeIndex,
    required this.onAdd,
    required this.onSetActive,
    required this.onEdit,
    required this.onDelete,
  });
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Messages', style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 4),
                  Text('Pick your daily reminder note', style: Theme.of(context).textTheme.bodyMedium),
                ],
              ),
              IconButton(onPressed: onAdd, icon: const Icon(Icons.add)),
            ],
          ),
        ),
        Expanded(
          child: messages.isEmpty
              ? _EmptyState(onAdd: onAdd)
              : Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  child: _MessagesList(
                    messages: messages,
                    activeIndex: activeIndex,
                    onSetActive: onSetActive,
                    onEdit: onEdit,
                    onDelete: onDelete,
                  ),
                ),
        ),
      ],
    );
  }
}

// Schedule tab (days + line selection + preview)
class _SchedulePage extends StatelessWidget {
  final Set<int> activeDays;
  final void Function(int) toggleDay;
  final Set<int> selectedLines;
  final void Function(Set<int>) setSelectedLines;
  final String? activeMessage;
  const _SchedulePage({
    required this.activeDays,
    required this.toggleDay,
    required this.selectedLines,
    required this.setSelectedLines,
    required this.activeMessage,
  });
  @override
  Widget build(BuildContext context) {
    final text = activeMessage;
    final lines = (text ?? '').split('\n');
    final filtered = text == null
        ? null
        : (selectedLines.isEmpty
            ? text
            : (selectedLines.toList()..sort())
                .map((i) => (i >= 0 && i < lines.length) ? lines[i] : null)
                .whereType<String>()
                .where((s) => s.trim().isNotEmpty)
                .join('\n'));
    return ListView(
      padding: const EdgeInsets.all(16.0),
      children: [
        Text('Choose days', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        _DaysRow(selected: activeDays, onToggle: toggleDay),
        if (activeDays.isEmpty) ...[
          const SizedBox(height: 8),
          Text(
            'No days selected — popup will be paused.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.redAccent),
          ),
        ],
        const SizedBox(height: 16),
        if (text != null)
          _LinesSelector(text: text, selected: selectedLines, onChanged: setSelectedLines),
        const SizedBox(height: 16),
        Text('Preview', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        SizedBox(
          height: 280,
          child: Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: filtered == null
                  ? const Center(child: Text('No active message'))
                  : Scrollbar(
                      child: SingleChildScrollView(
                        child: SelectableText(
                          filtered,
                          style: const TextStyle(fontSize: 18, height: 1.35),
                        ),
                      ),
                    ),
            ),
          ),
        ),
      ],
    );
  }
}

class _DaysRow extends StatelessWidget {
  final Set<int> selected; // 1..7
  final void Function(int) onToggle;
  const _DaysRow({required this.selected, required this.onToggle});
  static const _labels = ['Mon','Tue','Wed','Thu','Fri','Sat','Sun'];
  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: List.generate(7, (i) {
        final day = i + 1;
        final isOn = selected.contains(day);
        return FilterChip(
          label: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            child: Text(_labels[i]),
          ),
          selected: isOn,
          onSelected: (_) => onToggle(day),
          selectedColor: Colors.pink.shade100,
          showCheckmark: false,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        );
      }),
    );
  }
}

class _LinesSelector extends StatelessWidget {
  final String text;
  final Set<int> selected;
  final void Function(Set<int>) onChanged;
  const _LinesSelector({required this.text, required this.selected, required this.onChanged});
  @override
  Widget build(BuildContext context) {
    final lines = text.split('\n');
    if (lines.length <= 1) return const SizedBox.shrink();
    final many = lines.length > 6;
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: many
            ? SizedBox(
                height: 300,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Text('Select lines to show', style: Theme.of(context).textTheme.titleSmall),
                        const Spacer(),
                        TextButton(
                          onPressed: () => onChanged(Set<int>.from(List.generate(lines.length, (i) => i))),
                          child: const Text('Select all'),
                        ),
                        TextButton(
                          onPressed: () => onChanged(<int>{}),
                          child: const Text('Clear'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: ListView.builder(
                        itemCount: lines.length,
                        itemBuilder: (context, i) {
                          final checked = selected.contains(i);
                          return CheckboxListTile(
                            value: checked,
                            onChanged: (val) {
                              final next = Set<int>.from(selected);
                              if (val == true) {
                                next.add(i);
                              } else {
                                next.remove(i);
                              }
                              onChanged(next);
                            },
                            title: Text('${i + 1}. ${lines[i]}'),
                            controlAffinity: ListTileControlAffinity.leading,
                            dense: true,
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      selected.isEmpty
                          ? 'All lines will be shown'
                          : '${selected.length} line(s) selected',
                      style: Theme.of(context).textTheme.bodySmall,
                    )
                  ],
                ),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Text('Select lines to show', style: Theme.of(context).textTheme.titleSmall),
                      const Spacer(),
                      TextButton(
                        onPressed: () => onChanged(Set<int>.from(List.generate(lines.length, (i) => i))),
                        child: const Text('Select all'),
                      ),
                      TextButton(
                        onPressed: () => onChanged(<int>{}),
                        child: const Text('Clear'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ...List.generate(lines.length, (i) {
                    final checked = selected.contains(i);
                    return CheckboxListTile(
                      value: checked,
                      onChanged: (val) {
                        final next = Set<int>.from(selected);
                        if (val == true) {
                          next.add(i);
                        } else {
                          next.remove(i);
                        }
                        onChanged(next);
                      },
                      title: Text('${i + 1}. ${lines[i]}'),
                      controlAffinity: ListTileControlAffinity.leading,
                      dense: true,
                    );
                  }),
                  const SizedBox(height: 4),
                  Text(
                    selected.isEmpty
                        ? 'All lines will be shown'
                        : '${selected.length} line(s) selected',
                    style: Theme.of(context).textTheme.bodySmall,
                  )
                ],
              ),
      ),
    );
  }
}

// Simple RTL detection: if Arabic characters present, use RTL direction
TextDirection _rtlFor(String text) {
  final hasArabic = RegExp(r"[\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF]").hasMatch(text);
  return hasArabic ? TextDirection.rtl : TextDirection.ltr;
}
