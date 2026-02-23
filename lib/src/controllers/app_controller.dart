import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../config/protocol_manifest.dart';
import '../models/models.dart';
import '../services/codex_process_service.dart';
import '../services/doctor_service.dart';
import '../services/git_service.dart';
import '../services/logging_service.dart';
import '../services/persistence_service.dart';
import '../services/security_service.dart';

final appControllerProvider = StateNotifierProvider<AppController, AppState>((
  ref,
) {
  final controller = AppController(
    persistence: PersistenceService(),
    logging: LoggingService(),
    doctor: const DoctorService(),
    git: const GitService(),
    security: SecurityService(),
  );
  unawaited(controller.initialize());
  ref.onDispose(controller.dispose);
  return controller;
});

class AppState {
  const AppState({
    required this.initializing,
    required this.loading,
    required this.doctorRunning,
    required this.sendingMessage,
    required this.exportingDiagnostics,
    required this.dependencyReport,
    required this.workspaces,
    required this.selectedWorkspaceId,
    required this.threadsByWorkspace,
    required this.archivedThreadsByWorkspace,
    required this.selectedThreadId,
    required this.timelineByThread,
    required this.proposedChanges,
    required this.approvals,
    required this.userInputRequests,
    required this.policiesByWorkspace,
    required this.gitSnapshotsByWorkspace,
    required this.modelsByWorkspace,
    required this.settings,
    required this.rawProtocolLines,
    required this.codexStatusByWorkspace,
    required this.auditEntries,
    required this.lastError,
    required this.statusMessage,
    required this.selectedGitDiffFile,
    required this.gitDiffPreview,
    required this.activeTurnIdByThread,
    required this.hasStoredSecret,
  });

  final bool initializing;
  final bool loading;
  final bool doctorRunning;
  final bool sendingMessage;
  final bool exportingDiagnostics;
  final DependencyReport dependencyReport;
  final List<Workspace> workspaces;
  final String? selectedWorkspaceId;
  final Map<String, List<ThreadSummary>> threadsByWorkspace;
  final Map<String, List<ThreadSummary>> archivedThreadsByWorkspace;
  final String? selectedThreadId;
  final Map<String, List<TimelineEvent>> timelineByThread;
  final List<ProposedChange> proposedChanges;
  final List<ApprovalRequest> approvals;
  final List<UserInputRequest> userInputRequests;
  final Map<String, WorkspacePolicy> policiesByWorkspace;
  final Map<String, GitSnapshot> gitSnapshotsByWorkspace;
  final Map<String, List<String>> modelsByWorkspace;
  final AppSettings settings;
  final List<String> rawProtocolLines;
  final Map<String, CodexSessionStatus> codexStatusByWorkspace;
  final List<AuditEntry> auditEntries;
  final String? lastError;
  final String? statusMessage;
  final String? selectedGitDiffFile;
  final String? gitDiffPreview;
  final Map<String, String> activeTurnIdByThread;
  final bool hasStoredSecret;

  Workspace? get selectedWorkspace {
    final selectedId = selectedWorkspaceId;
    if (selectedId == null) {
      return null;
    }
    for (final workspace in workspaces) {
      if (workspace.id == selectedId) {
        return workspace;
      }
    }
    return null;
  }

  List<ThreadSummary> get selectedWorkspaceThreads {
    final workspaceId = selectedWorkspaceId;
    if (workspaceId == null) {
      return const [];
    }
    return threadsByWorkspace[workspaceId] ?? const [];
  }

  List<ThreadSummary> get selectedWorkspaceArchivedThreads {
    final workspaceId = selectedWorkspaceId;
    if (workspaceId == null) {
      return const [];
    }
    return archivedThreadsByWorkspace[workspaceId] ?? const [];
  }

  List<TimelineEvent> timelineForThread(String workspaceId, String threadId) {
    return timelineByThread[_timelineKey(workspaceId, threadId)] ?? const [];
  }

  List<TimelineEvent> get selectedTimeline {
    final workspaceId = selectedWorkspaceId;
    final threadId = selectedThreadId;
    if (workspaceId == null || threadId == null) {
      return const [];
    }
    return timelineForThread(workspaceId, threadId);
  }

  List<ProposedChange> get selectedWorkspaceChanges {
    final workspaceId = selectedWorkspaceId;
    if (workspaceId == null) {
      return const [];
    }
    return proposedChanges
        .where((change) => change.workspaceId == workspaceId)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  List<ApprovalRequest> get pendingApprovals {
    final workspaceId = selectedWorkspaceId;
    return approvals
        .where(
          (approval) =>
              approval.status == ApprovalDecision.pending &&
              (workspaceId == null || approval.workspaceId == workspaceId),
        )
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  List<UserInputRequest> get pendingUserInputRequests {
    final workspaceId = selectedWorkspaceId;
    return userInputRequests
        .where(
          (request) =>
              workspaceId == null || request.workspaceId == workspaceId,
        )
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  AppState copyWith({
    bool? initializing,
    bool? loading,
    bool? doctorRunning,
    bool? sendingMessage,
    bool? exportingDiagnostics,
    DependencyReport? dependencyReport,
    List<Workspace>? workspaces,
    String? selectedWorkspaceId,
    bool clearSelectedWorkspaceId = false,
    Map<String, List<ThreadSummary>>? threadsByWorkspace,
    Map<String, List<ThreadSummary>>? archivedThreadsByWorkspace,
    String? selectedThreadId,
    bool clearSelectedThreadId = false,
    Map<String, List<TimelineEvent>>? timelineByThread,
    List<ProposedChange>? proposedChanges,
    List<ApprovalRequest>? approvals,
    List<UserInputRequest>? userInputRequests,
    Map<String, WorkspacePolicy>? policiesByWorkspace,
    Map<String, GitSnapshot>? gitSnapshotsByWorkspace,
    Map<String, List<String>>? modelsByWorkspace,
    AppSettings? settings,
    List<String>? rawProtocolLines,
    Map<String, CodexSessionStatus>? codexStatusByWorkspace,
    List<AuditEntry>? auditEntries,
    String? lastError,
    bool clearLastError = false,
    String? statusMessage,
    bool clearStatusMessage = false,
    String? selectedGitDiffFile,
    bool clearSelectedGitDiffFile = false,
    String? gitDiffPreview,
    bool clearGitDiffPreview = false,
    Map<String, String>? activeTurnIdByThread,
    bool? hasStoredSecret,
  }) {
    return AppState(
      initializing: initializing ?? this.initializing,
      loading: loading ?? this.loading,
      doctorRunning: doctorRunning ?? this.doctorRunning,
      sendingMessage: sendingMessage ?? this.sendingMessage,
      exportingDiagnostics: exportingDiagnostics ?? this.exportingDiagnostics,
      dependencyReport: dependencyReport ?? this.dependencyReport,
      workspaces: workspaces ?? this.workspaces,
      selectedWorkspaceId: clearSelectedWorkspaceId
          ? null
          : (selectedWorkspaceId ?? this.selectedWorkspaceId),
      threadsByWorkspace: threadsByWorkspace ?? this.threadsByWorkspace,
      archivedThreadsByWorkspace:
          archivedThreadsByWorkspace ?? this.archivedThreadsByWorkspace,
      selectedThreadId: clearSelectedThreadId
          ? null
          : (selectedThreadId ?? this.selectedThreadId),
      timelineByThread: timelineByThread ?? this.timelineByThread,
      proposedChanges: proposedChanges ?? this.proposedChanges,
      approvals: approvals ?? this.approvals,
      userInputRequests: userInputRequests ?? this.userInputRequests,
      policiesByWorkspace: policiesByWorkspace ?? this.policiesByWorkspace,
      gitSnapshotsByWorkspace:
          gitSnapshotsByWorkspace ?? this.gitSnapshotsByWorkspace,
      modelsByWorkspace: modelsByWorkspace ?? this.modelsByWorkspace,
      settings: settings ?? this.settings,
      rawProtocolLines: rawProtocolLines ?? this.rawProtocolLines,
      codexStatusByWorkspace:
          codexStatusByWorkspace ?? this.codexStatusByWorkspace,
      auditEntries: auditEntries ?? this.auditEntries,
      lastError: clearLastError ? null : (lastError ?? this.lastError),
      statusMessage: clearStatusMessage
          ? null
          : (statusMessage ?? this.statusMessage),
      selectedGitDiffFile: clearSelectedGitDiffFile
          ? null
          : (selectedGitDiffFile ?? this.selectedGitDiffFile),
      gitDiffPreview: clearGitDiffPreview
          ? null
          : (gitDiffPreview ?? this.gitDiffPreview),
      activeTurnIdByThread: activeTurnIdByThread ?? this.activeTurnIdByThread,
      hasStoredSecret: hasStoredSecret ?? this.hasStoredSecret,
    );
  }

  factory AppState.initial() {
    return AppState(
      initializing: true,
      loading: false,
      doctorRunning: false,
      sendingMessage: false,
      exportingDiagnostics: false,
      dependencyReport: DependencyReport.empty(),
      workspaces: const [],
      selectedWorkspaceId: null,
      threadsByWorkspace: const {},
      archivedThreadsByWorkspace: const {},
      selectedThreadId: null,
      timelineByThread: const {},
      proposedChanges: const [],
      approvals: const [],
      userInputRequests: const [],
      policiesByWorkspace: const {},
      gitSnapshotsByWorkspace: const {},
      modelsByWorkspace: const {},
      settings: const AppSettings(),
      rawProtocolLines: const [],
      codexStatusByWorkspace: const {},
      auditEntries: const [],
      lastError: null,
      statusMessage: null,
      selectedGitDiffFile: null,
      gitDiffPreview: null,
      activeTurnIdByThread: const {},
      hasStoredSecret: false,
    );
  }
}

class AppController extends StateNotifier<AppState> {
  static const int _maxTimelineEventsPerThread = 400;
  static const Duration _timelinePersistDebounce = Duration(milliseconds: 600);
  static const Duration _workspacePersistDebounce = Duration(seconds: 2);

  AppController({
    required PersistenceService persistence,
    required LoggingService logging,
    required DoctorService doctor,
    required GitService git,
    required SecurityService security,
  }) : _persistence = persistence,
       _logging = logging,
       _doctor = doctor,
       _git = git,
       _security = security,
       _uuid = const Uuid(),
       super(AppState.initial()) {
    _supervisor = CodexProcessSupervisor(_logging);
  }

  final PersistenceService _persistence;
  final LoggingService _logging;
  final DoctorService _doctor;
  final GitService _git;
  final SecurityService _security;
  final Uuid _uuid;

  late final CodexProcessSupervisor _supervisor;
  final Map<String, Completer<ApprovalDecision>> _approvalCompleters = {};
  final Map<String, String> _latestBackupByFile = {};
  final Map<String, List<String>> _fileChangePathsByItem = {};
  final Set<String> _unknownMethodsLogged = <String>{};

  StreamSubscription<CodexServerEvent>? _eventSubscription;
  StreamSubscription<CodexSessionStatus>? _statusSubscription;
  StreamSubscription<String>? _protocolSubscription;
  final List<String> _protocolBuffer = [];
  Timer? _protocolFlushTimer;
  Timer? _timelinePersistTimer;
  Timer? _workspacePersistTimer;
  bool _timelinePersistPending = false;
  bool _workspacePersistPending = false;

  Future<void> initialize() async {
    try {
      await _persistence.initialize();
      await _logging.initialize();

      final loaded = await _persistence.loadState();
      final policiesMap = <String, WorkspacePolicy>{
        for (final policy in loaded.policies) policy.workspaceId: policy,
      };
      final gitMap = <String, GitSnapshot>{
        for (final snapshot in loaded.gitSnapshots)
          snapshot.workspaceId: snapshot,
      };

      final selectedWorkspaceId = loaded.workspaces.isNotEmpty
          ? loaded.workspaces.first.id
          : null;
      final initialThreads = selectedWorkspaceId == null
          ? const <ThreadSummary>[]
          : loaded.threadsByWorkspace[selectedWorkspaceId] ?? const [];

      state = state.copyWith(
        initializing: false,
        workspaces: loaded.workspaces,
        selectedWorkspaceId: selectedWorkspaceId,
        threadsByWorkspace: loaded.threadsByWorkspace,
        selectedThreadId: initialThreads.isNotEmpty
            ? initialThreads.first.id
            : null,
        timelineByThread: loaded.timelineByThread,
        proposedChanges: loaded.proposedChanges,
        approvals: loaded.approvals,
        policiesByWorkspace: policiesMap,
        gitSnapshotsByWorkspace: gitMap,
        settings: loaded.settings,
        auditEntries: loaded.auditEntries,
        rawProtocolLines: _logging.recentProtocolLines,
        clearLastError: true,
      );

      final token = await _security.readCodexToken();
      state = state.copyWith(
        hasStoredSecret: token != null && token.isNotEmpty,
      );

      _eventSubscription = _supervisor.events.listen(_handleServerEvent);
      _statusSubscription = _supervisor.statuses.listen((status) {
        final updated = Map<String, CodexSessionStatus>.from(
          state.codexStatusByWorkspace,
        )..[status.workspaceId] = status;
        state = state.copyWith(codexStatusByWorkspace: updated);
      });
      _protocolSubscription = _logging.protocolStream.listen((line) {
        _protocolBuffer.add(line);
        _protocolFlushTimer ??= Timer(const Duration(milliseconds: 500), () {
          _protocolFlushTimer = null;
          if (_protocolBuffer.isEmpty) return;
          final lines = [...state.rawProtocolLines, ..._protocolBuffer];
          _protocolBuffer.clear();
          if (lines.length > 1200) {
            lines.removeRange(0, lines.length - 1200);
          }
          state = state.copyWith(rawProtocolLines: lines);
        });
      });

      unawaited(runDoctor());

      for (final workspace in state.workspaces) {
        await _ensurePolicy(workspace.id);
      }

      final selectedWorkspace = state.selectedWorkspace;
      if (selectedWorkspace != null) {
        await _hydrateWorkspace(selectedWorkspace, loadThreadList: true);
      }
      unawaited(
        _warmUpRemainingWorkspaces(skipWorkspaceId: selectedWorkspace?.id),
      );
    } catch (error, stackTrace) {
      await _logging.logError(
        'App initialization failed.',
        error: error,
        stackTrace: stackTrace,
      );
      state = state.copyWith(initializing: false, lastError: error.toString());
    }
  }

  Future<void> runDoctor() async {
    state = state.copyWith(doctorRunning: true, clearLastError: true);
    try {
      final report = await _doctor.runChecks(
        codexExecutablePath: state.settings.codexExecutablePath,
      );
      state = state.copyWith(dependencyReport: report, doctorRunning: false);
      await _logging.logApp(
        'Doctor check completed. allGood=${report.allGood}',
      );
    } catch (error, stackTrace) {
      await _logging.logError(
        'Doctor check failed',
        error: error,
        stackTrace: stackTrace,
      );
      state = state.copyWith(doctorRunning: false, lastError: error.toString());
    }
  }

  Future<void> pickAndAddWorkspace() async {
    final selectedDirectory = await FilePicker.platform.getDirectoryPath();
    if (selectedDirectory == null || selectedDirectory.trim().isEmpty) {
      return;
    }
    await addWorkspace(selectedDirectory);
  }

  Future<void> addWorkspace(String workspacePath) async {
    final normalized = p.normalize(workspacePath);
    final exists = await Directory(normalized).exists();
    if (!exists) {
      state = state.copyWith(
        lastError: 'Workspace path not found: $normalized',
      );
      return;
    }
    if (state.workspaces.any((workspace) => workspace.path == normalized)) {
      state = state.copyWith(
        statusMessage: 'Workspace already exists: $normalized',
      );
      return;
    }

    final workspace = Workspace(
      id: _uuid.v4(),
      path: normalized,
      createdAt: DateTime.now(),
      lastActivityAt: DateTime.now(),
    );

    final workspaces = [...state.workspaces, workspace];
    state = state.copyWith(
      workspaces: workspaces,
      selectedWorkspaceId: workspace.id,
      clearSelectedThreadId: true,
      statusMessage: 'Workspace added: $normalized',
      clearLastError: true,
    );

    await _persistWorkspaces();
    await _ensurePolicy(workspace.id);
    await _hydrateWorkspace(workspace, loadThreadList: true);
  }

  Future<void> removeWorkspace(String workspaceId) async {
    final workspace = state.workspaces
        .where((candidate) => candidate.id == workspaceId)
        .firstOrNull;

    if (workspace == null) {
      return;
    }

    await _supervisor.stopForWorkspace(workspaceId);

    final remaining = state.workspaces
        .where((item) => item.id != workspaceId)
        .toList();

    final threadsByWorkspace = Map<String, List<ThreadSummary>>.from(
      state.threadsByWorkspace,
    )..remove(workspaceId);

    final archivedThreadsByWorkspace = Map<String, List<ThreadSummary>>.from(
      state.archivedThreadsByWorkspace,
    )..remove(workspaceId);

    final timelineByThread = Map<String, List<TimelineEvent>>.from(
      state.timelineByThread,
    )..removeWhere((key, _) => key.startsWith('$workspaceId::'));

    final policies = Map<String, WorkspacePolicy>.from(
      state.policiesByWorkspace,
    )..remove(workspaceId);

    final gitSnapshots = Map<String, GitSnapshot>.from(
      state.gitSnapshotsByWorkspace,
    )..remove(workspaceId);
    final modelsByWorkspace = Map<String, List<String>>.from(
      state.modelsByWorkspace,
    )..remove(workspaceId);

    final approvals = state.approvals
        .where((approval) => approval.workspaceId != workspaceId)
        .toList();

    final userInputRequests = state.userInputRequests
        .where((request) => request.workspaceId != workspaceId)
        .toList();

    final changes = state.proposedChanges
        .where((change) => change.workspaceId != workspaceId)
        .toList();

    final audits = state.auditEntries
        .where((entry) => entry.workspaceId != workspaceId)
        .toList();

    final activeTurnIdByThread = Map<String, String>.from(
      state.activeTurnIdByThread,
    )..removeWhere((key, _) => key.startsWith('$workspaceId::'));
    _fileChangePathsByItem.removeWhere(
      (key, _) => key.startsWith('$workspaceId::'),
    );

    final selectedWorkspaceId = state.selectedWorkspaceId == workspaceId
        ? (remaining.isNotEmpty ? remaining.first.id : null)
        : state.selectedWorkspaceId;

    final nextThreads = selectedWorkspaceId == null
        ? const <ThreadSummary>[]
        : threadsByWorkspace[selectedWorkspaceId] ?? const [];

    state = state.copyWith(
      workspaces: remaining,
      threadsByWorkspace: threadsByWorkspace,
      archivedThreadsByWorkspace: archivedThreadsByWorkspace,
      timelineByThread: timelineByThread,
      policiesByWorkspace: policies,
      gitSnapshotsByWorkspace: gitSnapshots,
      modelsByWorkspace: modelsByWorkspace,
      approvals: approvals,
      userInputRequests: userInputRequests,
      proposedChanges: changes,
      auditEntries: audits,
      activeTurnIdByThread: activeTurnIdByThread,
      selectedWorkspaceId: selectedWorkspaceId,
      selectedThreadId: nextThreads.isNotEmpty ? nextThreads.first.id : null,
      statusMessage: 'Removed workspace: ${workspace.path}',
      clearLastError: true,
    );

    await _persistAll();
    if (selectedWorkspaceId != null) {
      await loadThreads(selectedWorkspaceId);
    }
  }

  Future<void> selectWorkspace(String workspaceId) async {
    if (!state.workspaces.any((workspace) => workspace.id == workspaceId)) {
      return;
    }

    final selectedThreads = state.threadsByWorkspace[workspaceId] ?? const [];
    state = state.copyWith(
      selectedWorkspaceId: workspaceId,
      selectedThreadId: selectedThreads.isNotEmpty
          ? selectedThreads.first.id
          : null,
      clearLastError: true,
      clearStatusMessage: true,
    );

    final workspace = state.selectedWorkspace;
    if (workspace == null) {
      return;
    }
    try {
      await _hydrateWorkspace(workspace, loadThreadList: true);
    } catch (error, stackTrace) {
      await _logging.logError(
        'Failed to select workspace $workspaceId',
        error: error,
        stackTrace: stackTrace,
      );
      state = state.copyWith(lastError: error.toString());
    }
  }

  Future<void> loadThreads(String workspaceId) async {
    final workspace = state.workspaces
        .where((candidate) => candidate.id == workspaceId)
        .firstOrNull;
    if (workspace == null) {
      return;
    }
    if (!await Directory(workspace.path).exists()) {
      await _markWorkspaceUnavailable(
        workspaceId,
        'Workspace path not found: ${workspace.path}',
      );
      return;
    }

    try {
      final response = await _supervisor.sendRequest(
        workspaceId: workspaceId,
        method: 'thread/list',
        params: {
          'sourceKinds': ['cli', 'vscode', 'subAgentThreadSpawn'],
        },
      );
      final threads = _parseThreadList(
        response,
        workspacePath: workspace.path,
      ).toList();
      if (threads.isEmpty) {
        await _logging.logApp('thread/list returned empty for $workspaceId');
      }

      final updated = Map<String, List<ThreadSummary>>.from(
        state.threadsByWorkspace,
      )..[workspaceId] = threads;
      final selectedThread =
          threads.any((thread) => thread.id == state.selectedThreadId)
          ? state.selectedThreadId
          : (threads.isNotEmpty ? threads.first.id : null);

      state = state.copyWith(
        threadsByWorkspace: updated,
        selectedThreadId: selectedThread,
        clearLastError: true,
      );
      await _persistThreads();

      if (selectedThread != null) {
        await resumeThread(selectedThread, workspaceId: workspaceId);
      }

      await loadArchivedThreads(workspaceId);
    } catch (error, stackTrace) {
      await _logging.logError(
        'thread/list failed for workspace $workspaceId',
        error: error,
        stackTrace: stackTrace,
      );
      state = state.copyWith(lastError: error.toString());
    }
  }

  Future<void> loadArchivedThreads(String workspaceId) async {
    final workspace = state.workspaces
        .where((candidate) => candidate.id == workspaceId)
        .firstOrNull;
    if (workspace == null) {
      return;
    }
    if (!await Directory(workspace.path).exists()) {
      return;
    }

    try {
      final response = await _supervisor.sendRequest(
        workspaceId: workspaceId,
        method: 'thread/list',
        params: {
          'archived': true,
          'sourceKinds': ['cli', 'vscode', 'subAgentThreadSpawn'],
        },
      );
      final threads = _parseThreadList(
        response,
        workspacePath: workspace.path,
      ).toList();
      final updated = Map<String, List<ThreadSummary>>.from(
        state.archivedThreadsByWorkspace,
      )..[workspaceId] = threads;
      state = state.copyWith(archivedThreadsByWorkspace: updated);
    } catch (error, stackTrace) {
      await _logging.logError(
        'archived thread/list failed for workspace $workspaceId',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> loadAvailableModels(String workspaceId) async {
    final workspace = state.workspaces
        .where((candidate) => candidate.id == workspaceId)
        .firstOrNull;
    if (workspace == null) {
      return;
    }
    if (!await Directory(workspace.path).exists()) {
      return;
    }
    try {
      final response = await _supervisor.sendRequest(
        workspaceId: workspaceId,
        method: 'model/list',
        params: const {},
      );
      final result = Map<String, dynamic>.from(
        response['result'] as Map? ?? const {},
      );
      final data = (result['data'] as List? ?? const [])
          .whereType<Map>()
          .map((entry) => Map<String, dynamic>.from(entry))
          .toList();
      final parsed = data
          .map(
            (entry) =>
                entry['model']?.toString().trim() ??
                entry['id']?.toString().trim() ??
                '',
          )
          .where((model) => model.isNotEmpty)
          .toList();
      if (parsed.isEmpty) {
        return;
      }
      final unique = <String>[];
      final seen = <String>{};
      for (final model in parsed) {
        if (seen.add(model)) {
          unique.add(model);
        }
      }
      final updated = Map<String, List<String>>.from(state.modelsByWorkspace)
        ..[workspaceId] = unique;
      state = state.copyWith(modelsByWorkspace: updated);
    } catch (error, stackTrace) {
      await _logging.logError(
        'model/list failed for workspace $workspaceId',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> forkThread(String threadId) async {
    final workspaceId = state.selectedWorkspaceId;
    if (workspaceId == null) {
      return;
    }

    try {
      final response = await _supervisor.sendRequest(
        workspaceId: workspaceId,
        method: 'thread/fork',
        params: {'threadId': threadId},
      );
      final result = Map<String, dynamic>.from(
        response['result'] as Map? ?? const {},
      );
      final forkedThread = Map<String, dynamic>.from(
        result['thread'] as Map? ?? result,
      );
      final newThreadId =
          forkedThread['id']?.toString() ??
          result['threadId']?.toString() ??
          result['thread_id']?.toString();
      if (newThreadId != null && newThreadId.isNotEmpty) {
        await loadThreads(workspaceId);
        state = state.copyWith(selectedThreadId: newThreadId);
        await resumeThread(newThreadId);
      } else {
        await loadThreads(workspaceId);
      }
      state = state.copyWith(statusMessage: 'Thread forked.');
      await _addAudit(workspaceId, 'thread_fork', 'Forked thread: $threadId');
    } catch (error, stackTrace) {
      await _logging.logError(
        'thread/fork failed for $threadId',
        error: error,
        stackTrace: stackTrace,
      );
      state = state.copyWith(lastError: error.toString());
    }
  }

  Future<void> archiveThread(String threadId) async {
    final workspaceId = state.selectedWorkspaceId;
    if (workspaceId == null) {
      return;
    }

    try {
      await _supervisor.sendRequest(
        workspaceId: workspaceId,
        method: 'thread/archive',
        params: {'threadId': threadId},
      );
      await _addAudit(
        workspaceId,
        'thread_archive',
        'Archived thread: $threadId',
      );
      await loadThreads(workspaceId);
      await loadArchivedThreads(workspaceId);
      state = state.copyWith(statusMessage: 'Thread archived.');
    } catch (error, stackTrace) {
      await _logging.logError(
        'thread/archive failed for $threadId',
        error: error,
        stackTrace: stackTrace,
      );
      state = state.copyWith(lastError: error.toString());
    }
  }

  Future<void> unarchiveThread(String threadId) async {
    final workspaceId = state.selectedWorkspaceId;
    if (workspaceId == null) {
      return;
    }

    try {
      await _supervisor.sendRequest(
        workspaceId: workspaceId,
        method: 'thread/unarchive',
        params: {'threadId': threadId},
      );
      await _addAudit(
        workspaceId,
        'thread_unarchive',
        'Unarchived thread: $threadId',
      );
      await loadThreads(workspaceId);
      await loadArchivedThreads(workspaceId);
      state = state.copyWith(
        selectedThreadId: threadId,
        statusMessage: 'Thread unarchived.',
      );
      await resumeThread(threadId);
    } catch (error, stackTrace) {
      await _logging.logError(
        'thread/unarchive failed for $threadId',
        error: error,
        stackTrace: stackTrace,
      );
      state = state.copyWith(lastError: error.toString());
    }
  }

  Future<void> interruptTurn() async {
    final workspaceId = state.selectedWorkspaceId;
    final threadId = state.selectedThreadId;
    if (workspaceId == null || threadId == null) {
      return;
    }
    final key = _timelineKey(workspaceId, threadId);
    final turnId = state.activeTurnIdByThread[key] ?? 'pending';

    try {
      await _supervisor.sendRequest(
        workspaceId: workspaceId,
        method: 'turn/interrupt',
        params: {'threadId': threadId, 'turnId': turnId},
      );
      await _addAudit(
        workspaceId,
        'turn_interrupt',
        'Interrupted turn $turnId for thread $threadId',
      );
      state = state.copyWith(statusMessage: 'Turn interrupt requested.');
    } catch (error, stackTrace) {
      await _logging.logError(
        'turn/interrupt failed for $threadId',
        error: error,
        stackTrace: stackTrace,
      );
      state = state.copyWith(lastError: error.toString());
    }
  }

  Future<void> resumeThread(String threadId, {String? workspaceId}) async {
    final resolvedWorkspaceId = workspaceId ?? state.selectedWorkspaceId;
    final shouldSelectThread = resolvedWorkspaceId == state.selectedWorkspaceId;
    if (resolvedWorkspaceId == null) {
      return;
    }
    final workspace = state.workspaces
        .where((candidate) => candidate.id == resolvedWorkspaceId)
        .firstOrNull;
    if (workspace == null) {
      return;
    }
    if (!await Directory(workspace.path).exists()) {
      await _markWorkspaceUnavailable(
        resolvedWorkspaceId,
        'Workspace path not found: ${workspace.path}',
      );
      return;
    }

    state = state.copyWith(clearLastError: true);
    if (shouldSelectThread) {
      state = state.copyWith(selectedThreadId: threadId);
    }

    try {
      final response = await _supervisor.sendRequest(
        workspaceId: resolvedWorkspaceId,
        method: 'thread/resume',
        params: {'threadId': threadId},
      );
      var timeline = _parseTimelineFromResumeResponse(
        workspaceId: resolvedWorkspaceId,
        threadId: threadId,
        response: response,
      );
      if (timeline.length > _maxTimelineEventsPerThread) {
        timeline = timeline.sublist(
          timeline.length - _maxTimelineEventsPerThread,
        );
      }

      final key = _timelineKey(resolvedWorkspaceId, threadId);
      final timelineByThread = Map<String, List<TimelineEvent>>.from(
        state.timelineByThread,
      )..[key] = timeline;
      state = state.copyWith(timelineByThread: timelineByThread);
      _scheduleTimelinePersist();
    } catch (error, stackTrace) {
      await _logging.logError(
        'thread/resume failed for $threadId',
        error: error,
        stackTrace: stackTrace,
      );
      final systemEvent = TimelineEvent(
        id: _uuid.v4(),
        workspaceId: resolvedWorkspaceId,
        threadId: threadId,
        type: TimelineEventType.error,
        timestamp: DateTime.now(),
        message: 'Unable to resume thread from app-server: $error',
      );
      _appendTimelineEvent(systemEvent);
      state = state.copyWith(lastError: error.toString());
    }
  }

  Future<void> createThread({String? initialPrompt}) async {
    final workspaceId = state.selectedWorkspaceId;
    if (workspaceId == null) {
      return;
    }

    final now = DateTime.now();
    final provisionalId = _uuid.v4();
    final provisional = ThreadSummary(
      id: provisionalId,
      title: 'New Thread',
      status: ThreadStatus.active,
      updatedAt: now,
      preview: initialPrompt,
    );

    _upsertThread(workspaceId, provisional);
    state = state.copyWith(selectedThreadId: provisionalId);

    try {
      final response = await _supervisor.sendRequest(
        workspaceId: workspaceId,
        method: 'thread/start',
      );

      final result = Map<String, dynamic>.from(
        response['result'] as Map? ?? const {},
      );
      final threadResult = Map<String, dynamic>.from(
        result['thread'] as Map? ?? result,
      );
      final actualThreadId =
          threadResult['id']?.toString() ??
          result['threadId']?.toString() ??
          result['thread_id']?.toString() ??
          provisionalId;
      final title =
          threadResult['title']?.toString() ??
          threadResult['preview']?.toString() ??
          (initialPrompt?.trim().isNotEmpty == true
              ? initialPrompt!.trim().split('\n').first
              : 'New Thread');

      final updated = provisional.copyWith(
        id: actualThreadId,
        title: title,
        updatedAt: DateTime.now(),
      );

      _removeThread(workspaceId, provisionalId);
      _upsertThread(workspaceId, updated);
      state = state.copyWith(selectedThreadId: actualThreadId);

      if (initialPrompt != null && initialPrompt.trim().isNotEmpty) {
        await sendMessage(initialPrompt, threadId: actualThreadId);
      }
    } catch (_) {
      if (initialPrompt != null && initialPrompt.trim().isNotEmpty) {
        await sendMessage(initialPrompt, threadId: provisionalId);
      }
    }

    await _persistThreads();
  }

  Future<void> sendMessage(String message, {String? threadId}) async {
    final text = message.trim();
    if (text.isEmpty) {
      return;
    }

    final workspaceId = state.selectedWorkspaceId;
    if (workspaceId == null) {
      return;
    }

    final targetThreadId = threadId ?? state.selectedThreadId;
    if (targetThreadId == null) {
      await createThread(initialPrompt: text);
      return;
    }

    final userEvent = TimelineEvent(
      id: _uuid.v4(),
      workspaceId: workspaceId,
      threadId: targetThreadId,
      type: TimelineEventType.userMessage,
      timestamp: DateTime.now(),
      message: text,
    );
    _appendTimelineEvent(userEvent);
    state = state.copyWith(sendingMessage: true, clearLastError: true);
    final chatSettings = state.settings;
    final approvalPolicy = _approvalPolicyForPreset(
      chatSettings.permissionPreset,
    );
    final sandboxPolicy = _sandboxPolicyForPreset(
      chatSettings.permissionPreset,
    );
    final effort = _reasoningEffortWireValue(chatSettings.reasoningEffort);
    final collaborationMode = chatSettings.planMode
        ? <String, dynamic>{
            'mode': 'plan',
            'settings': {
              'model': chatSettings.model,
              'reasoning_effort': effort,
              'developer_instructions': null,
            },
          }
        : null;
    final turnStartParams = <String, dynamic>{
      'threadId': targetThreadId,
      'input': [
        {'type': 'text', 'text': text},
      ],
      'model': chatSettings.model,
      'effort': effort,
      'approvalPolicy': approvalPolicy,
      'sandboxPolicy': sandboxPolicy,
    };
    if (collaborationMode != null) {
      turnStartParams['collaborationMode'] = collaborationMode;
    }

    try {
      final response = await _supervisor.sendRequest(
        workspaceId: workspaceId,
        method: 'turn/start',
        params: turnStartParams,
      );

      final result = Map<String, dynamic>.from(
        response['result'] as Map? ?? {},
      );
      final turn = Map<String, dynamic>.from(
        result['turn'] as Map? ?? const {},
      );
      final rawItems = (turn['items'] as List? ?? const []).whereType<Map>();
      for (final rawItem in rawItems) {
        final item = Map<String, dynamic>.from(rawItem);
        final type = item['type']?.toString();
        if (type == 'agentMessage') {
          final reply = item['text']?.toString() ?? '';
          if (reply.trim().isEmpty) {
            continue;
          }
          final event = TimelineEvent(
            id: _uuid.v4(),
            workspaceId: workspaceId,
            threadId: targetThreadId,
            type: TimelineEventType.agentMessage,
            timestamp: DateTime.now(),
            message: reply,
            rawJson: jsonEncode(item),
          );
          _appendTimelineEvent(event);
        }
      }
    } catch (error) {
      final fallback = TimelineEvent(
        id: _uuid.v4(),
        workspaceId: workspaceId,
        threadId: targetThreadId,
        type: TimelineEventType.agentMessage,
        timestamp: DateTime.now(),
        message:
            'turn/start failed; local fallback response recorded.\n\n$error',
      );
      _appendTimelineEvent(fallback);
      await _logging.logApp('turn/start fallback triggered for $workspaceId');
    } finally {
      state = state.copyWith(sendingMessage: false);
      await _persistTimeline();
      await _persistChanges();
    }
  }

  Future<void> refreshGit(String workspaceId) async {
    final workspace = state.workspaces
        .where((candidate) => candidate.id == workspaceId)
        .firstOrNull;
    if (workspace == null) {
      return;
    }
    if (!await Directory(workspace.path).exists()) {
      await _markWorkspaceUnavailable(
        workspaceId,
        'Workspace path not found: ${workspace.path}',
      );
      return;
    }

    final snapshot = await _git.inspectWorkspace(
      workspaceId: workspaceId,
      workspacePath: workspace.path,
    );

    final updatedSnapshots = Map<String, GitSnapshot>.from(
      state.gitSnapshotsByWorkspace,
    )..[workspaceId] = snapshot;

    final updatedWorkspaces = state.workspaces.map((item) {
      if (item.id != workspaceId) {
        return item;
      }
      return item.copyWith(
        gitBranch: snapshot.branch,
        gitDirty: snapshot.isDirty,
        gitRoot: snapshot.gitRoot,
        lastError: snapshot.error,
        lastActivityAt: DateTime.now(),
        clearLastError: snapshot.error == null,
      );
    }).toList();

    state = state.copyWith(
      gitSnapshotsByWorkspace: updatedSnapshots,
      workspaces: updatedWorkspaces,
    );

    await _persistWorkspaces();
    await _persistGitSnapshots();
  }

  Future<void> loadGitDiff(String filePath) async {
    final workspace = state.selectedWorkspace;
    if (workspace == null) {
      return;
    }
    try {
      final diff = await _git.diffForFile(
        workspacePath: workspace.path,
        filePath: filePath,
      );
      state = state.copyWith(
        selectedGitDiffFile: filePath,
        gitDiffPreview: diff.isEmpty ? '(No diff)' : diff,
        clearLastError: true,
      );
    } catch (error) {
      state = state.copyWith(lastError: error.toString());
    }
  }

  Future<void> restoreGitFile(String filePath) async {
    final workspace = state.selectedWorkspace;
    if (workspace == null) {
      return;
    }

    final decision = await _requestApproval(
      workspaceId: workspace.id,
      type: ApprovalType.gitOperation,
      target: filePath,
      reason: 'Restore file from git checkout state',
    );
    if (decision == ApprovalDecision.denied ||
        decision == ApprovalDecision.pending) {
      return;
    }

    try {
      await _git.restoreFile(workspacePath: workspace.path, filePath: filePath);
      await _addAudit(
        workspace.id,
        'git_restore',
        'Restored file via git: $filePath',
      );
      await refreshGit(workspace.id);
      state = state.copyWith(
        statusMessage: 'Restored $filePath',
        clearLastError: true,
        clearGitDiffPreview: true,
        clearSelectedGitDiffFile: true,
      );
    } catch (error, stackTrace) {
      await _logging.logError(
        'Git restore failed for $filePath',
        error: error,
        stackTrace: stackTrace,
      );
      state = state.copyWith(lastError: error.toString());
    }
  }

  Future<void> applyChange(String changeId) async {
    final change = state.proposedChanges
        .where((candidate) => candidate.id == changeId)
        .firstOrNull;
    if (change == null) {
      return;
    }

    final workspace = state.workspaces
        .where((candidate) => candidate.id == change.workspaceId)
        .firstOrNull;
    if (workspace == null) {
      return;
    }

    final relativePath = change.filePath;
    final policy =
        state.policiesByWorkspace[workspace.id] ??
        WorkspacePolicy.defaultFor(workspace.id);

    if (policy.readOnlyMode) {
      await _markChangeConflict(change.id, 'Workspace is in read-only mode.');
      return;
    }

    final decision = await _requestApproval(
      workspaceId: workspace.id,
      type: ApprovalType.fileWrite,
      target: relativePath,
      reason: 'Apply Codex proposed change to file.',
      bypassApproval: policy.canWritePath(relativePath),
    );
    if (decision == ApprovalDecision.denied ||
        decision == ApprovalDecision.pending) {
      return;
    }

    final file = _resolveWorkspaceFile(workspace.path, relativePath);

    try {
      final currentContent = await file.exists()
          ? await file.readAsString()
          : '';
      if (change.baseContentHash != null &&
          change.baseContentHash != _contentHash(currentContent)) {
        await _markChangeConflict(
          change.id,
          'File has changed since diff generation. Resolve conflicts before apply.',
        );
        return;
      }

      final backupPath = await _backupFile(
        workspaceId: workspace.id,
        workspacePath: workspace.path,
        filePath: relativePath,
        content: currentContent,
      );

      await file.parent.create(recursive: true);
      await file.writeAsString(change.proposedContent, flush: true);

      final updatedChanges = state.proposedChanges.map((item) {
        if (item.id != change.id) {
          return item;
        }
        return item.copyWith(
          status: ChangeStatus.applied,
          appliedAt: DateTime.now(),
          clearRejectedAt: true,
          clearConflictReason: true,
        );
      }).toList();

      state = state.copyWith(
        proposedChanges: updatedChanges,
        statusMessage: 'Applied ${change.filePath}',
        clearLastError: true,
      );
      await _persistChanges();
      await _addAudit(
        workspace.id,
        'change_applied',
        'Applied change ${change.id} to ${change.filePath}. Backup: $backupPath',
      );
      await refreshGit(workspace.id);
    } catch (error, stackTrace) {
      await _logging.logError(
        'Failed to apply change ${change.id}',
        error: error,
        stackTrace: stackTrace,
      );
      await _markChangeConflict(change.id, 'Failed to apply change: $error');
      state = state.copyWith(lastError: error.toString());
    }
  }

  Future<void> rejectChange(String changeId) async {
    final updatedChanges = state.proposedChanges.map((item) {
      if (item.id != changeId) {
        return item;
      }
      return item.copyWith(
        status: ChangeStatus.rejected,
        rejectedAt: DateTime.now(),
        clearAppliedAt: true,
      );
    }).toList();

    state = state.copyWith(proposedChanges: updatedChanges);
    await _persistChanges();

    final change = state.proposedChanges
        .where((candidate) => candidate.id == changeId)
        .firstOrNull;
    if (change != null) {
      await _addAudit(
        change.workspaceId,
        'change_rejected',
        'Rejected change ${change.id} (${change.filePath})',
      );
    }
  }

  Future<void> rollbackFile(String workspaceId, String filePath) async {
    final workspace = state.workspaces
        .where((candidate) => candidate.id == workspaceId)
        .firstOrNull;
    if (workspace == null) {
      return;
    }

    final decision = await _requestApproval(
      workspaceId: workspaceId,
      type: ApprovalType.gitOperation,
      target: filePath,
      reason: 'Rollback file change',
    );
    if (decision == ApprovalDecision.denied ||
        decision == ApprovalDecision.pending) {
      return;
    }

    final tracked = await _git.isTrackedFile(
      workspacePath: workspace.path,
      filePath: filePath,
    );

    try {
      if (tracked) {
        await _git.restoreFile(
          workspacePath: workspace.path,
          filePath: filePath,
        );
      } else {
        final backupKey = _backupKey(workspaceId, filePath);
        final backupPath = _latestBackupByFile[backupKey];
        if (backupPath == null) {
          throw StateError('No backup available for $filePath');
        }
        final backupFile = File(backupPath);
        if (!backupFile.existsSync()) {
          throw StateError('Backup file not found: $backupPath');
        }
        final targetFile = _resolveWorkspaceFile(workspace.path, filePath);
        await targetFile.parent.create(recursive: true);
        await targetFile.writeAsString(
          await backupFile.readAsString(),
          flush: true,
        );
      }

      await _addAudit(workspaceId, 'rollback', 'Rolled back file: $filePath');
      await refreshGit(workspaceId);
      state = state.copyWith(statusMessage: 'Rollback completed for $filePath');
    } catch (error) {
      state = state.copyWith(lastError: error.toString());
    }
  }

  Future<void> resolveApproval(
    String approvalId,
    ApprovalDecision decision,
  ) async {
    final request = state.approvals
        .where((approval) => approval.id == approvalId)
        .firstOrNull;
    if (request == null) {
      return;
    }

    final rpcRequestId = _rpcRequestIdFromMetadata(request.metadata);
    if (rpcRequestId != null) {
      final responsePayload = _serverApprovalResponsePayload(decision);
      try {
        await _supervisor.sendResponse(
          workspaceId: request.workspaceId,
          requestId: rpcRequestId,
          result: responsePayload,
        );
      } catch (error, stackTrace) {
        await _logging.logError(
          'Failed to send approval response for ${request.id}',
          error: error,
          stackTrace: stackTrace,
        );
        state = state.copyWith(lastError: error.toString());
        return;
      }
    }

    final updatedApprovals = state.approvals.map((approval) {
      if (approval.id != approvalId) {
        return approval;
      }
      return approval.copyWith(status: decision, resolvedAt: DateTime.now());
    }).toList();

    state = state.copyWith(approvals: updatedApprovals);
    await _persistApprovals();

    if (decision == ApprovalDecision.allowAlways) {
      final existing =
          state.policiesByWorkspace[request.workspaceId] ??
          WorkspacePolicy.defaultFor(request.workspaceId);
      final updatedPolicy = _policyAfterAllowAlways(existing, request);
      final policies = Map<String, WorkspacePolicy>.from(
        state.policiesByWorkspace,
      )..[updatedPolicy.workspaceId] = updatedPolicy;
      state = state.copyWith(policiesByWorkspace: policies);
      await _persistPolicies();
    }

    await _addAudit(
      request.workspaceId,
      'approval_${decision.name}',
      '${request.type.name}: ${request.target}',
    );

    final completer = _approvalCompleters.remove(approvalId);
    if (completer != null && !completer.isCompleted) {
      completer.complete(decision);
    }
  }

  Future<void> respondToUserInput(
    String requestId, {
    required Map<String, List<String>> answersByQuestion,
  }) async {
    final request = state.userInputRequests
        .where((candidate) => candidate.id == requestId)
        .firstOrNull;
    if (request == null) {
      return;
    }

    final rpcRequestId = request.requestIdIsNumeric
        ? (int.tryParse(request.requestId) ?? request.requestId)
        : request.requestId;
    final normalizedAnswers = <String, dynamic>{};
    for (final entry in answersByQuestion.entries) {
      final answerList = entry.value
          .map((value) => value.trim())
          .where((value) => value.isNotEmpty)
          .toList();
      if (answerList.isEmpty) {
        continue;
      }
      normalizedAnswers[entry.key] = {'answers': answerList};
    }

    try {
      await _supervisor.sendResponse(
        workspaceId: request.workspaceId,
        requestId: rpcRequestId,
        result: {'answers': normalizedAnswers},
      );
      final remaining = state.userInputRequests
          .where((candidate) => candidate.id != request.id)
          .toList();
      state = state.copyWith(
        userInputRequests: remaining,
        statusMessage: 'Provided user input response.',
      );
      await _addAudit(
        request.workspaceId,
        'user_input_response',
        'Responded to tool user input request ${request.requestId}.',
      );
    } catch (error, stackTrace) {
      await _logging.logError(
        'Failed to respond to request_user_input ${request.requestId}',
        error: error,
        stackTrace: stackTrace,
      );
      state = state.copyWith(lastError: error.toString());
    }
  }

  Future<void> updatePolicy({
    required String workspaceId,
    required bool readOnlyMode,
    required String allowedPathsCsv,
    required String allowedCommandsCsv,
  }) async {
    final allowedPaths = _csvToList(allowedPathsCsv);
    final allowedCommands = _csvToList(allowedCommandsCsv);

    final policy = WorkspacePolicy(
      workspaceId: workspaceId,
      readOnlyMode: readOnlyMode,
      allowedPaths: allowedPaths,
      allowedCommands: allowedCommands,
      updatedAt: DateTime.now(),
    );

    final policies = Map<String, WorkspacePolicy>.from(
      state.policiesByWorkspace,
    )..[workspaceId] = policy;

    state = state.copyWith(
      policiesByWorkspace: policies,
      statusMessage: 'Policy updated for workspace.',
    );

    await _persistPolicies();
    await _addAudit(workspaceId, 'policy_update', jsonEncode(policy.toJson()));
  }

  Future<void> updateCodexExecutablePath(String pathValue) async {
    final pathText = pathValue.trim();
    final settings = state.settings.copyWith(
      codexExecutablePath: pathText.isEmpty ? null : pathText,
      clearCodexExecutablePath: pathText.isEmpty,
    );

    state = state.copyWith(
      settings: settings,
      statusMessage: 'Codex path updated.',
    );
    await _persistSettings();

    for (final workspace in state.workspaces) {
      await _supervisor.restartForWorkspace(workspace.id);
    }

    await runDoctor();
  }

  Future<void> toggleRawProtocol(bool enabled) async {
    final settings = state.settings.copyWith(showRawProtocol: enabled);
    state = state.copyWith(settings: settings);
    await _persistSettings();
  }

  Future<void> setTimelineSearch(String value) async {
    final settings = state.settings.copyWith(timelineSearch: value);
    state = state.copyWith(settings: settings);
    await _persistSettings();
  }

  Future<void> setTimelineFilter(TimelineEventType? filter) async {
    final settings = state.settings.copyWith(
      selectedFilter: filter,
      clearSelectedFilter: filter == null,
    );
    state = state.copyWith(settings: settings);
    await _persistSettings();
  }

  Future<void> setPlanMode(bool enabled) async {
    final settings = state.settings.copyWith(planMode: enabled);
    state = state.copyWith(settings: settings);
    await _persistSettings();
  }

  Future<void> setChatModel(String value) async {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      return;
    }
    final settings = state.settings.copyWith(model: trimmed);
    state = state.copyWith(settings: settings);
    await _persistSettings();
  }

  Future<void> setReasoningEffort(ChatReasoningEffort effort) async {
    final settings = state.settings.copyWith(reasoningEffort: effort);
    state = state.copyWith(settings: settings);
    await _persistSettings();
  }

  Future<void> setPermissionPreset(ChatPermissionPreset preset) async {
    final settings = state.settings.copyWith(permissionPreset: preset);
    state = state.copyWith(settings: settings);
    await _persistSettings();
  }

  Future<void> saveSecret(String token) async {
    final text = token.trim();
    if (text.isEmpty) {
      await _security.clearCodexToken();
      state = state.copyWith(
        hasStoredSecret: false,
        statusMessage: 'Secret cleared.',
      );
    } else {
      await _security.saveCodexToken(text);
      state = state.copyWith(
        hasStoredSecret: true,
        statusMessage: 'Secret stored.',
      );
    }
  }

  Future<void> exportDiagnostics() async {
    state = state.copyWith(exportingDiagnostics: true, clearLastError: true);

    try {
      final savePath = await FilePicker.platform.saveFile(
        dialogTitle: 'Export diagnostics ZIP',
        fileName: 'codexfy_diagnostics.zip',
        type: FileType.custom,
        allowedExtensions: const ['zip'],
      );

      if (savePath == null || savePath.trim().isEmpty) {
        state = state.copyWith(exportingDiagnostics: false);
        return;
      }

      final target = savePath.toLowerCase().endsWith('.zip')
          ? savePath
          : '$savePath.zip';
      final writtenPath = await _logging.exportDiagnosticsZip(target);
      state = state.copyWith(
        exportingDiagnostics: false,
        statusMessage: 'Diagnostics exported to $writtenPath',
      );
    } catch (error, stackTrace) {
      await _logging.logError(
        'Diagnostics export failed',
        error: error,
        stackTrace: stackTrace,
      );
      state = state.copyWith(
        exportingDiagnostics: false,
        lastError: error.toString(),
      );
    }
  }

  Future<void> restartCodexForWorkspace(String workspaceId) async {
    await _supervisor.restartForWorkspace(workspaceId);
    state = state.copyWith(
      statusMessage: 'Codex process restarted for workspace.',
    );
  }

  Future<void> clearStatusMessage() async {
    state = state.copyWith(clearStatusMessage: true, clearLastError: true);
  }

  @override
  void dispose() {
    unawaited(_disposeResources());
    super.dispose();
  }

  Future<void> _disposeResources() async {
    _protocolFlushTimer?.cancel();
    _protocolFlushTimer = null;
    await _eventSubscription?.cancel();
    await _statusSubscription?.cancel();
    await _protocolSubscription?.cancel();
    await _flushBufferedPersistence();
    await _supervisor.dispose();
    await _persistence.close();
    await _logging.dispose();
  }

  Future<void> _flushBufferedPersistence() async {
    _timelinePersistTimer?.cancel();
    _timelinePersistTimer = null;
    _workspacePersistTimer?.cancel();
    _workspacePersistTimer = null;

    final writes = <Future<void>>[];
    if (_timelinePersistPending) {
      _timelinePersistPending = false;
      writes.add(_persistTimeline());
    }
    if (_workspacePersistPending) {
      _workspacePersistPending = false;
      writes.add(_persistWorkspaces());
    }
    if (writes.isNotEmpty) {
      await Future.wait(writes);
    }
  }

  void _scheduleTimelinePersist() {
    _timelinePersistPending = true;
    _timelinePersistTimer ??= Timer(_timelinePersistDebounce, () {
      _timelinePersistTimer = null;
      if (!_timelinePersistPending) {
        return;
      }
      _timelinePersistPending = false;
      unawaited(_persistTimeline());
    });
  }

  void _scheduleWorkspacePersist() {
    _workspacePersistPending = true;
    _workspacePersistTimer ??= Timer(_workspacePersistDebounce, () {
      _workspacePersistTimer = null;
      if (!_workspacePersistPending) {
        return;
      }
      _workspacePersistPending = false;
      unawaited(_persistWorkspaces());
    });
  }

  Future<void> _startSessionFor(Workspace workspace) async {
    await _supervisor.startForWorkspace(
      workspaceId: workspace.id,
      workspacePath: workspace.path,
      codexExecutablePath: state.settings.codexExecutablePath,
    );
  }

  Future<void> _hydrateWorkspace(
    Workspace workspace, {
    required bool loadThreadList,
  }) async {
    if (!await Directory(workspace.path).exists()) {
      await _markWorkspaceUnavailable(
        workspace.id,
        'Workspace path not found: ${workspace.path}',
      );
      return;
    }

    await _startSessionFor(workspace);
    await refreshGit(workspace.id);
    await loadAvailableModels(workspace.id);
    if (loadThreadList) {
      await loadThreads(workspace.id);
    }
  }

  Future<void> _warmUpRemainingWorkspaces({String? skipWorkspaceId}) async {
    final remaining = state.workspaces
        .where((workspace) => workspace.id != skipWorkspaceId)
        .toList();
    for (final workspace in remaining) {
      try {
        await _hydrateWorkspace(workspace, loadThreadList: false);
      } catch (error, stackTrace) {
        await _logging.logError(
          'Background workspace warm-up failed for ${workspace.path}',
          error: error,
          stackTrace: stackTrace,
        );
      }
    }
  }

  Future<void> _markWorkspaceUnavailable(
    String workspaceId,
    String message,
  ) async {
    final updatedWorkspaces = state.workspaces.map((workspace) {
      if (workspace.id != workspaceId) {
        return workspace;
      }
      return workspace.copyWith(lastError: message);
    }).toList();

    state = state.copyWith(
      workspaces: updatedWorkspaces,
      statusMessage: state.selectedWorkspaceId == workspaceId
          ? message
          : state.statusMessage,
    );
    await _logging.logApp(message, level: 'WARN');
    _scheduleWorkspacePersist();
  }

  void _handleServerEvent(CodexServerEvent serverEvent) {
    final payload = serverEvent.payload;
    final workspaceId = serverEvent.workspaceId;

    if (payload == null) {
      return;
    }

    final method =
        payload['method']?.toString() ?? payload['event']?.toString();
    final params = Map<String, dynamic>.from(payload['params'] as Map? ?? {});
    if (_shouldIgnoreServerEvent(method)) {
      return;
    }
    if (method != null &&
        method.trim().isNotEmpty &&
        !isKnownAppServerMethod(method) &&
        _unknownMethodsLogged.add(method)) {
      unawaited(
        _logging.logApp(
          'Unknown app-server method received: $method',
          level: 'WARN',
        ),
      );
    }
    final threadId =
        params['thread_id']?.toString() ??
        params['threadId']?.toString() ??
        payload['thread_id']?.toString() ??
        payload['threadId']?.toString() ??
        state.selectedThreadId ??
        'system';

    _trackActiveTurn(
      workspaceId: workspaceId,
      threadId: threadId,
      method: method,
      params: params,
    );
    _trackFileChangeItemPaths(
      workspaceId: workspaceId,
      method: method,
      params: params,
    );

    if (method == 'thread/list.updated' || method == 'thread.updated') {
      final threadsRaw = params['threads'];
      if (threadsRaw is List) {
        final workspacePath = state.workspaces
            .where((workspace) => workspace.id == workspaceId)
            .firstOrNull
            ?.path;
        final threads = _parseThreadListEntries(
          threadsRaw,
          workspacePath: workspacePath,
        ).toList();
        final archived = params['archived'] == true;
        if (archived) {
          final updated = Map<String, List<ThreadSummary>>.from(
            state.archivedThreadsByWorkspace,
          )..[workspaceId] = threads;
          state = state.copyWith(archivedThreadsByWorkspace: updated);
        } else {
          final updated = Map<String, List<ThreadSummary>>.from(
            state.threadsByWorkspace,
          )..[workspaceId] = threads;
          state = state.copyWith(threadsByWorkspace: updated);
        }
        unawaited(_persistThreads());
      }
      return;
    }

    if (method == 'item/tool/requestUserInput') {
      _handleToolUserInputRequest(
        workspaceId: workspaceId,
        threadId: threadId,
        payload: payload,
        params: params,
      );
      return;
    }

    if (_isApprovalRequestMethod(method)) {
      _handleServerApprovalRequest(
        workspaceId: workspaceId,
        threadId: threadId,
        method: method ?? '',
        payload: payload,
        params: params,
      );
      return;
    }

    if (method?.contains('diff') == true || params.containsKey('file')) {
      _addChangeFromPayload(
        workspaceId: workspaceId,
        threadId: threadId,
        payload: params.isEmpty ? payload : params,
      );
    }

    TimelineEventType eventType = TimelineEventType.system;
    if (method?.contains('tool') == true) {
      eventType = TimelineEventType.toolCall;
    } else if (method?.contains('error') == true || payload['error'] != null) {
      eventType = TimelineEventType.error;
    } else if (method?.contains('agent') == true) {
      eventType = TimelineEventType.agentMessage;
    } else if (method?.contains('user') == true) {
      eventType = TimelineEventType.userMessage;
    }
    final message = _extractServerEventMessage(
      payload: payload,
      params: params,
      method: method,
      eventType: eventType,
    );

    final event = TimelineEvent(
      id: _uuid.v4(),
      workspaceId: workspaceId,
      threadId: threadId,
      type: eventType,
      timestamp: serverEvent.timestamp,
      message: message,
      rawJson: serverEvent.rawLine,
      metadata: {'method': method, 'params': params},
    );
    _appendTimelineEvent(event);
  }

  bool _shouldIgnoreServerEvent(String? method) {
    if (method == null || method.isEmpty) {
      return false;
    }
    if (!method.startsWith('codex/event/')) {
      return false;
    }
    final eventName = method.substring('codex/event/'.length);
    if (eventName.endsWith('_delta')) {
      return true;
    }
    return eventName == 'token_count' ||
        eventName == 'turn_diff' ||
        eventName == 'agent_reasoning' ||
        eventName == 'agent_reasoning_section_break' ||
        eventName == 'mcp_startup_update' ||
        eventName == 'mcp_startup_complete';
  }

  void _trackActiveTurn({
    required String workspaceId,
    required String threadId,
    required String? method,
    required Map<String, dynamic> params,
  }) {
    if (threadId == 'system') {
      return;
    }
    final key = _timelineKey(workspaceId, threadId);
    if (method == 'turn/started') {
      final turnMap = Map<String, dynamic>.from(
        params['turn'] as Map? ?? const {},
      );
      final turnId =
          params['turnId']?.toString() ??
          params['turn_id']?.toString() ??
          turnMap['id']?.toString();
      if (turnId != null && turnId.isNotEmpty) {
        final updated = Map<String, String>.from(state.activeTurnIdByThread)
          ..[key] = turnId;
        state = state.copyWith(activeTurnIdByThread: updated);
      }
      return;
    }

    if (method == 'turn/completed' || method == 'error') {
      if (!state.activeTurnIdByThread.containsKey(key)) {
        return;
      }
      final updated = Map<String, String>.from(state.activeTurnIdByThread)
        ..remove(key);
      state = state.copyWith(activeTurnIdByThread: updated);
    }
  }

  void _trackFileChangeItemPaths({
    required String workspaceId,
    required String? method,
    required Map<String, dynamic> params,
  }) {
    if (method != 'item/started' && method != 'item/completed') {
      return;
    }
    final item = Map<String, dynamic>.from(params['item'] as Map? ?? const {});
    final itemType = item['type']?.toString();
    if (itemType != 'fileChange') {
      return;
    }
    final itemId = item['id']?.toString();
    if (itemId == null || itemId.isEmpty) {
      return;
    }

    final paths = (item['changes'] as List? ?? const [])
        .whereType<Map>()
        .map((entry) => Map<String, dynamic>.from(entry))
        .map((entry) => entry['path']?.toString().trim() ?? '')
        .where((path) => path.isNotEmpty)
        .toSet()
        .toList();
    if (paths.isEmpty) {
      return;
    }

    _fileChangePathsByItem[_fileChangeItemKey(workspaceId, itemId)] = paths;
  }

  void _handleToolUserInputRequest({
    required String workspaceId,
    required String threadId,
    required Map<String, dynamic> payload,
    required Map<String, dynamic> params,
  }) {
    final requestId = payload['id'];
    if (requestId is! String && requestId is! num) {
      return;
    }

    final questions = (params['questions'] as List? ?? const [])
        .whereType<Map>()
        .map((rawQuestion) {
          final question = Map<String, dynamic>.from(rawQuestion);
          final options = (question['options'] as List? ?? const [])
              .whereType<Map>()
              .map(
                (rawOption) => UserInputOption.fromJson(
                  Map<String, dynamic>.from(rawOption),
                ),
              )
              .toList();
          return UserInputQuestion(
            id: question['id']?.toString() ?? _uuid.v4(),
            header: question['header']?.toString() ?? 'Input',
            question: question['question']?.toString() ?? 'Provide input',
            isOther:
                question['isOther'] == true || question['is_other'] == true,
            isSecret:
                question['isSecret'] == true || question['is_secret'] == true,
            options: options,
          );
        })
        .toList();

    final request = UserInputRequest(
      id: '$workspaceId::$requestId',
      workspaceId: workspaceId,
      threadId: threadId,
      turnId:
          params['turnId']?.toString() ?? params['turn_id']?.toString() ?? '',
      itemId:
          params['itemId']?.toString() ?? params['item_id']?.toString() ?? '',
      requestId: requestId.toString(),
      requestIdIsNumeric: requestId is num,
      questions: questions,
      createdAt: DateTime.now(),
    );
    _upsertUserInputRequest(request);

    unawaited(
      _appendTimelineEvent(
        TimelineEvent(
          id: _uuid.v4(),
          workspaceId: workspaceId,
          threadId: threadId,
          type: TimelineEventType.approval,
          timestamp: DateTime.now(),
          message:
              'Tool requested user input (${questions.length} question(s)).',
          metadata: {'requestId': request.requestId, 'itemId': request.itemId},
        ),
      ),
    );
  }

  bool _isApprovalRequestMethod(String? method) {
    if (method == null) {
      return false;
    }
    if (method.endsWith('requestApproval')) {
      return true;
    }
    final normalized = method.toLowerCase();
    return normalized == 'execcommandapproval' ||
        normalized == 'applypatchapproval';
  }

  void _handleServerApprovalRequest({
    required String workspaceId,
    required String threadId,
    required String method,
    required Map<String, dynamic> payload,
    required Map<String, dynamic> params,
  }) {
    final rpcRequestId = payload['id'];
    if (rpcRequestId is! String && rpcRequestId is! num) {
      return;
    }

    final normalizedMethod = method.toLowerCase();
    final isCommand =
        normalizedMethod.contains('commandexecution') ||
        normalizedMethod.contains('execcommand');
    final approvalType = isCommand
        ? ApprovalType.command
        : ApprovalType.fileWrite;
    final itemId =
        params['itemId']?.toString().trim() ??
        params['item_id']?.toString().trim() ??
        '';
    final knownFilePaths = itemId.isEmpty
        ? const <String>[]
        : (_fileChangePathsByItem[_fileChangeItemKey(workspaceId, itemId)] ??
              const <String>[]);
    final command = params['command']?.toString().trim();
    final target =
        (isCommand ? command : params['path']?.toString().trim()) ??
        (knownFilePaths.isNotEmpty ? knownFilePaths.join(', ') : null) ??
        params['grantRoot']?.toString().trim() ??
        params['grant_root']?.toString().trim() ??
        itemId;
    final reason = params['reason']?.toString().trim().isNotEmpty == true
        ? params['reason']!.toString().trim()
        : 'Server requested approval.';

    final request = ApprovalRequest(
      id: '$workspaceId::$rpcRequestId',
      workspaceId: workspaceId,
      type: approvalType,
      target: target,
      reason: reason,
      createdAt: DateTime.now(),
      metadata: {
        ...params,
        'method': method,
        'rpcRequestId': rpcRequestId,
        'rpcRequestIdIsNumeric': rpcRequestId is num,
      },
    );

    final policy =
        state.policiesByWorkspace[workspaceId] ??
        WorkspacePolicy.defaultFor(workspaceId);
    if (approvalType == ApprovalType.command &&
        command != null &&
        command.isNotEmpty &&
        policy.canRunCommand(command)) {
      unawaited(
        _autoResolveServerApproval(
          request,
          const {'decision': 'acceptForSession'},
          auditAction: 'approval_auto_allow_command',
          auditDetails: command,
        ),
      );
      return;
    }

    if (approvalType == ApprovalType.fileWrite &&
        knownFilePaths.isNotEmpty &&
        knownFilePaths.every(policy.canWritePath)) {
      unawaited(
        _autoResolveServerApproval(
          request,
          const {'decision': 'acceptForSession'},
          auditAction: 'approval_auto_allow_file',
          auditDetails: knownFilePaths.join(', '),
        ),
      );
      return;
    }

    _upsertApproval(request);
  }

  Future<void> _autoResolveServerApproval(
    ApprovalRequest request,
    Map<String, dynamic> response, {
    required String auditAction,
    required String auditDetails,
  }) async {
    final rpcRequestId = _rpcRequestIdFromMetadata(request.metadata);
    if (rpcRequestId == null) {
      _upsertApproval(request);
      return;
    }

    try {
      await _supervisor.sendResponse(
        workspaceId: request.workspaceId,
        requestId: rpcRequestId,
        result: response,
      );
      await _addAudit(request.workspaceId, auditAction, auditDetails);
      await _appendTimelineEvent(
        TimelineEvent(
          id: _uuid.v4(),
          workspaceId: request.workspaceId,
          threadId:
              request.metadata['threadId']?.toString() ??
              request.metadata['thread_id']?.toString() ??
              state.selectedThreadId ??
              'system',
          type: TimelineEventType.approval,
          timestamp: DateTime.now(),
          message: auditAction == 'approval_auto_allow_file'
              ? 'Auto-approved file change by policy allowlist.'
              : 'Auto-approved command by policy allowlist.',
        ),
      );
    } catch (error, stackTrace) {
      await _logging.logError(
        'Auto-approval failed; keeping manual approval in queue.',
        error: error,
        stackTrace: stackTrace,
      );
      _upsertApproval(request);
    }
  }

  void _addChangeFromPayload({
    required String workspaceId,
    required String threadId,
    required Map<String, dynamic> payload,
  }) {
    final filePath =
        payload['file']?.toString() ??
        payload['path']?.toString() ??
        payload['file_path']?.toString();
    if (filePath == null || filePath.trim().isEmpty) {
      return;
    }

    final before =
        payload['before']?.toString() ?? payload['original']?.toString() ?? '';
    final after =
        payload['after']?.toString() ?? payload['proposed']?.toString() ?? '';

    final change = ProposedChange(
      id: payload['id']?.toString() ?? _uuid.v4(),
      workspaceId: workspaceId,
      threadId: threadId,
      filePath: filePath,
      originalContent: before,
      proposedContent: after,
      createdAt: DateTime.now(),
      baseContentHash: _contentHash(before),
    );

    final existingIndex = state.proposedChanges.indexWhere(
      (item) => item.id == change.id,
    );
    final changes = [...state.proposedChanges];
    if (existingIndex >= 0) {
      changes[existingIndex] = change;
    } else {
      changes.add(change);
    }

    state = state.copyWith(proposedChanges: changes);
    unawaited(_persistChanges());

    _appendTimelineEvent(
      TimelineEvent(
        id: _uuid.v4(),
        workspaceId: workspaceId,
        threadId: threadId,
        type: TimelineEventType.diff,
        timestamp: DateTime.now(),
        message: 'Proposed change for ${change.filePath}',
        metadata: {'changeId': change.id},
      ),
    );
  }

  Future<void> _markChangeConflict(String changeId, String reason) async {
    final updated = state.proposedChanges.map((item) {
      if (item.id != changeId) {
        return item;
      }
      return item.copyWith(
        status: ChangeStatus.conflict,
        conflictReason: reason,
        clearAppliedAt: true,
      );
    }).toList();
    state = state.copyWith(proposedChanges: updated, lastError: reason);
    await _persistChanges();
  }

  Future<void> _appendTimelineEvent(TimelineEvent event) {
    final key = _timelineKey(event.workspaceId, event.threadId);
    final existing = state.timelineByThread[key] ?? const [];
    final updatedList = [...existing, event];
    if (updatedList.length > _maxTimelineEventsPerThread) {
      updatedList.removeRange(
        0,
        updatedList.length - _maxTimelineEventsPerThread,
      );
    }

    final timelineByThread = Map<String, List<TimelineEvent>>.from(
      state.timelineByThread,
    )..[key] = updatedList;

    _touchWorkspace(event.workspaceId);

    state = state.copyWith(timelineByThread: timelineByThread);
    _scheduleTimelinePersist();
    return Future<void>.value();
  }

  void _touchWorkspace(String workspaceId) {
    final updatedWorkspaces = state.workspaces.map((workspace) {
      if (workspace.id != workspaceId) {
        return workspace;
      }
      return workspace.copyWith(lastActivityAt: DateTime.now());
    }).toList();
    state = state.copyWith(workspaces: updatedWorkspaces);
    _scheduleWorkspacePersist();
  }

  Iterable<ThreadSummary> _parseThreadList(
    Map<String, dynamic> response, {
    String? workspacePath,
  }) sync* {
    final result = Map<String, dynamic>.from(response['result'] as Map? ?? {});
    final list =
        (result['data'] as List? ??
        result['threads'] as List? ??
        response['threads'] as List? ??
        const []);
    yield* _parseThreadListEntries(list, workspacePath: workspacePath);
  }

  Iterable<ThreadSummary> _parseThreadListEntries(
    Iterable<dynamic> list, {
    String? workspacePath,
  }) sync* {
    final normalizedWorkspacePath = workspacePath == null
        ? null
        : _normalizePathForComparison(workspacePath);
    for (final item in list) {
      if (item is! Map) {
        continue;
      }
      final map = Map<String, dynamic>.from(item);
      if (normalizedWorkspacePath != null &&
          !_threadBelongsToWorkspace(
            map,
            normalizedWorkspacePath: normalizedWorkspacePath,
          )) {
        continue;
      }
      final id =
          map['id']?.toString() ??
          map['threadId']?.toString() ??
          map['thread_id']?.toString();
      if (id == null || id.isEmpty) {
        continue;
      }
      final updatedAt =
          _parseFlexibleDateTime(
            map['updatedAt'] ?? map['updated_at'] ?? map['createdAt'],
          ) ??
          DateTime.now();
      final statusRaw = map['status']?.toString().toLowerCase() ?? 'idle';
      final status = switch (statusRaw) {
        'active' || 'in_progress' || 'inprogress' => ThreadStatus.active,
        'completed' => ThreadStatus.completed,
        'failed' || 'error' => ThreadStatus.failed,
        _ => ThreadStatus.idle,
      };
      final previewText =
          map['preview']?.toString() ?? map['summary']?.toString() ?? '';
      yield ThreadSummary(
        id: id,
        title:
            map['title']?.toString() ??
            (previewText.trim().isNotEmpty
                ? previewText.trim().split('\n').first
                : 'Thread $id'),
        status: status,
        updatedAt: updatedAt,
        preview: previewText.isEmpty ? null : previewText,
      );
    }
  }

  bool _threadBelongsToWorkspace(
    Map<String, dynamic> thread, {
    required String normalizedWorkspacePath,
  }) {
    final rawCwd =
        thread['cwd']?.toString() ??
        thread['workspacePath']?.toString() ??
        thread['workspace_path']?.toString();
    if (rawCwd == null || rawCwd.trim().isEmpty) {
      return true;
    }

    final normalizedThreadPath = _normalizePathForComparison(rawCwd);
    return normalizedThreadPath == normalizedWorkspacePath ||
        normalizedThreadPath.startsWith('$normalizedWorkspacePath/');
  }

  String _normalizePathForComparison(String rawPath) {
    var normalized = p.normalize(rawPath.trim()).replaceAll('\\', '/');
    while (normalized.length > 1 && normalized.endsWith('/')) {
      normalized = normalized.substring(0, normalized.length - 1);
    }
    if (Platform.isWindows) {
      return normalized.toLowerCase();
    }
    return normalized;
  }

  List<TimelineEvent> _parseTimelineFromResumeResponse({
    required String workspaceId,
    required String threadId,
    required Map<String, dynamic> response,
  }) {
    final result = Map<String, dynamic>.from(response['result'] as Map? ?? {});
    final thread = Map<String, dynamic>.from(
      result['thread'] as Map? ?? const <String, dynamic>{},
    );
    final rawTurns = (thread['turns'] as List? ?? const [])
        .whereType<Map>()
        .toList();
    final events = <TimelineEvent>[];

    for (final rawTurn in rawTurns) {
      final turn = Map<String, dynamic>.from(rawTurn);
      final turnId = turn['id']?.toString() ?? _uuid.v4();
      final timestamp =
          _parseFlexibleDateTime(
            turn['updatedAt'] ?? turn['createdAt'] ?? turn['timestamp'],
          ) ??
          DateTime.now();
      final rawItems = (turn['items'] as List? ?? const []).whereType<Map>();
      for (final rawItem in rawItems) {
        final item = Map<String, dynamic>.from(rawItem);
        final kind = item['type']?.toString() ?? 'system';
        final eventType = switch (kind) {
          'user' || 'userMessage' => TimelineEventType.userMessage,
          'assistant' ||
          'agent' ||
          'agentMessage' => TimelineEventType.agentMessage,
          'tool' ||
          'toolCall' ||
          'commandExecution' ||
          'mcpToolCall' => TimelineEventType.toolCall,
          'diff' || 'fileChange' => TimelineEventType.diff,
          'approval' => TimelineEventType.approval,
          'error' => TimelineEventType.error,
          _ => TimelineEventType.system,
        };

        String message = switch (kind) {
          'userMessage' => _parseUserMessageContent(item['content']),
          'agentMessage' => item['text']?.toString() ?? '',
          'reasoning' => (item['summary'] as List? ?? const []).join('\n'),
          'commandExecution' => item['command']?.toString() ?? '',
          'fileChange' => 'Proposed file changes',
          _ => _extractTimelineItemMessage(item, kind),
        };
        if (message.trim().isEmpty) {
          message = _fallbackTimelineItemMessage(kind);
        }

        events.add(
          TimelineEvent(
            id: item['id']?.toString() ?? _uuid.v4(),
            workspaceId: workspaceId,
            threadId: threadId,
            type: eventType,
            timestamp: timestamp,
            message: message,
            rawJson: jsonEncode(item),
            metadata: {'turnId': turnId, 'itemType': kind},
          ),
        );
      }
    }

    return events;
  }

  DateTime? _parseFlexibleDateTime(Object? raw) {
    if (raw is num) {
      return DateTime.fromMillisecondsSinceEpoch(raw.toInt() * 1000);
    }
    final value = raw?.toString();
    if (value == null || value.trim().isEmpty) {
      return null;
    }
    final unix = int.tryParse(value.trim());
    if (unix != null) {
      return DateTime.fromMillisecondsSinceEpoch(unix * 1000);
    }
    return DateTime.tryParse(value);
  }

  String _parseUserMessageContent(Object? rawContent) {
    final parts = <String>[];
    final content = rawContent is List
        ? rawContent.whereType<Map>()
        : const <Map>[];
    for (final entry in content) {
      final map = Map<String, dynamic>.from(entry);
      final text = map['text']?.toString();
      if (text != null && text.trim().isNotEmpty) {
        parts.add(text.trim());
      }
    }
    return parts.join('\n');
  }

  String _extractServerEventMessage({
    required Map<String, dynamic> payload,
    required Map<String, dynamic> params,
    required String? method,
    required TimelineEventType eventType,
  }) {
    final direct = _firstNonEmptyString([
      payload['message'],
      payload['text'],
      payload['delta'],
      params['message'],
      params['text'],
      params['delta'],
      params['output'],
    ]);
    if (direct != null) {
      return direct;
    }

    if (eventType == TimelineEventType.error) {
      final error = payload['error'];
      if (error is Map) {
        final code = error['code']?.toString().trim();
        final detail = _firstNonEmptyString([
          error['message'],
          error['details'],
          error['detail'],
        ]);
        if (detail != null && code != null && code.isNotEmpty) {
          return 'Error $code: $detail';
        }
        if (detail != null) {
          return detail;
        }
      } else if (error != null) {
        final text = error.toString().trim();
        if (text.isNotEmpty) {
          return text;
        }
      }
      return method == null ? 'Error event' : 'Error event: $method';
    }

    if (eventType == TimelineEventType.toolCall) {
      final tool = _firstNonEmptyString([
        params['tool'],
        params['name'],
        payload['tool'],
        payload['name'],
      ]);
      return tool == null ? 'Tool event' : 'Tool call: $tool';
    }

    final eventName = method?.trim();
    if (eventName != null && eventName.isNotEmpty) {
      return 'Event: $eventName';
    }

    return switch (eventType) {
      TimelineEventType.userMessage => 'User message',
      TimelineEventType.agentMessage => 'Assistant message',
      TimelineEventType.diff => 'File change event',
      TimelineEventType.approval => 'Approval event',
      TimelineEventType.system => 'System event',
      _ => 'Event',
    };
  }

  String _extractTimelineItemMessage(Map<String, dynamic> item, String kind) {
    final direct = _firstNonEmptyString([
      item['message'],
      item['text'],
      item['output'],
      item['result'],
      item['reason'],
    ]);
    if (direct != null) {
      return direct;
    }

    final content = item['content'];
    if (content is String && content.trim().isNotEmpty) {
      return content.trim();
    }
    if (content is List) {
      final parsed = _parseUserMessageContent(content);
      if (parsed.trim().isNotEmpty) {
        return parsed.trim();
      }
    }

    if (kind == 'tool' || kind == 'toolCall' || kind == 'mcpToolCall') {
      final tool = _firstNonEmptyString([item['tool'], item['name']]);
      return tool == null ? 'Tool event' : 'Tool call: $tool';
    }
    if (kind == 'commandExecution') {
      final command = _firstNonEmptyString([item['command']]);
      return command == null ? 'Command executed' : 'Ran command: $command';
    }
    if (kind == 'reasoning') {
      final summary = (item['summary'] as List? ?? const [])
          .map((entry) => entry.toString().trim())
          .where((entry) => entry.isNotEmpty)
          .join('\n');
      if (summary.isNotEmpty) {
        return summary;
      }
    }

    return _fallbackTimelineItemMessage(kind);
  }

  String _fallbackTimelineItemMessage(String kind) {
    return switch (kind) {
      'fileChange' || 'diff' => 'Proposed file changes',
      'approval' => 'Approval requested',
      'error' => 'Error event',
      'reasoning' => 'Reasoning',
      _ => 'System event',
    };
  }

  String? _firstNonEmptyString(Iterable<Object?> values) {
    for (final value in values) {
      final text = value?.toString().trim() ?? '';
      if (text.isNotEmpty) {
        return text;
      }
    }
    return null;
  }

  void _upsertThread(String workspaceId, ThreadSummary thread) {
    final list = [
      ...(state.threadsByWorkspace[workspaceId] ?? const <ThreadSummary>[]),
    ];
    final index = list.indexWhere((item) => item.id == thread.id);
    if (index >= 0) {
      list[index] = thread;
    } else {
      list.insert(0, thread);
    }

    final updated = Map<String, List<ThreadSummary>>.from(
      state.threadsByWorkspace,
    )..[workspaceId] = list;
    state = state.copyWith(threadsByWorkspace: updated);
    unawaited(_persistThreads());
  }

  void _removeThread(String workspaceId, String threadId) {
    final list = [
      ...(state.threadsByWorkspace[workspaceId] ?? const <ThreadSummary>[]),
    ];
    list.removeWhere((item) => item.id == threadId);
    final updated = Map<String, List<ThreadSummary>>.from(
      state.threadsByWorkspace,
    )..[workspaceId] = list;
    state = state.copyWith(threadsByWorkspace: updated);
    unawaited(_persistThreads());
  }

  Future<String> _backupFile({
    required String workspaceId,
    required String workspacePath,
    required String filePath,
    required String content,
  }) async {
    final supportDirectory = _logging.appLogFile.parent;
    final backupRoot = Directory(
      p.join(supportDirectory.path, 'backups', workspaceId),
    );
    await backupRoot.create(recursive: true);

    final timestamp = DateTime.now().millisecondsSinceEpoch;
    // ignore: deprecated_member_use
    final sanitizedPath = filePath.replaceAll(RegExp(r'[\\/:]'), '__');
    final backupFile = File(
      p.join(backupRoot.path, '${timestamp}_$sanitizedPath.bak'),
    );
    await backupFile.writeAsString(content, flush: true);

    _latestBackupByFile[_backupKey(workspaceId, filePath)] = backupFile.path;
    return backupFile.path;
  }

  File _resolveWorkspaceFile(String workspacePath, String filePath) {
    if (p.isAbsolute(filePath)) {
      return File(p.normalize(filePath));
    }
    return File(p.normalize(p.join(workspacePath, filePath)));
  }

  Future<ApprovalDecision> _requestApproval({
    required String workspaceId,
    required ApprovalType type,
    required String target,
    required String reason,
    bool bypassApproval = false,
  }) async {
    if (bypassApproval) {
      return ApprovalDecision.allowAlways;
    }

    final request = ApprovalRequest(
      id: _uuid.v4(),
      workspaceId: workspaceId,
      type: type,
      target: target,
      reason: reason,
      createdAt: DateTime.now(),
    );

    _upsertApproval(request);

    final completer = Completer<ApprovalDecision>();
    _approvalCompleters[request.id] = completer;
    return completer.future.timeout(
      const Duration(minutes: 10),
      onTimeout: () {
        _approvalCompleters.remove(request.id);
        return ApprovalDecision.denied;
      },
    );
  }

  void _upsertApproval(ApprovalRequest request) {
    final list = [...state.approvals];
    final index = list.indexWhere((item) => item.id == request.id);
    if (index >= 0) {
      list[index] = request;
    } else {
      list.insert(0, request);
    }
    state = state.copyWith(approvals: list);
    unawaited(_persistApprovals());
  }

  void _upsertUserInputRequest(UserInputRequest request) {
    final list = [...state.userInputRequests];
    final index = list.indexWhere(
      (item) =>
          item.id == request.id ||
          (item.workspaceId == request.workspaceId &&
              item.requestId == request.requestId),
    );
    if (index >= 0) {
      list[index] = request;
    } else {
      list.insert(0, request);
    }
    state = state.copyWith(userInputRequests: list);
  }

  Object? _rpcRequestIdFromMetadata(Map<String, dynamic> metadata) {
    final raw = metadata['rpcRequestId'];
    if (raw is num || raw is String) {
      return raw;
    }
    final asString = raw?.toString();
    if (asString == null || asString.trim().isEmpty) {
      return null;
    }
    final isNumeric = metadata['rpcRequestIdIsNumeric'] == true;
    if (!isNumeric) {
      return asString;
    }
    return int.tryParse(asString) ?? asString;
  }

  Map<String, dynamic> _serverApprovalResponsePayload(
    ApprovalDecision decision,
  ) {
    String mappedDecision = 'decline';
    if (decision == ApprovalDecision.allowOnce) {
      mappedDecision = 'accept';
    } else if (decision == ApprovalDecision.allowAlways) {
      mappedDecision = 'acceptForSession';
    }
    return {'decision': mappedDecision};
  }

  WorkspacePolicy _policyAfterAllowAlways(
    WorkspacePolicy current,
    ApprovalRequest request,
  ) {
    if (request.type == ApprovalType.fileWrite) {
      final set = {...current.allowedPaths, request.target};
      return current.copyWith(
        allowedPaths: set.toList()..sort(),
        updatedAt: DateTime.now(),
      );
    }

    if (request.type == ApprovalType.command) {
      final set = {...current.allowedCommands, request.target};
      return current.copyWith(
        allowedCommands: set.toList()..sort(),
        updatedAt: DateTime.now(),
      );
    }

    return current.copyWith(updatedAt: DateTime.now());
  }

  Future<void> _addAudit(
    String workspaceId,
    String action,
    String details,
  ) async {
    final entry = AuditEntry(
      id: _uuid.v4(),
      workspaceId: workspaceId,
      timestamp: DateTime.now(),
      action: action,
      details: details,
    );

    final entries = [entry, ...state.auditEntries];
    state = state.copyWith(auditEntries: entries);
    await _logging.logAudit(entry);
    await _persistAuditEntries();
  }

  Future<void> _ensurePolicy(String workspaceId) async {
    if (state.policiesByWorkspace.containsKey(workspaceId)) {
      return;
    }
    final policies = Map<String, WorkspacePolicy>.from(
      state.policiesByWorkspace,
    )..[workspaceId] = WorkspacePolicy.defaultFor(workspaceId);
    state = state.copyWith(policiesByWorkspace: policies);
    await _persistPolicies();
  }

  List<String> _csvToList(String value) {
    return value
        .split(',')
        .map((entry) => entry.trim())
        .where((entry) => entry.isNotEmpty)
        .toList();
  }

  String _contentHash(String content) {
    var hash = 0;
    for (final unit in content.codeUnits) {
      hash = ((hash << 5) - hash + unit) & 0x7fffffff;
    }
    return hash.toRadixString(16);
  }

  String _backupKey(String workspaceId, String filePath) {
    return '$workspaceId::$filePath';
  }

  String _fileChangeItemKey(String workspaceId, String itemId) {
    return '$workspaceId::$itemId';
  }

  Future<void> _persistAll() async {
    await Future.wait([
      _persistWorkspaces(),
      _persistPolicies(),
      _persistThreads(),
      _persistTimeline(),
      _persistChanges(),
      _persistApprovals(),
      _persistAuditEntries(),
      _persistGitSnapshots(),
      _persistSettings(),
    ]);
  }

  Future<void> _persistWorkspaces() {
    return _persistence.saveWorkspaces(state.workspaces);
  }

  Future<void> _persistPolicies() {
    return _persistence.savePolicies(state.policiesByWorkspace.values.toList());
  }

  Future<void> _persistThreads() {
    return _persistence.saveThreads(state.threadsByWorkspace);
  }

  Future<void> _persistTimeline() {
    return _persistence.saveTimeline(state.timelineByThread);
  }

  Future<void> _persistChanges() {
    return _persistence.saveProposedChanges(state.proposedChanges);
  }

  Future<void> _persistApprovals() {
    return _persistence.saveApprovals(state.approvals);
  }

  Future<void> _persistAuditEntries() {
    return _persistence.saveAuditEntries(state.auditEntries);
  }

  Future<void> _persistGitSnapshots() {
    return _persistence.saveGitSnapshots(
      state.gitSnapshotsByWorkspace.values.toList(),
    );
  }

  Future<void> _persistSettings() {
    return _persistence.saveSettings(state.settings);
  }
}

extension<T> on Iterable<T> {
  T? get firstOrNull {
    for (final value in this) {
      return value;
    }
    return null;
  }
}

String _timelineKey(String workspaceId, String threadId) =>
    '$workspaceId::$threadId';

String _approvalPolicyForPreset(ChatPermissionPreset preset) {
  return switch (preset) {
    ChatPermissionPreset.readOnly => 'on-request',
    ChatPermissionPreset.onRequest => 'on-request',
    ChatPermissionPreset.fullAccess => 'never',
  };
}

Map<String, dynamic> _sandboxPolicyForPreset(ChatPermissionPreset preset) {
  return switch (preset) {
    ChatPermissionPreset.readOnly => {'type': 'readOnly'},
    ChatPermissionPreset.onRequest => {
      'type': 'workspaceWrite',
      'writableRoots': <String>[],
      'networkAccess': false,
      'excludeTmpdirEnvVar': false,
      'excludeSlashTmp': false,
    },
    ChatPermissionPreset.fullAccess => {'type': 'dangerFullAccess'},
  };
}

String? _reasoningEffortWireValue(ChatReasoningEffort effort) {
  return switch (effort) {
    ChatReasoningEffort.none => 'none',
    ChatReasoningEffort.minimal => 'minimal',
    ChatReasoningEffort.low => 'low',
    ChatReasoningEffort.medium => 'medium',
    ChatReasoningEffort.high => 'high',
    ChatReasoningEffort.xhigh => 'xhigh',
  };
}
