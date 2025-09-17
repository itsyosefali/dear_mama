import 'package:shared_preferences/shared_preferences.dart';

class MessageStorage {
  static const _kMessages = 'messages_list';
  static const _kActiveIndex = 'messages_active_index';

  Future<List<String>> getMessages() async {
    final prefs = await SharedPreferences.getInstance();
    return List<String>.from(prefs.getStringList(_kMessages) ?? const []);
  }

  Future<void> setMessages(List<String> messages) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_kMessages, messages);
  }

  Future<int?> getActiveIndex() async {
    final prefs = await SharedPreferences.getInstance();
    final v = prefs.getInt(_kActiveIndex);
    if (v == null || v < 0) return null;
    return v;
  }

  Future<void> setActiveIndex(int? index) async {
    final prefs = await SharedPreferences.getInstance();
    if (index == null) {
      await prefs.remove(_kActiveIndex);
    } else {
      await prefs.setInt(_kActiveIndex, index);
    }
  }

  Future<void> addMessage(String text) async {
    final list = await getMessages();
    list.add(text);
    await setMessages(list);
  }

  Future<void> updateMessage(int index, String text) async {
    final list = await getMessages();
    if (index < 0 || index >= list.length) return;
    list[index] = text;
    await setMessages(list);
  }

  Future<void> deleteMessage(int index) async {
    final list = await getMessages();
    if (index < 0 || index >= list.length) return;
    list.removeAt(index);
    await setMessages(list);
    final currentActive = await getActiveIndex();
    if (currentActive == null) return;
    if (currentActive == index) {
      await setActiveIndex(null);
    } else if (currentActive > index) {
      await setActiveIndex(currentActive - 1);
    }
  }
}
