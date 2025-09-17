import 'dart:async';
import 'package:flutter/material.dart';
import 'package:unlock_detector/unlock_detector.dart';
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

class _MamaHomePageState extends State<MamaHomePage> with WidgetsBindingObserver {
  final _storage = MessageStorage();
  final _notifier = NotificationsService();

  UnlockDetector? _unlockDetector;
  StreamSubscription<UnlockDetectorStatus>? _unlockSub;

  List<String> _messages = [];
  int? _activeIndex;
  bool _dialogShowing = false;
  bool _appActive = true;
  String? _pendingWelcomeContent;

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
        final extras = await channel.invokeMethod<Map<dynamic, dynamic>>('getInitialIntentExtras');
        final fromUnlock = (extras?['from_unlock'] as bool?) ?? false;
        if (fromUnlock) {
          _onUnlock();
        }
      } catch (_) {
        // ignore if channel not available
      }
    });
    // Initialize unlock detector in a microtask to avoid async in initState
    Future.microtask(() async {
      try {
        _unlockDetector = UnlockDetector();
        await _unlockDetector!.initialize();
        _unlockSub = _unlockDetector!.stream?.listen((event) {
          if (event == UnlockDetectorStatus.unlocked) {
            _onUnlock();
          }
        });
      } catch (_) {}
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
  _unlockSub?.cancel();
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
    if (!mounted) return;
    setState(() {
      _messages = msgs;
      _activeIndex = (idx != null && idx >= 0 && idx < msgs.length) ? idx : null;
    });
  }

  Future<void> _onUnlock() async {
    if (_dialogShowing) return;
  await _loadData();
  final idx = _activeIndex;
  if (idx == null || idx < 0 || idx >= _messages.length) return;
  final content = _messages[idx].trim();
  if (content.isEmpty) return;
    if (_appActive && mounted) {
      await _showWelcome(content);
    } else {
      _pendingWelcomeContent = content;
      await _notifier.showFullScreen(content);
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
        transitionsBuilder: (_, anim, __, child) => FadeTransition(opacity: anim, child: child),
      ),
    );
    _dialogShowing = false;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('MamaPop')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Active pop-up message', style: Theme.of(context).textTheme.titleMedium),
                IconButton(onPressed: _addMessageDialog, icon: const Icon(Icons.add))
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _messages.isEmpty
                  ? _EmptyState(onAdd: _addMessageDialog)
                  : _MessagesList(
                      messages: _messages,
                      activeIndex: _activeIndex,
                      onSetActive: _setActive,
                      onEdit: _editMessageDialog,
                      onDelete: _deleteMessage,
                    ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addMessageDialog,
        icon: const Icon(Icons.add),
        label: const Text('Add message'),
      ),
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
              const SizedBox(height: 20),
              Text(
                '🌸 Welcome back, Mama!\nHere’s your message:',
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              Card(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                elevation: 3,
                child: Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const Icon(Icons.favorite, color: Colors.pinkAccent, size: 40),
                      const SizedBox(height: 12),
                      Text(
                        content,
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              FilledButton.icon(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.check_circle_outline),
                label: const Text('Close'),
              )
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
    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidSettings);
    await _plugin.initialize(initSettings);
  // Request notification permission on Android 13+
  final androidPlugin = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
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
    final controller = TextEditingController();
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Add message'),
          content: TextField(
            controller: controller,
            maxLines: 4,
            decoration: const InputDecoration(hintText: 'Write a sweet note…'),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()), child: const Text('Save')),
          ],
        );
      },
    );
    if (saved != null && saved.isNotEmpty) {
      await _storage.addMessage(saved);
      await _loadData();
    }
  }

  Future<void> _editMessageDialog(int index) async {
    final controller = TextEditingController(text: _messages[index]);
    final updated = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit message'),
        content: TextField(
          controller: controller,
          maxLines: 4,
          decoration: const InputDecoration(hintText: 'Update the note…'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()), child: const Text('Save')),
        ],
      ),
    );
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
          const Text('No messages yet', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          FilledButton.icon(onPressed: onAdd, icon: const Icon(Icons.add), label: const Text('Add message')),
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
            title: Text(msg),
            subtitle: Text(index == activeIndex ? 'Active' : 'Tap to activate'),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(icon: const Icon(Icons.edit_outlined), onPressed: () => onEdit(index)),
              IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => onDelete(index)),
            ]),
            onTap: () => onSetActive(index),
          ),
        );
      },
    );
  }
}
