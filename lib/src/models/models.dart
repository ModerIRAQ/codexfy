import 'dart:convert';

enum ThreadStatus { active, idle, completed, failed }

enum TimelineEventType {
  userMessage,
  agentMessage,
  toolCall,
  diff,
  approval,
  error,
  system,
}

enum ChangeStatus { proposed, applied, rejected, conflict }

enum ApprovalType { fileWrite, command, gitOperation }

enum ApprovalDecision { pending, allowOnce, allowAlways, denied }

enum DependencyState { ok, missing, unknown }

enum ChatPermissionPreset { readOnly, onRequest, fullAccess }

enum ChatReasoningEffort { none, minimal, low, medium, high, xhigh }

class DependencyCheck {
  const DependencyCheck({
    required this.name,
    required this.state,
    this.version,
    this.message,
    this.resolution,
  });

  final String name;
  final DependencyState state;
  final String? version;
  final String? message;
  final String? resolution;

  bool get isOk => state == DependencyState.ok;

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'state': state.name,
      'version': version,
      'message': message,
      'resolution': resolution,
    };
  }

  factory DependencyCheck.fromJson(Map<String, dynamic> json) {
    return DependencyCheck(
      name: json['name']?.toString() ?? 'unknown',
      state: DependencyState.values.firstWhere(
        (value) => value.name == json['state'],
        orElse: () => DependencyState.unknown,
      ),
      version: json['version']?.toString(),
      message: json['message']?.toString(),
      resolution: json['resolution']?.toString(),
    );
  }
}

class DependencyReport {
  const DependencyReport({
    required this.codex,
    required this.codexAppServer,
    required this.git,
    required this.checkedAt,
  });

  final DependencyCheck codex;
  final DependencyCheck codexAppServer;
  final DependencyCheck git;
  final DateTime checkedAt;

  bool get allGood => codex.isOk && codexAppServer.isOk && git.isOk;

  Map<String, dynamic> toJson() {
    return {
      'codex': codex.toJson(),
      'codexAppServer': codexAppServer.toJson(),
      'git': git.toJson(),
      'checkedAt': checkedAt.toIso8601String(),
    };
  }

  factory DependencyReport.fromJson(Map<String, dynamic> json) {
    return DependencyReport(
      codex: DependencyCheck.fromJson(
        Map<String, dynamic>.from(json['codex'] as Map? ?? {}),
      ),
      codexAppServer: DependencyCheck.fromJson(
        Map<String, dynamic>.from(json['codexAppServer'] as Map? ?? {}),
      ),
      git: DependencyCheck.fromJson(
        Map<String, dynamic>.from(json['git'] as Map? ?? {}),
      ),
      checkedAt:
          DateTime.tryParse(json['checkedAt']?.toString() ?? '') ??
          DateTime.now(),
    );
  }

  factory DependencyReport.empty() {
    final missing = DependencyCheck(
      name: 'unknown',
      state: DependencyState.unknown,
      message: 'Not checked yet',
    );
    return DependencyReport(
      codex: missing,
      codexAppServer: missing,
      git: missing,
      checkedAt: DateTime.now(),
    );
  }
}

class Workspace {
  const Workspace({
    required this.id,
    required this.path,
    required this.createdAt,
    required this.lastActivityAt,
    this.gitBranch,
    this.gitDirty = false,
    this.gitRoot,
    this.lastError,
  });

  final String id;
  final String path;
  final DateTime createdAt;
  final DateTime lastActivityAt;
  final String? gitBranch;
  final bool gitDirty;
  final String? gitRoot;
  final String? lastError;

  Workspace copyWith({
    String? id,
    String? path,
    DateTime? createdAt,
    DateTime? lastActivityAt,
    String? gitBranch,
    bool? gitDirty,
    String? gitRoot,
    String? lastError,
    bool clearGitBranch = false,
    bool clearGitRoot = false,
    bool clearLastError = false,
  }) {
    return Workspace(
      id: id ?? this.id,
      path: path ?? this.path,
      createdAt: createdAt ?? this.createdAt,
      lastActivityAt: lastActivityAt ?? this.lastActivityAt,
      gitBranch: clearGitBranch ? null : (gitBranch ?? this.gitBranch),
      gitDirty: gitDirty ?? this.gitDirty,
      gitRoot: clearGitRoot ? null : (gitRoot ?? this.gitRoot),
      lastError: clearLastError ? null : (lastError ?? this.lastError),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'path': path,
      'createdAt': createdAt.toIso8601String(),
      'lastActivityAt': lastActivityAt.toIso8601String(),
      'gitBranch': gitBranch,
      'gitDirty': gitDirty,
      'gitRoot': gitRoot,
      'lastError': lastError,
    };
  }

  factory Workspace.fromJson(Map<String, dynamic> json) {
    return Workspace(
      id: json['id']?.toString() ?? '',
      path: json['path']?.toString() ?? '',
      createdAt:
          DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
          DateTime.now(),
      lastActivityAt:
          DateTime.tryParse(json['lastActivityAt']?.toString() ?? '') ??
          DateTime.now(),
      gitBranch: json['gitBranch']?.toString(),
      gitDirty: json['gitDirty'] == true,
      gitRoot: json['gitRoot']?.toString(),
      lastError: json['lastError']?.toString(),
    );
  }
}

class ThreadSummary {
  const ThreadSummary({
    required this.id,
    required this.title,
    required this.status,
    required this.updatedAt,
    this.preview,
  });

  final String id;
  final String title;
  final ThreadStatus status;
  final DateTime updatedAt;
  final String? preview;

  ThreadSummary copyWith({
    String? id,
    String? title,
    ThreadStatus? status,
    DateTime? updatedAt,
    String? preview,
    bool clearPreview = false,
  }) {
    return ThreadSummary(
      id: id ?? this.id,
      title: title ?? this.title,
      status: status ?? this.status,
      updatedAt: updatedAt ?? this.updatedAt,
      preview: clearPreview ? null : (preview ?? this.preview),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'status': status.name,
      'updatedAt': updatedAt.toIso8601String(),
      'preview': preview,
    };
  }

  factory ThreadSummary.fromJson(Map<String, dynamic> json) {
    return ThreadSummary(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? 'Untitled Thread',
      status: ThreadStatus.values.firstWhere(
        (value) => value.name == json['status'],
        orElse: () => ThreadStatus.idle,
      ),
      updatedAt:
          DateTime.tryParse(json['updatedAt']?.toString() ?? '') ??
          DateTime.now(),
      preview: json['preview']?.toString(),
    );
  }
}

class TimelineEvent {
  const TimelineEvent({
    required this.id,
    required this.workspaceId,
    required this.threadId,
    required this.type,
    required this.timestamp,
    required this.message,
    this.rawJson,
    this.metadata = const {},
  });

  final String id;
  final String workspaceId;
  final String threadId;
  final TimelineEventType type;
  final DateTime timestamp;
  final String message;
  final String? rawJson;
  final Map<String, dynamic> metadata;

  TimelineEvent copyWith({
    String? id,
    String? workspaceId,
    String? threadId,
    TimelineEventType? type,
    DateTime? timestamp,
    String? message,
    String? rawJson,
    Map<String, dynamic>? metadata,
    bool clearRawJson = false,
  }) {
    return TimelineEvent(
      id: id ?? this.id,
      workspaceId: workspaceId ?? this.workspaceId,
      threadId: threadId ?? this.threadId,
      type: type ?? this.type,
      timestamp: timestamp ?? this.timestamp,
      message: message ?? this.message,
      rawJson: clearRawJson ? null : (rawJson ?? this.rawJson),
      metadata: metadata ?? this.metadata,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'workspaceId': workspaceId,
      'threadId': threadId,
      'type': type.name,
      'timestamp': timestamp.toIso8601String(),
      'message': message,
      'rawJson': rawJson,
      'metadata': metadata,
    };
  }

  factory TimelineEvent.fromJson(Map<String, dynamic> json) {
    return TimelineEvent(
      id: json['id']?.toString() ?? '',
      workspaceId: json['workspaceId']?.toString() ?? '',
      threadId: json['threadId']?.toString() ?? '',
      type: TimelineEventType.values.firstWhere(
        (value) => value.name == json['type'],
        orElse: () => TimelineEventType.system,
      ),
      timestamp:
          DateTime.tryParse(json['timestamp']?.toString() ?? '') ??
          DateTime.now(),
      message: json['message']?.toString() ?? '',
      rawJson: json['rawJson']?.toString(),
      metadata: Map<String, dynamic>.from(json['metadata'] as Map? ?? {}),
    );
  }
}

class ProposedChange {
  const ProposedChange({
    required this.id,
    required this.workspaceId,
    required this.threadId,
    required this.filePath,
    required this.originalContent,
    required this.proposedContent,
    required this.createdAt,
    this.status = ChangeStatus.proposed,
    this.baseContentHash,
    this.appliedAt,
    this.rejectedAt,
    this.conflictReason,
  });

  final String id;
  final String workspaceId;
  final String threadId;
  final String filePath;
  final String originalContent;
  final String proposedContent;
  final DateTime createdAt;
  final ChangeStatus status;
  final String? baseContentHash;
  final DateTime? appliedAt;
  final DateTime? rejectedAt;
  final String? conflictReason;

  ProposedChange copyWith({
    String? id,
    String? workspaceId,
    String? threadId,
    String? filePath,
    String? originalContent,
    String? proposedContent,
    DateTime? createdAt,
    ChangeStatus? status,
    String? baseContentHash,
    DateTime? appliedAt,
    DateTime? rejectedAt,
    String? conflictReason,
    bool clearBaseContentHash = false,
    bool clearAppliedAt = false,
    bool clearRejectedAt = false,
    bool clearConflictReason = false,
  }) {
    return ProposedChange(
      id: id ?? this.id,
      workspaceId: workspaceId ?? this.workspaceId,
      threadId: threadId ?? this.threadId,
      filePath: filePath ?? this.filePath,
      originalContent: originalContent ?? this.originalContent,
      proposedContent: proposedContent ?? this.proposedContent,
      createdAt: createdAt ?? this.createdAt,
      status: status ?? this.status,
      baseContentHash: clearBaseContentHash
          ? null
          : (baseContentHash ?? this.baseContentHash),
      appliedAt: clearAppliedAt ? null : (appliedAt ?? this.appliedAt),
      rejectedAt: clearRejectedAt ? null : (rejectedAt ?? this.rejectedAt),
      conflictReason: clearConflictReason
          ? null
          : (conflictReason ?? this.conflictReason),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'workspaceId': workspaceId,
      'threadId': threadId,
      'filePath': filePath,
      'originalContent': originalContent,
      'proposedContent': proposedContent,
      'createdAt': createdAt.toIso8601String(),
      'status': status.name,
      'baseContentHash': baseContentHash,
      'appliedAt': appliedAt?.toIso8601String(),
      'rejectedAt': rejectedAt?.toIso8601String(),
      'conflictReason': conflictReason,
    };
  }

  factory ProposedChange.fromJson(Map<String, dynamic> json) {
    return ProposedChange(
      id: json['id']?.toString() ?? '',
      workspaceId: json['workspaceId']?.toString() ?? '',
      threadId: json['threadId']?.toString() ?? '',
      filePath: json['filePath']?.toString() ?? '',
      originalContent: json['originalContent']?.toString() ?? '',
      proposedContent: json['proposedContent']?.toString() ?? '',
      createdAt:
          DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
          DateTime.now(),
      status: ChangeStatus.values.firstWhere(
        (value) => value.name == json['status'],
        orElse: () => ChangeStatus.proposed,
      ),
      baseContentHash: json['baseContentHash']?.toString(),
      appliedAt: DateTime.tryParse(json['appliedAt']?.toString() ?? ''),
      rejectedAt: DateTime.tryParse(json['rejectedAt']?.toString() ?? ''),
      conflictReason: json['conflictReason']?.toString(),
    );
  }
}

class ApprovalRequest {
  const ApprovalRequest({
    required this.id,
    required this.workspaceId,
    required this.type,
    required this.target,
    required this.reason,
    required this.createdAt,
    this.status = ApprovalDecision.pending,
    this.metadata = const {},
    this.resolvedAt,
  });

  final String id;
  final String workspaceId;
  final ApprovalType type;
  final String target;
  final String reason;
  final DateTime createdAt;
  final ApprovalDecision status;
  final Map<String, dynamic> metadata;
  final DateTime? resolvedAt;

  ApprovalRequest copyWith({
    String? id,
    String? workspaceId,
    ApprovalType? type,
    String? target,
    String? reason,
    DateTime? createdAt,
    ApprovalDecision? status,
    Map<String, dynamic>? metadata,
    DateTime? resolvedAt,
    bool clearResolvedAt = false,
  }) {
    return ApprovalRequest(
      id: id ?? this.id,
      workspaceId: workspaceId ?? this.workspaceId,
      type: type ?? this.type,
      target: target ?? this.target,
      reason: reason ?? this.reason,
      createdAt: createdAt ?? this.createdAt,
      status: status ?? this.status,
      metadata: metadata ?? this.metadata,
      resolvedAt: clearResolvedAt ? null : (resolvedAt ?? this.resolvedAt),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'workspaceId': workspaceId,
      'type': type.name,
      'target': target,
      'reason': reason,
      'createdAt': createdAt.toIso8601String(),
      'status': status.name,
      'metadata': metadata,
      'resolvedAt': resolvedAt?.toIso8601String(),
    };
  }

  factory ApprovalRequest.fromJson(Map<String, dynamic> json) {
    return ApprovalRequest(
      id: json['id']?.toString() ?? '',
      workspaceId: json['workspaceId']?.toString() ?? '',
      type: ApprovalType.values.firstWhere(
        (value) => value.name == json['type'],
        orElse: () => ApprovalType.command,
      ),
      target: json['target']?.toString() ?? '',
      reason: json['reason']?.toString() ?? '',
      createdAt:
          DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
          DateTime.now(),
      status: ApprovalDecision.values.firstWhere(
        (value) => value.name == json['status'],
        orElse: () => ApprovalDecision.pending,
      ),
      metadata: Map<String, dynamic>.from(json['metadata'] as Map? ?? {}),
      resolvedAt: DateTime.tryParse(json['resolvedAt']?.toString() ?? ''),
    );
  }
}

class UserInputOption {
  const UserInputOption({required this.label, required this.description});

  final String label;
  final String description;

  Map<String, dynamic> toJson() {
    return {'label': label, 'description': description};
  }

  factory UserInputOption.fromJson(Map<String, dynamic> json) {
    return UserInputOption(
      label: json['label']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
    );
  }
}

class UserInputQuestion {
  const UserInputQuestion({
    required this.id,
    required this.header,
    required this.question,
    required this.isOther,
    required this.isSecret,
    required this.options,
  });

  final String id;
  final String header;
  final String question;
  final bool isOther;
  final bool isSecret;
  final List<UserInputOption> options;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'header': header,
      'question': question,
      'isOther': isOther,
      'isSecret': isSecret,
      'options': options.map((option) => option.toJson()).toList(),
    };
  }

  factory UserInputQuestion.fromJson(Map<String, dynamic> json) {
    final optionsRaw = (json['options'] as List? ?? const [])
        .whereType<Map>()
        .map(
          (entry) => UserInputOption.fromJson(Map<String, dynamic>.from(entry)),
        )
        .toList();
    return UserInputQuestion(
      id: json['id']?.toString() ?? '',
      header: json['header']?.toString() ?? '',
      question: json['question']?.toString() ?? '',
      isOther: json['isOther'] == true,
      isSecret: json['isSecret'] == true,
      options: optionsRaw,
    );
  }
}

class UserInputRequest {
  const UserInputRequest({
    required this.id,
    required this.workspaceId,
    required this.threadId,
    required this.turnId,
    required this.itemId,
    required this.requestId,
    required this.requestIdIsNumeric,
    required this.questions,
    required this.createdAt,
  });

  final String id;
  final String workspaceId;
  final String threadId;
  final String turnId;
  final String itemId;
  final String requestId;
  final bool requestIdIsNumeric;
  final List<UserInputQuestion> questions;
  final DateTime createdAt;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'workspaceId': workspaceId,
      'threadId': threadId,
      'turnId': turnId,
      'itemId': itemId,
      'requestId': requestId,
      'requestIdIsNumeric': requestIdIsNumeric,
      'questions': questions.map((question) => question.toJson()).toList(),
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory UserInputRequest.fromJson(Map<String, dynamic> json) {
    final questionsRaw = (json['questions'] as List? ?? const [])
        .whereType<Map>()
        .map(
          (entry) =>
              UserInputQuestion.fromJson(Map<String, dynamic>.from(entry)),
        )
        .toList();
    return UserInputRequest(
      id: json['id']?.toString() ?? '',
      workspaceId: json['workspaceId']?.toString() ?? '',
      threadId: json['threadId']?.toString() ?? '',
      turnId: json['turnId']?.toString() ?? '',
      itemId: json['itemId']?.toString() ?? '',
      requestId: json['requestId']?.toString() ?? '',
      requestIdIsNumeric: json['requestIdIsNumeric'] == true,
      questions: questionsRaw,
      createdAt:
          DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}

class WorkspacePolicy {
  const WorkspacePolicy({
    required this.workspaceId,
    this.readOnlyMode = false,
    this.allowedPaths = const [],
    this.allowedCommands = const [],
    this.updatedAt,
  });

  final String workspaceId;
  final bool readOnlyMode;
  final List<String> allowedPaths;
  final List<String> allowedCommands;
  final DateTime? updatedAt;

  WorkspacePolicy copyWith({
    String? workspaceId,
    bool? readOnlyMode,
    List<String>? allowedPaths,
    List<String>? allowedCommands,
    DateTime? updatedAt,
    bool clearUpdatedAt = false,
  }) {
    return WorkspacePolicy(
      workspaceId: workspaceId ?? this.workspaceId,
      readOnlyMode: readOnlyMode ?? this.readOnlyMode,
      allowedPaths: allowedPaths ?? this.allowedPaths,
      allowedCommands: allowedCommands ?? this.allowedCommands,
      updatedAt: clearUpdatedAt ? null : (updatedAt ?? this.updatedAt),
    );
  }

  bool canWritePath(String relativePath) {
    if (readOnlyMode) {
      return false;
    }
    if (allowedPaths.isEmpty) {
      return true;
    }
    return allowedPaths.any((prefix) => relativePath.startsWith(prefix));
  }

  bool canRunCommand(String command) {
    if (readOnlyMode) {
      return false;
    }
    if (allowedCommands.isEmpty) {
      return false;
    }
    return allowedCommands.any((allowed) => command.trim().startsWith(allowed));
  }

  Map<String, dynamic> toJson() {
    return {
      'workspaceId': workspaceId,
      'readOnlyMode': readOnlyMode,
      'allowedPaths': allowedPaths,
      'allowedCommands': allowedCommands,
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  factory WorkspacePolicy.fromJson(Map<String, dynamic> json) {
    return WorkspacePolicy(
      workspaceId: json['workspaceId']?.toString() ?? '',
      readOnlyMode: json['readOnlyMode'] == true,
      allowedPaths: (json['allowedPaths'] as List? ?? [])
          .map((e) => e.toString())
          .toList(),
      allowedCommands: (json['allowedCommands'] as List? ?? [])
          .map((e) => e.toString())
          .toList(),
      updatedAt: DateTime.tryParse(json['updatedAt']?.toString() ?? ''),
    );
  }

  factory WorkspacePolicy.defaultFor(String workspaceId) {
    return WorkspacePolicy(workspaceId: workspaceId);
  }
}

class GitSnapshot {
  const GitSnapshot({
    required this.workspaceId,
    required this.checkedAt,
    this.branch,
    this.gitRoot,
    this.isRepo = false,
    this.staged = const [],
    this.unstaged = const [],
    this.untracked = const [],
    this.error,
  });

  final String workspaceId;
  final DateTime checkedAt;
  final String? branch;
  final String? gitRoot;
  final bool isRepo;
  final List<String> staged;
  final List<String> unstaged;
  final List<String> untracked;
  final String? error;

  bool get isDirty =>
      staged.isNotEmpty || unstaged.isNotEmpty || untracked.isNotEmpty;

  GitSnapshot copyWith({
    String? workspaceId,
    DateTime? checkedAt,
    String? branch,
    String? gitRoot,
    bool? isRepo,
    List<String>? staged,
    List<String>? unstaged,
    List<String>? untracked,
    String? error,
    bool clearBranch = false,
    bool clearGitRoot = false,
    bool clearError = false,
  }) {
    return GitSnapshot(
      workspaceId: workspaceId ?? this.workspaceId,
      checkedAt: checkedAt ?? this.checkedAt,
      branch: clearBranch ? null : (branch ?? this.branch),
      gitRoot: clearGitRoot ? null : (gitRoot ?? this.gitRoot),
      isRepo: isRepo ?? this.isRepo,
      staged: staged ?? this.staged,
      unstaged: unstaged ?? this.unstaged,
      untracked: untracked ?? this.untracked,
      error: clearError ? null : (error ?? this.error),
    );
  }

  List<String> get allChanged =>
      {...staged, ...unstaged, ...untracked}.toList();

  Map<String, dynamic> toJson() {
    return {
      'workspaceId': workspaceId,
      'checkedAt': checkedAt.toIso8601String(),
      'branch': branch,
      'gitRoot': gitRoot,
      'isRepo': isRepo,
      'staged': staged,
      'unstaged': unstaged,
      'untracked': untracked,
      'error': error,
    };
  }

  factory GitSnapshot.fromJson(Map<String, dynamic> json) {
    return GitSnapshot(
      workspaceId: json['workspaceId']?.toString() ?? '',
      checkedAt:
          DateTime.tryParse(json['checkedAt']?.toString() ?? '') ??
          DateTime.now(),
      branch: json['branch']?.toString(),
      gitRoot: json['gitRoot']?.toString(),
      isRepo: json['isRepo'] == true,
      staged: (json['staged'] as List? ?? []).map((e) => e.toString()).toList(),
      unstaged: (json['unstaged'] as List? ?? [])
          .map((e) => e.toString())
          .toList(),
      untracked: (json['untracked'] as List? ?? [])
          .map((e) => e.toString())
          .toList(),
      error: json['error']?.toString(),
    );
  }

  factory GitSnapshot.empty(String workspaceId) {
    return GitSnapshot(workspaceId: workspaceId, checkedAt: DateTime.now());
  }
}

class AuditEntry {
  const AuditEntry({
    required this.id,
    required this.workspaceId,
    required this.timestamp,
    required this.action,
    required this.details,
  });

  final String id;
  final String workspaceId;
  final DateTime timestamp;
  final String action;
  final String details;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'workspaceId': workspaceId,
      'timestamp': timestamp.toIso8601String(),
      'action': action,
      'details': details,
    };
  }

  factory AuditEntry.fromJson(Map<String, dynamic> json) {
    return AuditEntry(
      id: json['id']?.toString() ?? '',
      workspaceId: json['workspaceId']?.toString() ?? '',
      timestamp:
          DateTime.tryParse(json['timestamp']?.toString() ?? '') ??
          DateTime.now(),
      action: json['action']?.toString() ?? '',
      details: json['details']?.toString() ?? '',
    );
  }
}

class AppSettings {
  const AppSettings({
    this.codexExecutablePath,
    this.showRawProtocol = false,
    this.timelineSearch = '',
    this.selectedFilter,
    this.planMode = false,
    this.model = 'gpt-5.3-codex',
    this.reasoningEffort = ChatReasoningEffort.xhigh,
    this.permissionPreset = ChatPermissionPreset.onRequest,
  });

  final String? codexExecutablePath;
  final bool showRawProtocol;
  final String timelineSearch;
  final TimelineEventType? selectedFilter;
  final bool planMode;
  final String model;
  final ChatReasoningEffort reasoningEffort;
  final ChatPermissionPreset permissionPreset;

  AppSettings copyWith({
    String? codexExecutablePath,
    bool? showRawProtocol,
    String? timelineSearch,
    TimelineEventType? selectedFilter,
    bool? planMode,
    String? model,
    ChatReasoningEffort? reasoningEffort,
    ChatPermissionPreset? permissionPreset,
    bool clearCodexExecutablePath = false,
    bool clearSelectedFilter = false,
  }) {
    return AppSettings(
      codexExecutablePath: clearCodexExecutablePath
          ? null
          : (codexExecutablePath ?? this.codexExecutablePath),
      showRawProtocol: showRawProtocol ?? this.showRawProtocol,
      timelineSearch: timelineSearch ?? this.timelineSearch,
      selectedFilter: clearSelectedFilter
          ? null
          : (selectedFilter ?? this.selectedFilter),
      planMode: planMode ?? this.planMode,
      model: model ?? this.model,
      reasoningEffort: reasoningEffort ?? this.reasoningEffort,
      permissionPreset: permissionPreset ?? this.permissionPreset,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'codexExecutablePath': codexExecutablePath,
      'showRawProtocol': showRawProtocol,
      'timelineSearch': timelineSearch,
      'selectedFilter': selectedFilter?.name,
      'planMode': planMode,
      'model': model,
      'reasoningEffort': reasoningEffort.name,
      'permissionPreset': permissionPreset.name,
    };
  }

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final selectedFilterName = json['selectedFilter']?.toString();
    TimelineEventType? selectedFilter;
    if (selectedFilterName != null && selectedFilterName.isNotEmpty) {
      for (final value in TimelineEventType.values) {
        if (value.name == selectedFilterName) {
          selectedFilter = value;
          break;
        }
      }
    }
    final reasoningEffortName = json['reasoningEffort']?.toString();
    final reasoningEffort = ChatReasoningEffort.values.firstWhere(
      (value) => value.name == reasoningEffortName,
      orElse: () => ChatReasoningEffort.xhigh,
    );
    final permissionPresetName = json['permissionPreset']?.toString();
    final permissionPreset = ChatPermissionPreset.values.firstWhere(
      (value) => value.name == permissionPresetName,
      orElse: () => ChatPermissionPreset.onRequest,
    );

    return AppSettings(
      codexExecutablePath: json['codexExecutablePath']?.toString(),
      showRawProtocol: json['showRawProtocol'] == true,
      timelineSearch: json['timelineSearch']?.toString() ?? '',
      selectedFilter: selectedFilter,
      planMode: json['planMode'] == true,
      model: json['model']?.toString().trim().isNotEmpty == true
          ? json['model'].toString()
          : 'gpt-5.3-codex',
      reasoningEffort: reasoningEffort,
      permissionPreset: permissionPreset,
    );
  }
}

class PersistedState {
  const PersistedState({
    required this.workspaces,
    required this.policies,
    required this.threadsByWorkspace,
    required this.timelineByThread,
    required this.proposedChanges,
    required this.approvals,
    required this.auditEntries,
    required this.gitSnapshots,
    required this.settings,
  });

  final List<Workspace> workspaces;
  final List<WorkspacePolicy> policies;
  final Map<String, List<ThreadSummary>> threadsByWorkspace;
  final Map<String, List<TimelineEvent>> timelineByThread;
  final List<ProposedChange> proposedChanges;
  final List<ApprovalRequest> approvals;
  final List<AuditEntry> auditEntries;
  final List<GitSnapshot> gitSnapshots;
  final AppSettings settings;

  factory PersistedState.empty() {
    return const PersistedState(
      workspaces: [],
      policies: [],
      threadsByWorkspace: {},
      timelineByThread: {},
      proposedChanges: [],
      approvals: [],
      auditEntries: [],
      gitSnapshots: [],
      settings: AppSettings(),
    );
  }
}

String encodeJson(Map<String, dynamic> value) => jsonEncode(value);
