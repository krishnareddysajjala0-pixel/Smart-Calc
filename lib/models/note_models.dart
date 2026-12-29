class VoiceMemoAttachment {
  final String id;
  final String filePath;
  final String title;
  final int durationMs;
  final DateTime createdAt;

  const VoiceMemoAttachment({
    required this.id,
    required this.filePath,
    required this.title,
    required this.durationMs,
    required this.createdAt,
  });

  VoiceMemoAttachment copyWith({
    String? id,
    String? filePath,
    String? title,
    int? durationMs,
    DateTime? createdAt,
  }) =>
      VoiceMemoAttachment(
        id: id ?? this.id,
        filePath: filePath ?? this.filePath,
        title: title ?? this.title,
        durationMs: durationMs ?? this.durationMs,
        createdAt: createdAt ?? this.createdAt,
      );

  String get formattedDuration {
    final totalSec = (durationMs / 1000).round().clamp(0, 35999);
    final mins = totalSec ~/ 60;
    final secs = (totalSec % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'filePath': filePath,
        'title': title,
        'durationMs': durationMs,
        'createdAt': createdAt.toIso8601String(),
      };

  factory VoiceMemoAttachment.fromJson(Map<String, dynamic> json) =>
      VoiceMemoAttachment(
        id: json['id'] as String,
        filePath: json['filePath'] as String,
        title: json['title'] as String? ?? 'Voice Note',
        durationMs: (json['durationMs'] as num?)?.toInt() ?? 0,
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.now(),
      );
}

class NoteVersion {
  final String id;
  final DateTime savedAt;
  final String content;
  final List<VoiceMemoAttachment> voiceMemos;

  const NoteVersion({
    required this.id,
    required this.savedAt,
    required this.content,
    this.voiceMemos = const [],
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'savedAt': savedAt.toIso8601String(),
        'content': content,
        'voiceMemos': voiceMemos.map((v) => v.toJson()).toList(),
      };

  factory NoteVersion.fromJson(Map<String, dynamic> json) => NoteVersion(
        id: json['id'] as String,
        savedAt: DateTime.parse(json['savedAt'] as String),
        content: json['content'] as String,
        voiceMemos: (json['voiceMemos'] as List<dynamic>? ?? [])
            .map((e) => VoiceMemoAttachment.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class NoteFolder {
  final String id;
  final String name;
  final String? parentId;
  final DateTime createdAt;

  const NoteFolder({
    required this.id,
    required this.name,
    this.parentId,
    required this.createdAt,
  });

  NoteFolder copyWith({
    String? id,
    String? name,
    String? parentId,
    bool clearParent = false,
    DateTime? createdAt,
  }) =>
      NoteFolder(
        id: id ?? this.id,
        name: name ?? this.name,
        parentId: clearParent ? null : (parentId ?? this.parentId),
        createdAt: createdAt ?? this.createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'parentId': parentId,
        'createdAt': createdAt.toIso8601String(),
      };

  factory NoteFolder.fromJson(Map<String, dynamic> json) => NoteFolder(
        id: json['id'] as String,
        name: json['name'] as String,
        parentId: json['parentId'] as String?,
        createdAt: DateTime.parse(json['createdAt'] as String),
      );
}

class SavedNoteFile {
  final String id;
  final String title;
  final String content;
  final String? folderId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isDeleted;
  final bool isPinned;
  final List<NoteVersion> history;
  final List<VoiceMemoAttachment> voiceMemos;

  const SavedNoteFile({
    required this.id,
    required this.title,
    required this.content,
    this.folderId,
    required this.createdAt,
    required this.updatedAt,
    this.isDeleted = false,
    this.isPinned = false,
    this.history = const [],
    this.voiceMemos = const [],
  });

  SavedNoteFile copyWith({
    String? id,
    String? title,
    String? content,
    String? folderId,
    bool clearFolder = false,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? isDeleted,
    bool? isPinned,
    List<NoteVersion>? history,
    List<VoiceMemoAttachment>? voiceMemos,
  }) =>
      SavedNoteFile(
        id: id ?? this.id,
        title: title ?? this.title,
        content: content ?? this.content,
        folderId: clearFolder ? null : (folderId ?? this.folderId),
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        isDeleted: isDeleted ?? this.isDeleted,
        isPinned: isPinned ?? this.isPinned,
        history: history ?? this.history,
        voiceMemos: voiceMemos ?? this.voiceMemos,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'content': content,
        'folderId': folderId,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'isDeleted': isDeleted,
        'isPinned': isPinned,
        'history': history.map((v) => v.toJson()).toList(),
        'voiceMemos': voiceMemos.map((v) => v.toJson()).toList(),
      };

  factory SavedNoteFile.fromJson(Map<String, dynamic> json) => SavedNoteFile(
        id: json['id'] as String,
        title: json['title'] as String,
        content: json['content'] as String,
        folderId: json['folderId'] as String?,
        createdAt: DateTime.parse(json['createdAt'] as String),
        updatedAt: DateTime.parse(json['updatedAt'] as String),
        isDeleted: json['isDeleted'] as bool? ?? false,
        isPinned: json['isPinned'] as bool? ?? false,
        history: (json['history'] as List<dynamic>? ?? [])
            .map((e) => NoteVersion.fromJson(e as Map<String, dynamic>))
            .toList(),
        voiceMemos: (json['voiceMemos'] as List<dynamic>? ?? [])
            .map((e) => VoiceMemoAttachment.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class DraftNote {
  final String id;
  final String content;
  final DateTime updatedAt;
  final List<VoiceMemoAttachment> voiceMemos;

  const DraftNote({
    required this.id,
    required this.content,
    required this.updatedAt,
    this.voiceMemos = const [],
  });

  String get previewTitle {
    final first = content
        .split('\n')
        .map((e) => e.trim())
        .firstWhere((e) => e.isNotEmpty, orElse: () => '');
    if (first.isEmpty) {
      if (voiceMemos.isEmpty) return 'Empty Draft';
      return voiceMemos.length == 1
          ? '${voiceMemos.first.title} (audio)'
          : 'Voice Note (${voiceMemos.length} clips)';
    }
    return first.length > 40 ? '${first.substring(0, 40)}...' : first;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'content': content,
        'updatedAt': updatedAt.toIso8601String(),
        'voiceMemos': voiceMemos.map((v) => v.toJson()).toList(),
      };

  factory DraftNote.fromJson(Map<String, dynamic> json) => DraftNote(
        id: json['id'] as String,
        content: json['content'] as String,
        updatedAt: DateTime.parse(json['updatedAt'] as String),
        voiceMemos: (json['voiceMemos'] as List<dynamic>? ?? [])
            .map((e) => VoiceMemoAttachment.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class UserConstant {
  final String id;
  final String name;
  final double value;

  const UserConstant({
    required this.id,
    required this.name,
    required this.value,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'value': value,
      };

  factory UserConstant.fromJson(Map<String, dynamic> json) => UserConstant(
        id: json['id'] as String,
        name: json['name'] as String,
        value: (json['value'] as num).toDouble(),
      );
}

class UserAction {
  final String id;
  final String name;
  final String value;

  const UserAction({
    required this.id,
    required this.name,
    required this.value,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'value': value,
      };

  factory UserAction.fromJson(Map<String, dynamic> json) => UserAction(
        id: json['id'] as String,
        name: json['name'] as String,
        value: json['value'] as String,
      );
}

class UserFunctionParam {
  final String name;
  final String description;

  const UserFunctionParam({required this.name, this.description = ''});

  Map<String, dynamic> toJson() => {'name': name, 'description': description};

  factory UserFunctionParam.fromJson(Map<String, dynamic> json) =>
      UserFunctionParam(
        name: json['name'] as String,
        description: json['description'] as String? ?? '',
      );
}

class UserFunction {
  final String id;
  final String name;
  final String description;
  final String returnDescription;
  final List<UserFunctionParam> parameters;
  final String bodyCode; // JS body statements (inside function f(...) { ... })

  const UserFunction({
    required this.id,
    required this.name,
    this.description = '',
    this.returnDescription = '',
    this.parameters = const [],
    required this.bodyCode,
  });

  String get signature =>
      '$name(${parameters.map((p) => p.name).join(', ')})';

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'returnDescription': returnDescription,
        'parameters': parameters.map((p) => p.toJson()).toList(),
        'bodyCode': bodyCode,
      };

  factory UserFunction.fromJson(Map<String, dynamic> json) => UserFunction(
        id: json['id'] as String,
        name: json['name'] as String,
        description: json['description'] as String? ?? '',
        returnDescription: json['returnDescription'] as String? ?? '',
        parameters: (json['parameters'] as List<dynamic>? ?? [])
            .map((e) => UserFunctionParam.fromJson(e as Map<String, dynamic>))
            .toList(),
        bodyCode: json['bodyCode'] as String? ?? '',
      );
}

class UserListItem {
  final String label;
  final String value;

  const UserListItem({required this.label, required this.value});

  Map<String, dynamic> toJson() => {'label': label, 'value': value};

  factory UserListItem.fromJson(Map<String, dynamic> json) => UserListItem(
        label: json['label'] as String,
        value: json['value'] as String,
      );
}

class UserDefinedList {
  final String id;
  final String name;
  final List<UserListItem> items;

  const UserDefinedList({
    required this.id,
    required this.name,
    this.items = const [],
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'items': items.map((e) => e.toJson()).toList(),
      };

  factory UserDefinedList.fromJson(Map<String, dynamic> json) =>
      UserDefinedList(
        id: json['id'] as String,
        name: json['name'] as String,
        items: (json['items'] as List<dynamic>? ?? [])
            .map((e) => UserListItem.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}
