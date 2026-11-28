class NoteVersion {
  final String id;
  final DateTime savedAt;
  final String content;

  const NoteVersion({
    required this.id,
    required this.savedAt,
    required this.content,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'savedAt': savedAt.toIso8601String(),
        'content': content,
      };

  factory NoteVersion.fromJson(Map<String, dynamic> json) => NoteVersion(
        id: json['id'] as String,
        savedAt: DateTime.parse(json['savedAt'] as String),
        content: json['content'] as String,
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
  final List<NoteVersion> history;

  const SavedNoteFile({
    required this.id,
    required this.title,
    required this.content,
    this.folderId,
    required this.createdAt,
    required this.updatedAt,
    this.isDeleted = false,
    this.history = const [],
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
    List<NoteVersion>? history,
  }) =>
      SavedNoteFile(
        id: id ?? this.id,
        title: title ?? this.title,
        content: content ?? this.content,
        folderId: clearFolder ? null : (folderId ?? this.folderId),
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        isDeleted: isDeleted ?? this.isDeleted,
        history: history ?? this.history,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'content': content,
        'folderId': folderId,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'isDeleted': isDeleted,
        'history': history.map((v) => v.toJson()).toList(),
      };

  factory SavedNoteFile.fromJson(Map<String, dynamic> json) => SavedNoteFile(
        id: json['id'] as String,
        title: json['title'] as String,
        content: json['content'] as String,
        folderId: json['folderId'] as String?,
        createdAt: DateTime.parse(json['createdAt'] as String),
        updatedAt: DateTime.parse(json['updatedAt'] as String),
        isDeleted: json['isDeleted'] as bool? ?? false,
        history: (json['history'] as List<dynamic>? ?? [])
            .map((e) => NoteVersion.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class DraftNote {
  final String id;
  final String content;
  final DateTime updatedAt;

  const DraftNote({
    required this.id,
    required this.content,
    required this.updatedAt,
  });

  String get previewTitle {
    final first = content
        .split('\n')
        .map((e) => e.trim())
        .firstWhere((e) => e.isNotEmpty, orElse: () => 'Empty Draft');
    return first.length > 40 ? '${first.substring(0, 40)}...' : first;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'content': content,
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory DraftNote.fromJson(Map<String, dynamic> json) => DraftNote(
        id: json['id'] as String,
        content: json['content'] as String,
        updatedAt: DateTime.parse(json['updatedAt'] as String),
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
