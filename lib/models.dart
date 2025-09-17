import 'dart:convert';

class Reminder {
  final String id;
  String text;
  DateTime due; // when to remind
  bool done;

  Reminder({required this.id, required this.text, required this.due, this.done = false});

  factory Reminder.fromJson(Map<String, dynamic> m) => Reminder(
        id: m['id'] as String,
        text: m['text'] as String,
        due: DateTime.parse(m['due'] as String),
        done: m['done'] as bool? ?? false,
      );
  Map<String, dynamic> toJson() => {
        'id': id,
        'text': text,
        'due': due.toIso8601String(),
        'done': done,
      };
}

class Note {
  final String id;
  String text;
  DateTime updatedAt;
  Note({required this.id, required this.text, DateTime? updatedAt}) : updatedAt = updatedAt ?? DateTime.now();
  factory Note.fromJson(Map<String, dynamic> m) => Note(
        id: m['id'] as String,
        text: m['text'] as String,
        updatedAt: DateTime.parse(m['updatedAt'] as String),
      );
  Map<String, dynamic> toJson() => {'id': id, 'text': text, 'updatedAt': updatedAt.toIso8601String()};
}

class FamilyMessage {
  final String id;
  final String sender;
  final String? avatarUrl;
  final String? text;
  final String? imageUrl;
  int hearts;
  DateTime createdAt;
  FamilyMessage({
    required this.id,
    required this.sender,
    this.avatarUrl,
    this.text,
    this.imageUrl,
    int? hearts,
    DateTime? createdAt,
  })  : hearts = hearts ?? 0,
        createdAt = createdAt ?? DateTime.now();

  factory FamilyMessage.fromJson(Map<String, dynamic> m) => FamilyMessage(
        id: m['id'] as String,
        sender: m['sender'] as String,
        avatarUrl: m['avatarUrl'] as String?,
        text: m['text'] as String?,
        imageUrl: m['imageUrl'] as String?,
        hearts: m['hearts'] as int? ?? 0,
        createdAt: DateTime.parse(m['createdAt'] as String),
      );
  Map<String, dynamic> toJson() => {
        'id': id,
        'sender': sender,
        'avatarUrl': avatarUrl,
        'text': text,
        'imageUrl': imageUrl,
        'hearts': hearts,
        'createdAt': createdAt.toIso8601String(),
      };
}

// Helpers
List<T> decodeList<T>(String? jsonStr, T Function(Map<String, dynamic>) fromJson) {
  if (jsonStr == null || jsonStr.isEmpty) return <T>[];
  final list = json.decode(jsonStr) as List<dynamic>;
  return list.cast<Map<String, dynamic>>().map(fromJson).toList();
}

String encodeList<T>(List<T> items, Map<String, dynamic> Function(T) toJson) {
  return json.encode(items.map(toJson).toList());
}
