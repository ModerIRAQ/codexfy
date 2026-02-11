import 'dart:convert';

import 'package:diff_match_patch/diff_match_patch.dart';
import 'package:flutter/material.dart';
import 'package:flutter_highlight/flutter_highlight.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../controllers/app_controller.dart';
import '../models/models.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final TextEditingController _messageController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _codexPathController = TextEditingController();
  final TextEditingController _secretController = TextEditingController();
  final TextEditingController _policyPathsController = TextEditingController();
  final TextEditingController _policyCommandsController =
      TextEditingController();

  bool _policyReadOnly = false;
  String? _loadedPolicyWorkspaceId;

  @override
  void dispose() {
    _messageController.dispose();
    _searchController.dispose();
    _codexPathController.dispose();
    _secretController.dispose();
    _policyPathsController.dispose();
    _policyCommandsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = ref.watch(appControllerProvider);
    final controller = ref.read(appControllerProvider.notifier);

    _syncController(_searchController, appState.settings.timelineSearch);
    _syncController(
      _codexPathController,
      appState.settings.codexExecutablePath ?? '',
    );
    _syncPolicyEditor(appState);

    final selectedWorkspace = appState.selectedWorkspace;
    final selectedThreadId = appState.selectedThreadId;
    final timelineEvents = _filteredTimeline(appState);

    return Scaffold(
      appBar: AppBar(
        title: const Text('codexfy'),
        actions: [
          IconButton(
            tooltip: 'Verify dependencies',
            icon: appState.doctorRunning
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.health_and_safety_outlined),
            onPressed: appState.doctorRunning ? null : controller.runDoctor,
          ),
          IconButton(
            tooltip: 'Export diagnostics zip',
            icon: appState.exportingDiagnostics
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.folder_zip_outlined),
            onPressed: appState.exportingDiagnostics
                ? null
                : controller.exportDiagnostics,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          if (appState.statusMessage != null || appState.lastError != null)
            _StatusBanner(
              message: appState.lastError ?? appState.statusMessage ?? '',
              isError: appState.lastError != null,
              onDismiss: controller.clearStatusMessage,
            ),
          Expanded(
            child: Row(
              children: [
                SizedBox(
                  width: 320,
                  child: _WorkspaceAndThreadPanel(
                    appState: appState,
                    onAddWorkspace: controller.pickAndAddWorkspace,
                    onRemoveWorkspace: selectedWorkspace == null
                        ? null
                        : () =>
                              controller.removeWorkspace(selectedWorkspace.id),
                    onSelectWorkspace: controller.selectWorkspace,
                    onCreateThread: () => controller.createThread(),
                    onSelectThread: controller.resumeThread,
                    onRestartCodex: selectedWorkspace == null
                        ? null
                        : () => controller.restartCodexForWorkspace(
                            selectedWorkspace.id,
                          ),
                    codexPathController: _codexPathController,
                    onSaveCodexPath: () => controller.updateCodexExecutablePath(
                      _codexPathController.text,
                    ),
                    secretController: _secretController,
                    onSaveSecret: () =>
                        controller.saveSecret(_secretController.text),
                  ),
                ),
                const VerticalDivider(width: 1),
                Expanded(
                  child: _TimelinePanel(
                    appState: appState,
                    selectedThreadId: selectedThreadId,
                    timelineEvents: timelineEvents,
                    messageController: _messageController,
                    searchController: _searchController,
                    onChangeFilter: controller.setTimelineFilter,
                    onSearchChanged: controller.setTimelineSearch,
                    onSend: () =>
                        controller.sendMessage(_messageController.text),
                    onNewThreadFromPrompt: () => controller.createThread(
                      initialPrompt: _messageController.text,
                    ),
                  ),
                ),
                const VerticalDivider(width: 1),
                SizedBox(
                  width: 440,
                  child: _RightPanel(
                    appState: appState,
                    policyReadOnly: _policyReadOnly,
                    policyPathsController: _policyPathsController,
                    policyCommandsController: _policyCommandsController,
                    onPolicyReadOnlyChanged: (value) {
                      setState(() {
                        _policyReadOnly = value;
                      });
                    },
                    onSavePolicy: selectedWorkspace == null
                        ? null
                        : () => controller.updatePolicy(
                            workspaceId: selectedWorkspace.id,
                            readOnlyMode: _policyReadOnly,
                            allowedPathsCsv: _policyPathsController.text,
                            allowedCommandsCsv: _policyCommandsController.text,
                          ),
                    onApplyChange: controller.applyChange,
                    onRejectChange: controller.rejectChange,
                    onRollbackFile: selectedWorkspace == null
                        ? null
                        : (filePath) => controller.rollbackFile(
                            selectedWorkspace.id,
                            filePath,
                          ),
                    onResolveApproval: controller.resolveApproval,
                    onToggleRawProtocol: controller.toggleRawProtocol,
                    onLoadGitDiff: controller.loadGitDiff,
                    onRestoreGitFile: controller.restoreGitFile,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<TimelineEvent> _filteredTimeline(AppState state) {
    final filter = state.settings.selectedFilter;
    const allowedTypes = {
      TimelineEventType.userMessage,
      TimelineEventType.agentMessage,
    };
    final effectiveFilter = allowedTypes.contains(filter) ? filter : null;
    final search = state.settings.timelineSearch.trim().toLowerCase();

    return state.selectedTimeline.where((event) {
      if (!allowedTypes.contains(event.type)) {
        return false;
      }
      if (effectiveFilter != null && event.type != effectiveFilter) {
        return false;
      }
      if (search.isNotEmpty) {
        final inMessage = event.message.toLowerCase().contains(search);
        final inMetadata = jsonEncode(
          event.metadata,
        ).toLowerCase().contains(search);
        if (!inMessage && !inMetadata) {
          return false;
        }
      }
      return true;
    }).toList()..sort((a, b) => a.timestamp.compareTo(b.timestamp));
  }

  void _syncController(TextEditingController controller, String value) {
    if (controller.text != value) {
      controller.value = controller.value.copyWith(
        text: value,
        selection: TextSelection.collapsed(offset: value.length),
      );
    }
  }

  void _syncPolicyEditor(AppState appState) {
    final workspaceId = appState.selectedWorkspaceId;
    if (workspaceId == null || workspaceId == _loadedPolicyWorkspaceId) {
      return;
    }

    final policy =
        appState.policiesByWorkspace[workspaceId] ??
        WorkspacePolicy.defaultFor(workspaceId);
    _loadedPolicyWorkspaceId = workspaceId;
    _policyReadOnly = policy.readOnlyMode;
    _syncController(_policyPathsController, policy.allowedPaths.join(', '));
    _syncController(
      _policyCommandsController,
      policy.allowedCommands.join(', '),
    );
  }
}

class _WorkspaceAndThreadPanel extends StatelessWidget {
  const _WorkspaceAndThreadPanel({
    required this.appState,
    required this.onAddWorkspace,
    required this.onRemoveWorkspace,
    required this.onSelectWorkspace,
    required this.onCreateThread,
    required this.onSelectThread,
    required this.onRestartCodex,
    required this.codexPathController,
    required this.onSaveCodexPath,
    required this.secretController,
    required this.onSaveSecret,
  });

  final AppState appState;
  final VoidCallback onAddWorkspace;
  final VoidCallback? onRemoveWorkspace;
  final ValueChanged<String> onSelectWorkspace;
  final VoidCallback onCreateThread;
  final ValueChanged<String> onSelectThread;
  final VoidCallback? onRestartCodex;
  final TextEditingController codexPathController;
  final VoidCallback onSaveCodexPath;
  final TextEditingController secretController;
  final VoidCallback onSaveSecret;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Theme.of(context).colorScheme.surface,
      child: Column(
        children: [
          _DoctorCard(report: appState.dependencyReport),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Codex executable path',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: codexPathController,
                  decoration: const InputDecoration(
                    isDense: true,
                    hintText: 'Leave empty to use PATH',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonal(
                    onPressed: onSaveCodexPath,
                    child: const Text('Save Codex Path'),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Secure token storage',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: secretController,
                  obscureText: true,
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: appState.hasStoredSecret
                        ? 'Token exists. Enter to replace.'
                        : 'Token (optional)',
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonal(
                    onPressed: onSaveSecret,
                    child: Text(
                      appState.hasStoredSecret
                          ? 'Update Stored Token'
                          : 'Store Token',
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Workspaces',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: 'Add workspace',
                  onPressed: onAddWorkspace,
                  icon: const Icon(Icons.create_new_folder_outlined),
                ),
                IconButton(
                  tooltip: 'Remove selected workspace',
                  onPressed: onRemoveWorkspace,
                  icon: const Icon(Icons.delete_outline),
                ),
                IconButton(
                  tooltip: 'Restart codex session',
                  onPressed: onRestartCodex,
                  icon: const Icon(Icons.restart_alt_outlined),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 2,
            child: ListView.builder(
              itemCount: appState.workspaces.length,
              itemBuilder: (context, index) {
                final workspace = appState.workspaces[index];
                final selected = workspace.id == appState.selectedWorkspaceId;
                final status = appState.codexStatusByWorkspace[workspace.id];
                final subtitle = [
                  workspace.gitBranch ?? 'No branch',
                  workspace.gitDirty ? 'dirty' : 'clean',
                  status?.running == true
                      ? 'server: running'
                      : 'server: stopped',
                ].join(' | ');

                return Card(
                  margin: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  color: selected
                      ? Theme.of(context).colorScheme.primaryContainer
                      : null,
                  child: ListTile(
                    dense: true,
                    selected: selected,
                    onTap: () => onSelectWorkspace(workspace.id),
                    title: Text(
                      workspace.path,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing:
                        status?.restartAttempts != null &&
                            (status?.restartAttempts ?? 0) > 0
                        ? CircleAvatar(
                            radius: 10,
                            child: Text('${status?.restartAttempts ?? 0}'),
                          )
                        : null,
                  ),
                );
              },
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Threads',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                FilledButton.tonalIcon(
                  onPressed: appState.selectedWorkspaceId == null
                      ? null
                      : onCreateThread,
                  icon: const Icon(Icons.add_comment_outlined),
                  label: const Text('New'),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 1,
            child: ListView.builder(
              itemCount: appState.selectedWorkspaceThreads.length,
              itemBuilder: (context, index) {
                final thread = appState.selectedWorkspaceThreads[index];
                final selected = thread.id == appState.selectedThreadId;
                return ListTile(
                  dense: true,
                  selected: selected,
                  title: Text(
                    thread.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    '${thread.status.name} | ${DateFormat.Hm().format(thread.updatedAt)}',
                  ),
                  onTap: () => onSelectThread(thread.id),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _DoctorCard extends StatelessWidget {
  const _DoctorCard({required this.report});

  final DependencyReport report;

  @override
  Widget build(BuildContext context) {
    final items = [report.codex, report.codexAppServer, report.git];
    return Card(
      margin: const EdgeInsets.all(12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Doctor', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            for (final item in items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Icon(
                      switch (item.state) {
                        DependencyState.ok => Icons.check_circle,
                        DependencyState.missing => Icons.error,
                        DependencyState.unknown => Icons.help_outline,
                      },
                      size: 18,
                      color: switch (item.state) {
                        DependencyState.ok => Colors.green,
                        DependencyState.missing => Colors.red,
                        DependencyState.unknown => Colors.orange,
                      },
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${item.name}: ${item.version ?? item.message ?? item.state.name}',
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TimelinePanel extends StatelessWidget {
  const _TimelinePanel({
    required this.appState,
    required this.selectedThreadId,
    required this.timelineEvents,
    required this.messageController,
    required this.searchController,
    required this.onChangeFilter,
    required this.onSearchChanged,
    required this.onSend,
    required this.onNewThreadFromPrompt,
  });

  final AppState appState;
  final String? selectedThreadId;
  final List<TimelineEvent> timelineEvents;
  final TextEditingController messageController;
  final TextEditingController searchController;
  final ValueChanged<TimelineEventType?> onChangeFilter;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onSend;
  final VoidCallback onNewThreadFromPrompt;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            selectedThreadId == null
                ? 'Select a workspace and thread'
                : 'Timeline: $selectedThreadId',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              SizedBox(
                width: 210,
                child: DropdownButtonFormField<TimelineEventType?>(
                  key: ValueKey(appState.settings.selectedFilter),
                  // ignore: deprecated_member_use
                  value: appState.settings.selectedFilter,
                  items: [
                    const DropdownMenuItem<TimelineEventType?>(
                      value: null,
                      child: Text('All events'),
                    ),
                    ...const [
                      TimelineEventType.userMessage,
                      TimelineEventType.agentMessage,
                    ].map(
                      (type) => DropdownMenuItem<TimelineEventType?>(
                        value: type,
                        child: Text(type.name),
                      ),
                    ),
                  ],
                  onChanged: onChangeFilter,
                  decoration: const InputDecoration(
                    labelText: 'Filter',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: searchController,
                  onChanged: onSearchChanged,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    isDense: true,
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Search timeline',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
              child: timelineEvents.isEmpty
                  ? const Center(
                      child: Text('No events yet. Start by sending a message.'),
                    )
                  : ListView.builder(
                      reverse: true,
                      itemCount: timelineEvents.length,
                      itemBuilder: (context, index) {
                        final event =
                            timelineEvents[timelineEvents.length - 1 - index];
                        return _TimelineEventTile(event: event);
                      },
                    ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  controller: messageController,
                  minLines: 2,
                  maxLines: 6,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    hintText: 'Ask Codex to plan or edit files...',
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Column(
                children: [
                  FilledButton.icon(
                    onPressed:
                        appState.sendingMessage || selectedThreadId == null
                        ? null
                        : onSend,
                    icon: const Icon(Icons.send_outlined),
                    label: const Text('Send'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: appState.sendingMessage
                        ? null
                        : onNewThreadFromPrompt,
                    icon: const Icon(Icons.add_circle_outline),
                    label: const Text('New Thread'),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TimelineEventTile extends StatelessWidget {
  const _TimelineEventTile({required this.event});

  final TimelineEvent event;

  @override
  Widget build(BuildContext context) {
    final icon = switch (event.type) {
      TimelineEventType.userMessage => Icons.person_outline,
      TimelineEventType.agentMessage => Icons.smart_toy_outlined,
      TimelineEventType.toolCall => Icons.build_outlined,
      TimelineEventType.diff => Icons.compare_arrows_outlined,
      TimelineEventType.approval => Icons.gavel_outlined,
      TimelineEventType.error => Icons.error_outline,
      TimelineEventType.system => Icons.info_outline,
    };

    final color = switch (event.type) {
      TimelineEventType.userMessage => Colors.blue,
      TimelineEventType.agentMessage => Colors.teal,
      TimelineEventType.toolCall => Colors.indigo,
      TimelineEventType.diff => Colors.deepOrange,
      TimelineEventType.approval => Colors.amber.shade800,
      TimelineEventType.error => Colors.red,
      TimelineEventType.system => Colors.grey,
    };

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${event.type.name} • ${DateFormat.Hms().format(event.timestamp)}',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (event.type == TimelineEventType.userMessage ||
                event.type == TimelineEventType.agentMessage)
              MarkdownBody(data: event.message)
            else
              SelectableText(event.message),
          ],
        ),
      ),
    );
  }
}

class _RightPanel extends StatelessWidget {
  const _RightPanel({
    required this.appState,
    required this.policyReadOnly,
    required this.policyPathsController,
    required this.policyCommandsController,
    required this.onPolicyReadOnlyChanged,
    required this.onSavePolicy,
    required this.onApplyChange,
    required this.onRejectChange,
    required this.onRollbackFile,
    required this.onResolveApproval,
    required this.onToggleRawProtocol,
    required this.onLoadGitDiff,
    required this.onRestoreGitFile,
  });

  final AppState appState;
  final bool policyReadOnly;
  final TextEditingController policyPathsController;
  final TextEditingController policyCommandsController;
  final ValueChanged<bool> onPolicyReadOnlyChanged;
  final VoidCallback? onSavePolicy;
  final ValueChanged<String> onApplyChange;
  final ValueChanged<String> onRejectChange;
  final ValueChanged<String>? onRollbackFile;
  final void Function(String, ApprovalDecision) onResolveApproval;
  final ValueChanged<bool> onToggleRawProtocol;
  final ValueChanged<String> onLoadGitDiff;
  final ValueChanged<String> onRestoreGitFile;

  @override
  Widget build(BuildContext context) {
    final snapshot = appState.selectedWorkspaceId == null
        ? null
        : appState.gitSnapshotsByWorkspace[appState.selectedWorkspaceId!];

    return DefaultTabController(
      length: 6,
      child: Column(
        children: [
          const TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: 'Changes'),
              Tab(text: 'Approvals'),
              Tab(text: 'Git'),
              Tab(text: 'Policy'),
              Tab(text: 'Logs'),
              Tab(text: 'Audit'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _ChangesTab(
                  appState: appState,
                  onApplyChange: onApplyChange,
                  onRejectChange: onRejectChange,
                  onRollbackFile: onRollbackFile,
                ),
                _ApprovalsTab(
                  appState: appState,
                  onResolveApproval: onResolveApproval,
                ),
                _GitTab(
                  snapshot: snapshot,
                  selectedDiffFile: appState.selectedGitDiffFile,
                  diffPreview: appState.gitDiffPreview,
                  onLoadDiff: onLoadGitDiff,
                  onRestoreFile: onRestoreGitFile,
                ),
                _PolicyTab(
                  readOnly: policyReadOnly,
                  pathsController: policyPathsController,
                  commandsController: policyCommandsController,
                  onReadOnlyChanged: onPolicyReadOnlyChanged,
                  onSave: onSavePolicy,
                ),
                _LogsTab(
                  enabled: appState.settings.showRawProtocol,
                  lines: appState.rawProtocolLines,
                  onToggle: onToggleRawProtocol,
                ),
                _AuditTab(entries: appState.auditEntries),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ChangesTab extends StatelessWidget {
  const _ChangesTab({
    required this.appState,
    required this.onApplyChange,
    required this.onRejectChange,
    required this.onRollbackFile,
  });

  final AppState appState;
  final ValueChanged<String> onApplyChange;
  final ValueChanged<String> onRejectChange;
  final ValueChanged<String>? onRollbackFile;

  @override
  Widget build(BuildContext context) {
    final changes = appState.selectedWorkspaceChanges;
    if (changes.isEmpty) {
      return const Center(child: Text('No proposed changes'));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(8),
      itemCount: changes.length,
      itemBuilder: (context, index) {
        final change = changes[index];
        final diff = DiffMatchPatch().diff(
          change.originalContent,
          change.proposedContent,
        );
        final addedCount = diff
            .where((part) => part.operation == DIFF_INSERT)
            .fold<int>(0, (sum, part) => sum + part.text.length);
        final removedCount = diff
            .where((part) => part.operation == DIFF_DELETE)
            .fold<int>(0, (sum, part) => sum + part.text.length);

        return Card(
          margin: const EdgeInsets.symmetric(vertical: 6),
          child: ExpansionTile(
            title: Text(change.filePath),
            subtitle: Text(
              '${change.status.name} | +$addedCount / -$removedCount',
            ),
            childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            children: [
              if (change.conflictReason != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(8),
                  color: Colors.red.withValues(alpha: 0.08),
                  child: Text(change.conflictReason!),
                ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _CodePane(
                      title: 'Original',
                      code: change.originalContent,
                      language: _languageForFile(change.filePath),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _CodePane(
                      title: 'Proposed',
                      code: change.proposedContent,
                      language: _languageForFile(change.filePath),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.tonalIcon(
                    onPressed: change.status == ChangeStatus.applied
                        ? null
                        : () => onApplyChange(change.id),
                    icon: const Icon(Icons.check),
                    label: const Text('Apply'),
                  ),
                  OutlinedButton.icon(
                    onPressed: change.status == ChangeStatus.rejected
                        ? null
                        : () => onRejectChange(change.id),
                    icon: const Icon(Icons.close),
                    label: const Text('Reject'),
                  ),
                  if (onRollbackFile != null)
                    OutlinedButton.icon(
                      onPressed: () => onRollbackFile!(change.filePath),
                      icon: const Icon(Icons.undo),
                      label: const Text('Rollback'),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ApprovalsTab extends StatelessWidget {
  const _ApprovalsTab({
    required this.appState,
    required this.onResolveApproval,
  });

  final AppState appState;
  final void Function(String, ApprovalDecision) onResolveApproval;

  @override
  Widget build(BuildContext context) {
    if (appState.pendingApprovals.isEmpty) {
      return const Center(child: Text('No pending approvals'));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(8),
      itemCount: appState.pendingApprovals.length,
      itemBuilder: (context, index) {
        final approval = appState.pendingApprovals[index];
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${approval.type.name}: ${approval.target}',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 6),
                Text(approval.reason),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton(
                      onPressed: () => onResolveApproval(
                        approval.id,
                        ApprovalDecision.allowOnce,
                      ),
                      child: const Text('Allow Once'),
                    ),
                    FilledButton.tonal(
                      onPressed: () => onResolveApproval(
                        approval.id,
                        ApprovalDecision.allowAlways,
                      ),
                      child: const Text('Allow Always'),
                    ),
                    OutlinedButton(
                      onPressed: () => onResolveApproval(
                        approval.id,
                        ApprovalDecision.denied,
                      ),
                      child: const Text('Reject'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _GitTab extends StatelessWidget {
  const _GitTab({
    required this.snapshot,
    required this.selectedDiffFile,
    required this.diffPreview,
    required this.onLoadDiff,
    required this.onRestoreFile,
  });

  final GitSnapshot? snapshot;
  final String? selectedDiffFile;
  final String? diffPreview;
  final ValueChanged<String> onLoadDiff;
  final ValueChanged<String> onRestoreFile;

  @override
  Widget build(BuildContext context) {
    if (snapshot == null) {
      return const Center(child: Text('Select a workspace'));
    }

    if (!snapshot!.isRepo) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: Text(snapshot!.error ?? 'Not a git repository.'),
      );
    }

    final files = snapshot!.allChanged;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            'Branch: ${snapshot!.branch ?? 'unknown'} | '
            'Staged ${snapshot!.staged.length} | '
            'Unstaged ${snapshot!.unstaged.length} | '
            'Untracked ${snapshot!.untracked.length}',
          ),
        ),
        const Divider(height: 1),
        SizedBox(
          height: 180,
          child: ListView.builder(
            itemCount: files.length,
            itemBuilder: (context, index) {
              final file = files[index];
              return ListTile(
                dense: true,
                selected: selectedDiffFile == file,
                title: Text(file),
                trailing: Wrap(
                  spacing: 6,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.visibility_outlined),
                      tooltip: 'View diff',
                      onPressed: () => onLoadDiff(file),
                    ),
                    IconButton(
                      icon: const Icon(Icons.restore),
                      tooltip: 'Restore file',
                      onPressed: () => onRestoreFile(file),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                border: Border.all(color: Theme.of(context).dividerColor),
                borderRadius: BorderRadius.circular(8),
              ),
              child: SingleChildScrollView(
                child: SelectableText(
                  diffPreview ?? 'Select a file to inspect git diff.',
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PolicyTab extends StatelessWidget {
  const _PolicyTab({
    required this.readOnly,
    required this.pathsController,
    required this.commandsController,
    required this.onReadOnlyChanged,
    required this.onSave,
  });

  final bool readOnly;
  final TextEditingController pathsController;
  final TextEditingController commandsController;
  final ValueChanged<bool> onReadOnlyChanged;
  final VoidCallback? onSave;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Read-only mode'),
            value: readOnly,
            onChanged: onReadOnlyChanged,
          ),
          TextField(
            controller: pathsController,
            maxLines: 3,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              labelText: 'Allowed paths (comma-separated prefixes)',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: commandsController,
            maxLines: 3,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              labelText: 'Allowed commands (comma-separated prefixes)',
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: onSave,
              child: const Text('Save Policy'),
            ),
          ),
        ],
      ),
    );
  }
}

class _LogsTab extends StatelessWidget {
  const _LogsTab({
    required this.enabled,
    required this.lines,
    required this.onToggle,
  });

  final bool enabled;
  final List<String> lines;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SwitchListTile(
          title: const Text('Show raw protocol JSONL'),
          value: enabled,
          onChanged: onToggle,
        ),
        Expanded(
          child: enabled
              ? ListView.builder(
                  itemCount: lines.length,
                  itemBuilder: (context, index) {
                    final line = lines[lines.length - index - 1];
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      child: SelectableText(
                        line,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                        ),
                      ),
                    );
                  },
                )
              : const Center(
                  child: Text('Enable raw protocol view to inspect JSONL'),
                ),
        ),
      ],
    );
  }
}

class _AuditTab extends StatelessWidget {
  const _AuditTab({required this.entries});

  final List<AuditEntry> entries;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return const Center(child: Text('No audit entries yet'));
    }

    return ListView.builder(
      itemCount: entries.length,
      itemBuilder: (context, index) {
        final entry = entries[index];
        return ListTile(
          dense: true,
          title: Text('${entry.action} (${entry.workspaceId})'),
          subtitle: Text(
            '${DateFormat.yMd().add_Hms().format(entry.timestamp)}\n${entry.details}',
          ),
          isThreeLine: true,
        );
      },
    );
  }
}

class _CodePane extends StatelessWidget {
  const _CodePane({
    required this.title,
    required this.code,
    required this.language,
  });

  final String title;
  final String code;
  final String language;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(title, style: Theme.of(context).textTheme.labelLarge),
          ),
          const Divider(height: 1),
          SizedBox(
            height: 220,
            child: SingleChildScrollView(
              child: HighlightView(
                code,
                language: language,
                padding: const EdgeInsets.all(10),
                textStyle: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({
    required this.message,
    required this.isError,
    required this.onDismiss,
  });

  final String message;
  final bool isError;
  final Future<void> Function() onDismiss;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isError
          ? Theme.of(context).colorScheme.errorContainer
          : Theme.of(context).colorScheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            Expanded(child: Text(message)),
            TextButton(
              onPressed: () {
                onDismiss();
              },
              child: const Text('Dismiss'),
            ),
          ],
        ),
      ),
    );
  }
}

String _languageForFile(String path) {
  final extension = path.split('.').last.toLowerCase();
  return switch (extension) {
    'dart' => 'dart',
    'js' => 'javascript',
    'ts' => 'typescript',
    'py' => 'python',
    'java' => 'java',
    'kt' => 'kotlin',
    'md' => 'markdown',
    'json' => 'json',
    'yaml' || 'yml' => 'yaml',
    'rs' => 'rust',
    'go' => 'go',
    'cpp' || 'cc' || 'cxx' => 'cpp',
    'c' => 'c',
    _ => 'plaintext',
  };
}
