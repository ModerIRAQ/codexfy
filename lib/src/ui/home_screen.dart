import 'dart:convert';

import 'package:diff_match_patch/diff_match_patch.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
    final selectedTimelineKey =
        appState.selectedWorkspaceId != null && selectedThreadId != null
        ? '${appState.selectedWorkspaceId}::$selectedThreadId'
        : null;
    final hasActiveTurn =
        selectedTimelineKey != null &&
        appState.activeTurnIdByThread.containsKey(selectedTimelineKey);

    return Scaffold(
      appBar: AppBar(
        title: const Text('codexfy'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.tune_outlined),
            onPressed: _openSettingsDialog,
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
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 1360;
                return Row(
                  children: [
                    Flexible(
                      flex: compact ? 31 : 27,
                      child: _WorkspaceAndThreadPanel(
                        appState: appState,
                        onAddWorkspace: controller.pickAndAddWorkspace,
                        onRemoveWorkspace: selectedWorkspace == null
                            ? null
                            : () => controller.removeWorkspace(
                                selectedWorkspace.id,
                              ),
                        onSelectWorkspace: controller.selectWorkspace,
                        onCreateThread: (workspaceId) async {
                          if (appState.selectedWorkspaceId != workspaceId) {
                            await controller.selectWorkspace(workspaceId);
                          }
                          await controller.createThread();
                        },
                        onForkThread: (workspaceId, threadId) async {
                          if (appState.selectedWorkspaceId != workspaceId) {
                            await controller.selectWorkspace(workspaceId);
                          }
                          await controller.forkThread(threadId);
                        },
                        onArchiveThread: (workspaceId, threadId) async {
                          if (appState.selectedWorkspaceId != workspaceId) {
                            await controller.selectWorkspace(workspaceId);
                          }
                          await controller.archiveThread(threadId);
                        },
                        onUnarchiveThread: (workspaceId, threadId) async {
                          if (appState.selectedWorkspaceId != workspaceId) {
                            await controller.selectWorkspace(workspaceId);
                          }
                          await controller.unarchiveThread(threadId);
                        },
                        onSelectThread: (workspaceId, threadId) async {
                          if (appState.selectedWorkspaceId != workspaceId) {
                            await controller.selectWorkspace(workspaceId);
                          }
                          await controller.resumeThread(threadId);
                        },
                        onRestartCodex: selectedWorkspace == null
                            ? null
                            : () => controller.restartCodexForWorkspace(
                                selectedWorkspace.id,
                              ),
                      ),
                    ),
                    const VerticalDivider(width: 1),
                    Flexible(
                      flex: compact ? 39 : 43,
                      child: _TimelinePanel(
                        appState: appState,
                        selectedThreadId: selectedThreadId,
                        timelineEvents: timelineEvents,
                        messageController: _messageController,
                        searchController: _searchController,
                        canSend:
                            !appState.sendingMessage &&
                            appState.selectedWorkspaceId != null,
                        onChangeFilter: controller.setTimelineFilter,
                        onSearchChanged: controller.setTimelineSearch,
                        hasActiveTurn: hasActiveTurn,
                        onInterrupt: controller.interruptTurn,
                        onSend: () async {
                          final message = _messageController.text;
                          if (message.trim().isEmpty) {
                            return;
                          }
                          await controller.sendMessage(message);
                          if (!mounted) {
                            return;
                          }
                          _messageController.clear();
                        },
                        onNewThreadFromPrompt: () async {
                          final prompt = _messageController.text;
                          await controller.createThread(initialPrompt: prompt);
                          if (!mounted || prompt.trim().isEmpty) {
                            return;
                          }
                          _messageController.clear();
                        },
                      ),
                    ),
                    const VerticalDivider(width: 1),
                    Flexible(
                      flex: compact ? 30 : 30,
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
                                allowedCommandsCsv:
                                    _policyCommandsController.text,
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
                        onRespondUserInput: (
                          requestId,
                          answersByQuestion,
                        ) => controller.respondToUserInput(
                          requestId,
                          answersByQuestion: answersByQuestion,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openSettingsDialog() {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Consumer(
          builder: (context, ref, _) {
            final dialogState = ref.watch(appControllerProvider);
            final dialogController = ref.read(appControllerProvider.notifier);
            _syncController(
              _codexPathController,
              dialogState.settings.codexExecutablePath ?? '',
            );
            return _SettingsDialog(
              appState: dialogState,
              codexPathController: _codexPathController,
              secretController: _secretController,
              onRunDoctor: dialogController.runDoctor,
              onExportDiagnostics: dialogController.exportDiagnostics,
              onSaveCodexPath: () => dialogController.updateCodexExecutablePath(
                _codexPathController.text,
              ),
              onSaveSecret: () =>
                  dialogController.saveSecret(_secretController.text),
            );
          },
        );
      },
    );
  }

  List<TimelineEvent> _filteredTimeline(AppState state) {
    final filter = state.settings.selectedFilter;
    final search = state.settings.timelineSearch.trim().toLowerCase();

    return state.selectedTimeline.where((event) {
      if (filter != null && event.type != filter) {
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
    required this.onForkThread,
    required this.onArchiveThread,
    required this.onUnarchiveThread,
    required this.onSelectThread,
    required this.onRestartCodex,
  });

  final AppState appState;
  final VoidCallback onAddWorkspace;
  final VoidCallback? onRemoveWorkspace;
  final Future<void> Function(String workspaceId) onSelectWorkspace;
  final Future<void> Function(String workspaceId) onCreateThread;
  final Future<void> Function(String workspaceId, String threadId) onForkThread;
  final Future<void> Function(String workspaceId, String threadId)
  onArchiveThread;
  final Future<void> Function(String workspaceId, String threadId)
  onUnarchiveThread;
  final Future<void> Function(String workspaceId, String threadId)
  onSelectThread;
  final VoidCallback? onRestartCodex;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Theme.of(context).colorScheme.surface,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            child: Row(
              children: [
                Icon(
                  Icons.workspaces_outline,
                  size: 18,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 8),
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
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
              itemCount: appState.workspaces.length,
              itemBuilder: (context, index) {
                final workspace = appState.workspaces[index];
                final isSelected = workspace.id == appState.selectedWorkspaceId;
                final status = appState.codexStatusByWorkspace[workspace.id];
                final threads =
                    appState.threadsByWorkspace[workspace.id] ?? const [];
                final archivedThreads =
                    appState.archivedThreadsByWorkspace[workspace.id] ??
                    const [];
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
                  color: isSelected
                      ? Theme.of(context).colorScheme.primaryContainer
                      : null,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ListTile(
                        dense: true,
                        selected: isSelected,
                        onTap: () => onSelectWorkspace(workspace.id),
                        leading: Icon(
                          status?.running == true
                              ? Icons.radio_button_checked
                              : Icons.radio_button_unchecked,
                          size: 14,
                          color: status?.running == true
                              ? Theme.of(context).colorScheme.primary
                              : Theme.of(context).colorScheme.outline,
                        ),
                        title: Text(
                          _workspaceLabel(workspace.path),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              workspace.path,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            Text(
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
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
                      const Divider(height: 1),
                      if (threads.isEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'No active threads',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                        )
                      else
                        Padding(
                          padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                          child: Column(
                            children: [
                              for (final thread in threads)
                                ListTile(
                                  dense: true,
                                  contentPadding: const EdgeInsets.fromLTRB(
                                    18,
                                    0,
                                    4,
                                    0,
                                  ),
                                  selected:
                                      thread.id == appState.selectedThreadId,
                                  leading: Icon(
                                    Icons.subdirectory_arrow_right,
                                    size: 18,
                                    color: _threadStatusColor(
                                      thread.status,
                                      Theme.of(context).colorScheme,
                                    ),
                                  ),
                                  title: Text(
                                    thread.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  subtitle: Text(
                                    '${thread.status.name} | ${DateFormat.Hm().format(thread.updatedAt)}',
                                  ),
                                  trailing: PopupMenuButton<String>(
                                    tooltip: 'Thread actions',
                                    onSelected: (value) {
                                      if (value == 'fork') {
                                        onForkThread(workspace.id, thread.id);
                                      } else if (value == 'archive') {
                                        onArchiveThread(workspace.id, thread.id);
                                      }
                                    },
                                    itemBuilder: (context) => const [
                                      PopupMenuItem<String>(
                                        value: 'fork',
                                        child: Text('Fork'),
                                      ),
                                      PopupMenuItem<String>(
                                        value: 'archive',
                                        child: Text('Archive'),
                                      ),
                                    ],
                                  ),
                                  onTap: () =>
                                      onSelectThread(workspace.id, thread.id),
                                ),
                            ],
                          ),
                        ),
                      if (archivedThreads.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                          child: ExpansionTile(
                            dense: true,
                            title: Text(
                              'Archived (${archivedThreads.length})',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            children: [
                              for (final thread in archivedThreads)
                                ListTile(
                                  dense: true,
                                  contentPadding: const EdgeInsets.fromLTRB(
                                    18,
                                    0,
                                    8,
                                    0,
                                  ),
                                  leading: const Icon(
                                    Icons.archive_outlined,
                                    size: 16,
                                  ),
                                  title: Text(
                                    thread.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  subtitle: Text(
                                    DateFormat.yMd().add_Hm().format(
                                      thread.updatedAt,
                                    ),
                                  ),
                                  trailing: IconButton(
                                    icon: const Icon(Icons.unarchive_outlined),
                                    tooltip: 'Unarchive',
                                    onPressed: () =>
                                        onUnarchiveThread(workspace.id, thread.id),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: () => onCreateThread(workspace.id),
                            icon: const Icon(Icons.add_comment_outlined),
                            label: const Text('New Thread'),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsDialog extends StatelessWidget {
  const _SettingsDialog({
    required this.appState,
    required this.codexPathController,
    required this.secretController,
    required this.onRunDoctor,
    required this.onExportDiagnostics,
    required this.onSaveCodexPath,
    required this.onSaveSecret,
  });

  final AppState appState;
  final TextEditingController codexPathController;
  final TextEditingController secretController;
  final VoidCallback onRunDoctor;
  final VoidCallback onExportDiagnostics;
  final VoidCallback onSaveCodexPath;
  final VoidCallback onSaveSecret;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.settings_outlined),
          SizedBox(width: 8),
          Text('Settings'),
        ],
      ),
      content: SizedBox(
        width: 640,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Doctor & Diagnostics',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  FilledButton.icon(
                    onPressed: appState.doctorRunning ? null : onRunDoctor,
                    icon: appState.doctorRunning
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.health_and_safety_outlined),
                    label: const Text('Run Doctor'),
                  ),
                  OutlinedButton.icon(
                    onPressed: appState.exportingDiagnostics
                        ? null
                        : onExportDiagnostics,
                    icon: appState.exportingDiagnostics
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.folder_zip_outlined),
                    label: const Text('Export Diagnostics'),
                  ),
                ],
              ),
              _DoctorCard(report: appState.dependencyReport),
              const SizedBox(height: 12),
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
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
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
    required this.canSend,
    required this.hasActiveTurn,
    required this.onChangeFilter,
    required this.onSearchChanged,
    required this.onInterrupt,
    required this.onSend,
    required this.onNewThreadFromPrompt,
  });

  final AppState appState;
  final String? selectedThreadId;
  final List<TimelineEvent> timelineEvents;
  final TextEditingController messageController;
  final TextEditingController searchController;
  final bool canSend;
  final bool hasActiveTurn;
  final ValueChanged<TimelineEventType?> onChangeFilter;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onInterrupt;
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
                    ...TimelineEventType.values.map(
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
                child: Shortcuts(
                  shortcuts: const <ShortcutActivator, Intent>{
                    SingleActivator(LogicalKeyboardKey.enter):
                        _SendMessageIntent(),
                    SingleActivator(LogicalKeyboardKey.numpadEnter):
                        _SendMessageIntent(),
                  },
                  child: Actions(
                    actions: <Type, Action<Intent>>{
                      _SendMessageIntent: CallbackAction<_SendMessageIntent>(
                        onInvoke: (intent) {
                          if (canSend) {
                            onSend();
                          }
                          return null;
                        },
                      ),
                    },
                    child: TextField(
                      controller: messageController,
                      minLines: 2,
                      maxLines: 6,
                      decoration: const InputDecoration(
                        hintText:
                            'Ask Codex to plan or edit files... (Enter to send, Shift+Enter for newline)',
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Column(
                children: [
                  FilledButton.icon(
                    onPressed: canSend ? onSend : null,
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
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: hasActiveTurn ? onInterrupt : null,
                    icon: const Icon(Icons.stop_circle_outlined),
                    label: const Text('Interrupt'),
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

class _SendMessageIntent extends Intent {
  const _SendMessageIntent();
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
    required this.onRespondUserInput,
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
  final Future<void> Function(String, Map<String, List<String>>)
  onRespondUserInput;

  @override
  Widget build(BuildContext context) {
    final snapshot = appState.selectedWorkspaceId == null
        ? null
        : appState.gitSnapshotsByWorkspace[appState.selectedWorkspaceId!];

    return DefaultTabController(
      length: 7,
      child: Column(
        children: [
          TabBar(
            isScrollable: true,
            labelPadding: const EdgeInsets.symmetric(horizontal: 14),
            tabs: const [
              Tab(text: 'Changes'),
              Tab(text: 'Approvals'),
              Tab(text: 'Git'),
              Tab(text: 'Policy'),
              Tab(text: 'Input'),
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
                _UserInputTab(
                  requests: appState.pendingUserInputRequests,
                  onSubmit: onRespondUserInput,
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

class _UserInputTab extends StatefulWidget {
  const _UserInputTab({
    required this.requests,
    required this.onSubmit,
  });

  final List<UserInputRequest> requests;
  final Future<void> Function(String, Map<String, List<String>>) onSubmit;

  @override
  State<_UserInputTab> createState() => _UserInputTabState();
}

class _UserInputTabState extends State<_UserInputTab> {
  final Map<String, TextEditingController> _controllers = {};

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  TextEditingController _controllerFor(String key, {String? initialValue}) {
    return _controllers.putIfAbsent(
      key,
      () => TextEditingController(text: initialValue),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.requests.isEmpty) {
      return const Center(child: Text('No pending tool input requests'));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(8),
      itemCount: widget.requests.length,
      itemBuilder: (context, index) {
        final request = widget.requests[index];
        return Card(
          margin: const EdgeInsets.symmetric(vertical: 6),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Request ${request.requestId}',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 4),
                Text(
                  'thread: ${request.threadId} | turn: ${request.turnId}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                for (final question in request.questions) ...[
                  Text(
                    question.header.isEmpty ? 'Question' : question.header,
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(question.question),
                  const SizedBox(height: 6),
                  if (question.options.isNotEmpty)
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final option in question.options)
                          Chip(
                            label: Text(option.label),
                          ),
                      ],
                    ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _controllerFor(
                      '${request.id}::${question.id}',
                      initialValue: question.options.isNotEmpty
                          ? question.options.first.label
                          : null,
                    ),
                    obscureText: question.isSecret,
                    minLines: 1,
                    maxLines: question.isSecret ? 1 : 3,
                    decoration: InputDecoration(
                      border: const OutlineInputBorder(),
                      isDense: true,
                      hintText: question.options.isEmpty
                          ? 'Enter answer'
                          : 'Enter answer(s), comma-separated',
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.tonalIcon(
                    onPressed: () async {
                      final answersByQuestion = <String, List<String>>{};
                      for (final question in request.questions) {
                        final controller = _controllerFor(
                          '${request.id}::${question.id}',
                        );
                        final typed = controller.text
                            .split(',')
                            .map((value) => value.trim())
                            .where((value) => value.isNotEmpty)
                            .toList();
                        if (typed.isNotEmpty) {
                          answersByQuestion[question.id] = typed;
                        } else if (question.options.isNotEmpty) {
                          answersByQuestion[question.id] = [
                            question.options.first.label,
                          ];
                        }
                      }

                      await widget.onSubmit(request.id, answersByQuestion);
                      if (!mounted) {
                        return;
                      }
                      setState(() {
                        for (final question in request.questions) {
                          _controllers.remove(
                            '${request.id}::${question.id}',
                          )?.dispose();
                        }
                      });
                    },
                    icon: const Icon(Icons.send_outlined),
                    label: const Text('Submit Answers'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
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

String _workspaceLabel(String path) {
  final parts = path.split(RegExp(r'[\\/]')).where((part) => part.isNotEmpty);
  if (parts.isEmpty) {
    return path;
  }
  return parts.last;
}

Color _threadStatusColor(ThreadStatus status, ColorScheme scheme) {
  return switch (status) {
    ThreadStatus.active => scheme.primary,
    ThreadStatus.idle => scheme.secondary,
    ThreadStatus.completed => Colors.green.shade400,
    ThreadStatus.failed => scheme.error,
  };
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
