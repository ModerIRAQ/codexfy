import 'package:hive_flutter/hive_flutter.dart';

import '../models/models.dart';

class PersistenceService {
  static const String _boxName = 'codexfy_state';
  static const String _keyWorkspaces = 'workspaces';
  static const String _keyPolicies = 'policies';
  static const String _keyThreadsByWorkspace = 'threads_by_workspace';
  static const String _keyTimelineByThread = 'timeline_by_thread';
  static const String _keyProposedChanges = 'proposed_changes';
  static const String _keyApprovals = 'approvals';
  static const String _keyAuditEntries = 'audit_entries';
  static const String _keyGitSnapshots = 'git_snapshots';
  static const String _keySettings = 'settings';

  late final Box<dynamic> _box;

  Future<void> initialize() async {
    await Hive.initFlutter();
    _box = await Hive.openBox<dynamic>(_boxName);
  }

  Future<PersistedState> loadState() async {
    final workspaceMaps = _asMapList(_box.get(_keyWorkspaces));
    final policyMaps = _asMapList(_box.get(_keyPolicies));
    final changeMaps = _asMapList(_box.get(_keyProposedChanges));
    final approvalMaps = _asMapList(_box.get(_keyApprovals));
    final auditMaps = _asMapList(_box.get(_keyAuditEntries));
    final gitMaps = _asMapList(_box.get(_keyGitSnapshots));

    final threadsByWorkspaceRaw =
        Map<String, dynamic>.from(_box.get(_keyThreadsByWorkspace) as Map? ?? {});
    final timelineByThreadRaw =
        Map<String, dynamic>.from(_box.get(_keyTimelineByThread) as Map? ?? {});

    final threadsByWorkspace = <String, List<ThreadSummary>>{};
    for (final entry in threadsByWorkspaceRaw.entries) {
      threadsByWorkspace[entry.key] =
          _asMapList(entry.value).map(ThreadSummary.fromJson).toList();
    }

    final timelineByThread = <String, List<TimelineEvent>>{};
    for (final entry in timelineByThreadRaw.entries) {
      timelineByThread[entry.key] =
          _asMapList(entry.value).map(TimelineEvent.fromJson).toList();
    }

    final settingsJson =
        Map<String, dynamic>.from(_box.get(_keySettings) as Map? ?? {});

    return PersistedState(
      workspaces: workspaceMaps.map(Workspace.fromJson).toList(),
      policies: policyMaps.map(WorkspacePolicy.fromJson).toList(),
      threadsByWorkspace: threadsByWorkspace,
      timelineByThread: timelineByThread,
      proposedChanges: changeMaps.map(ProposedChange.fromJson).toList(),
      approvals: approvalMaps.map(ApprovalRequest.fromJson).toList(),
      auditEntries: auditMaps.map(AuditEntry.fromJson).toList(),
      gitSnapshots: gitMaps.map(GitSnapshot.fromJson).toList(),
      settings: AppSettings.fromJson(settingsJson),
    );
  }

  Future<void> saveWorkspaces(List<Workspace> workspaces) {
    return _box.put(
      _keyWorkspaces,
      workspaces.map((workspace) => workspace.toJson()).toList(),
    );
  }

  Future<void> savePolicies(List<WorkspacePolicy> policies) {
    return _box.put(
      _keyPolicies,
      policies.map((policy) => policy.toJson()).toList(),
    );
  }

  Future<void> saveThreads(Map<String, List<ThreadSummary>> threadsByWorkspace) {
    final data = <String, dynamic>{};
    for (final entry in threadsByWorkspace.entries) {
      data[entry.key] = entry.value.map((thread) => thread.toJson()).toList();
    }
    return _box.put(_keyThreadsByWorkspace, data);
  }

  Future<void> saveTimeline(Map<String, List<TimelineEvent>> timelineByThread) {
    final data = <String, dynamic>{};
    for (final entry in timelineByThread.entries) {
      data[entry.key] = entry.value.map((event) => event.toJson()).toList();
    }
    return _box.put(_keyTimelineByThread, data);
  }

  Future<void> saveProposedChanges(List<ProposedChange> proposedChanges) {
    return _box.put(
      _keyProposedChanges,
      proposedChanges.map((change) => change.toJson()).toList(),
    );
  }

  Future<void> saveApprovals(List<ApprovalRequest> approvals) {
    return _box.put(
      _keyApprovals,
      approvals.map((approval) => approval.toJson()).toList(),
    );
  }

  Future<void> saveAuditEntries(List<AuditEntry> entries) {
    return _box.put(
      _keyAuditEntries,
      entries.map((entry) => entry.toJson()).toList(),
    );
  }

  Future<void> saveGitSnapshots(List<GitSnapshot> snapshots) {
    return _box.put(
      _keyGitSnapshots,
      snapshots.map((snapshot) => snapshot.toJson()).toList(),
    );
  }

  Future<void> saveSettings(AppSettings settings) {
    return _box.put(_keySettings, settings.toJson());
  }

  Future<void> close() async {
    if (_box.isOpen) {
      await _box.close();
    }
  }

  List<Map<String, dynamic>> _asMapList(dynamic source) {
    final rawList = source as List? ?? const [];
    return rawList
        .map((value) => Map<String, dynamic>.from(value as Map))
        .toList();
  }
}
