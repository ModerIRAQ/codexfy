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
  static const int _maxThreadsPerWorkspace = 200;
  static const int _maxTimelineThreads = 120;
  static const int _maxTimelineEventsPerThread = 400;
  static const int _maxProposedChanges = 600;
  static const int _maxApprovals = 300;
  static const int _maxAuditEntries = 1200;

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

    final threadsByWorkspaceRaw = _asStringDynamicMap(
      _box.get(_keyThreadsByWorkspace),
    );
    final timelineByThreadRaw = _asStringDynamicMap(
      _box.get(_keyTimelineByThread),
    );

    final threadsByWorkspace = <String, List<ThreadSummary>>{};
    for (final entry in threadsByWorkspaceRaw.entries) {
      final threads = _asTailMapList(
        entry.value,
        _maxThreadsPerWorkspace,
      ).map(ThreadSummary.fromJson).toList();
      threadsByWorkspace[entry.key] = threads;
    }

    final timelineEntries = <MapEntry<String, List<TimelineEvent>>>[];
    for (final entry in timelineByThreadRaw.entries) {
      final events = _asTailMapList(
        entry.value,
        _maxTimelineEventsPerThread,
      ).map(TimelineEvent.fromJson).toList();
      if (events.isEmpty) {
        continue;
      }
      timelineEntries.add(MapEntry(entry.key, events));
    }
    timelineEntries.sort(
      (a, b) => _latestTimelineTimestamp(
        b.value,
      ).compareTo(_latestTimelineTimestamp(a.value)),
    );
    final timelineByThread = <String, List<TimelineEvent>>{};
    for (final entry in timelineEntries.take(_maxTimelineThreads)) {
      timelineByThread[entry.key] = entry.value;
    }

    final settingsJson = _asStringDynamicMap(_box.get(_keySettings));

    return PersistedState(
      workspaces: workspaceMaps.map(Workspace.fromJson).toList(),
      policies: policyMaps.map(WorkspacePolicy.fromJson).toList(),
      threadsByWorkspace: threadsByWorkspace,
      timelineByThread: timelineByThread,
      proposedChanges: _tail(
        changeMaps.map(ProposedChange.fromJson).toList(),
        _maxProposedChanges,
      ),
      approvals: _tail(
        approvalMaps.map(ApprovalRequest.fromJson).toList(),
        _maxApprovals,
      ),
      auditEntries: _tail(
        auditMaps.map(AuditEntry.fromJson).toList(),
        _maxAuditEntries,
      ),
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

  Future<void> saveThreads(
    Map<String, List<ThreadSummary>> threadsByWorkspace,
  ) {
    final data = <String, dynamic>{};
    for (final entry in threadsByWorkspace.entries) {
      data[entry.key] = _tail(
        entry.value,
        _maxThreadsPerWorkspace,
      ).map((thread) => thread.toJson()).toList();
    }
    return _box.put(_keyThreadsByWorkspace, data);
  }

  Future<void> saveTimeline(Map<String, List<TimelineEvent>> timelineByThread) {
    final timelineEntries =
        timelineByThread.entries
            .where((entry) => entry.value.isNotEmpty)
            .toList()
          ..sort(
            (a, b) => _latestTimelineTimestamp(
              b.value,
            ).compareTo(_latestTimelineTimestamp(a.value)),
          );

    final data = <String, dynamic>{};
    for (final entry in timelineEntries.take(_maxTimelineThreads)) {
      data[entry.key] = _tail(
        entry.value,
        _maxTimelineEventsPerThread,
      ).map((event) => event.toJson()).toList();
    }
    return _box.put(_keyTimelineByThread, data);
  }

  Future<void> saveProposedChanges(List<ProposedChange> proposedChanges) {
    return _box.put(
      _keyProposedChanges,
      _tail(
        proposedChanges,
        _maxProposedChanges,
      ).map((change) => change.toJson()).toList(),
    );
  }

  Future<void> saveApprovals(List<ApprovalRequest> approvals) {
    return _box.put(
      _keyApprovals,
      _tail(
        approvals,
        _maxApprovals,
      ).map((approval) => approval.toJson()).toList(),
    );
  }

  Future<void> saveAuditEntries(List<AuditEntry> entries) {
    return _box.put(
      _keyAuditEntries,
      _tail(entries, _maxAuditEntries).map((entry) => entry.toJson()).toList(),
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
    final parsed = <Map<String, dynamic>>[];
    for (final value in rawList) {
      if (value is! Map) {
        continue;
      }
      try {
        parsed.add(Map<String, dynamic>.from(value));
      } catch (_) {
        // Skip malformed entries and continue loading.
      }
    }
    return parsed;
  }

  List<Map<String, dynamic>> _asTailMapList(dynamic source, int maxItems) {
    final rawList = source as List? ?? const [];
    if (rawList.isEmpty) {
      return const [];
    }

    final start = rawList.length <= maxItems ? 0 : rawList.length - maxItems;
    final parsed = <Map<String, dynamic>>[];
    for (var index = start; index < rawList.length; index += 1) {
      final value = rawList[index];
      if (value is! Map) {
        continue;
      }
      try {
        parsed.add(Map<String, dynamic>.from(value));
      } catch (_) {
        // Skip malformed entries and continue loading.
      }
    }
    return parsed;
  }

  Map<String, dynamic> _asStringDynamicMap(dynamic source) {
    final rawMap = source as Map? ?? const {};
    final parsed = <String, dynamic>{};
    for (final entry in rawMap.entries) {
      final key = entry.key?.toString().trim() ?? '';
      if (key.isEmpty) {
        continue;
      }
      parsed[key] = entry.value;
    }
    return parsed;
  }

  List<T> _tail<T>(List<T> source, int maxItems) {
    if (source.length <= maxItems) {
      return source;
    }
    return source.sublist(source.length - maxItems);
  }

  DateTime _latestTimelineTimestamp(List<TimelineEvent> events) {
    var latest = DateTime.fromMillisecondsSinceEpoch(0);
    for (final event in events) {
      if (event.timestamp.isAfter(latest)) {
        latest = event.timestamp;
      }
    }
    return latest;
  }
}
