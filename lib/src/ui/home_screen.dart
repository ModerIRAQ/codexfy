import 'dart:convert';

import 'package:diff_match_patch/diff_match_patch.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_highlight/flutter_highlight.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:window_manager/window_manager.dart';

import '../../main.dart' show CodexfyPalette;
import '../controllers/app_controller.dart';
import '../models/models.dart';
import '../services/codex_process_service.dart';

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
  int _centerPanelTabIndex = 0;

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
    final selectedWorkspaceId = appState.selectedWorkspaceId;
    final selectedThreadId = appState.selectedThreadId;
    final timelineEvents = _filteredTimeline(appState);
    final modelOptions = _modelOptionsFor(
      appState.settings.model,
      selectedWorkspaceId == null
          ? null
          : appState.modelsByWorkspace[selectedWorkspaceId],
    );
    final selectedTimelineKey =
        appState.selectedWorkspaceId != null && selectedThreadId != null
        ? '${appState.selectedWorkspaceId}::$selectedThreadId'
        : null;
    final hasActiveTurn =
        selectedTimelineKey != null &&
        appState.activeTurnIdByThread.containsKey(selectedTimelineKey);

    return Scaffold(
      body: Column(
        children: [
          // ── Custom Title Bar ──
          GestureDetector(
            onPanStart: (_) => windowManager.startDragging(),
            onDoubleTap: () async {
              if (await windowManager.isMaximized()) {
                windowManager.unmaximize();
              } else {
                windowManager.maximize();
              }
            },
            child: Container(
              height: 44,
              decoration: BoxDecoration(
                color: CodexfyPalette.canvas,
                border: Border(
                  bottom: BorderSide(color: CodexfyPalette.border),
                ),
              ),
              child: Row(
                children: [
                  const SizedBox(width: 16),
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [
                          CodexfyPalette.primary,
                          CodexfyPalette.secondary,
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Center(
                      child: Text(
                        'C',
                        style: TextStyle(
                          color: Color(0xFF001A16),
                          fontWeight: FontWeight.w900,
                          fontSize: 13,
                          height: 1,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'codexfy',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: CodexfyPalette.primary,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(width: 16),
                  if (selectedWorkspace != null) ...[
                    Container(
                      width: 1,
                      height: 18,
                      color: CodexfyPalette.border,
                    ),
                    const SizedBox(width: 12),
                    Icon(
                      Icons.folder_outlined,
                      size: 14,
                      color: CodexfyPalette.textMuted,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _workspaceLabel(selectedWorkspace.path),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: CodexfyPalette.textSecondary,
                      ),
                    ),
                    if (selectedThreadId != null) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Icon(
                          Icons.chevron_right,
                          size: 14,
                          color: CodexfyPalette.textMuted,
                        ),
                      ),
                      Icon(
                        Icons.chat_bubble_outline,
                        size: 12,
                        color: CodexfyPalette.textMuted,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        selectedThreadId.length > 12
                            ? '${selectedThreadId.substring(0, 12)}\u2026'
                            : selectedThreadId,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: CodexfyPalette.textSecondary,
                          fontFamily: 'Cascadia Code',
                          fontFamilyFallback: const ['Consolas', 'monospace'],
                        ),
                      ),
                    ],
                  ],
                  const Spacer(),
                  _TitleBarButton(
                    tooltip: 'Settings',
                    icon: Icons.tune_rounded,
                    onTap: _openSettingsDialog,
                  ),
                  const SizedBox(width: 4),
                  _TitleBarButton(
                    tooltip: 'Minimize',
                    icon: Icons.remove,
                    onTap: () => windowManager.minimize(),
                  ),
                  _TitleBarButton(
                    tooltip: 'Maximize',
                    icon: Icons.crop_square_rounded,
                    onTap: () async {
                      if (await windowManager.isMaximized()) {
                        windowManager.unmaximize();
                      } else {
                        windowManager.maximize();
                      }
                    },
                  ),
                  _TitleBarButton(
                    tooltip: 'Close',
                    icon: Icons.close,
                    onTap: () => windowManager.close(),
                    hoverColor: CodexfyPalette.rose,
                  ),
                  const SizedBox(width: 4),
                ],
              ),
            ),
          ),
          // ── Status Banner ──
          if (appState.statusMessage != null || appState.lastError != null)
            _StatusBanner(
              message: appState.lastError ?? appState.statusMessage ?? '',
              isError: appState.lastError != null,
              onDismiss: controller.clearStatusMessage,
            ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 1420;
                return Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
                  child: Row(
                    children: [
                      Flexible(
                        flex: compact ? 30 : 24,
                        child: _PanelSurface(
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
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        flex: compact ? 44 : 52,
                        child: _PanelSurface(
                          child: _TimelinePanel(
                            key: ValueKey(_centerPanelTabIndex),
                            appState: appState,
                            selectedThreadId: selectedThreadId,
                            timelineEvents: timelineEvents,
                            messageController: _messageController,
                            searchController: _searchController,
                            centerPanelTabIndex: _centerPanelTabIndex,
                            onCenterPanelTabChanged: (index) {
                              if (_centerPanelTabIndex == index) {
                                return;
                              }
                              setState(() {
                                _centerPanelTabIndex = index;
                              });
                            },
                            canSend:
                                !appState.sendingMessage &&
                                appState.selectedWorkspaceId != null,
                            onChangeFilter: controller.setTimelineFilter,
                            onSearchChanged: controller.setTimelineSearch,
                            planModeEnabled: appState.settings.planMode,
                            onPlanModeChanged: controller.setPlanMode,
                            modelOptions: modelOptions,
                            selectedModel: appState.settings.model,
                            onModelChanged: (value) {
                              if (value == null) {
                                return;
                              }
                              controller.setChatModel(value);
                            },
                            selectedEffort: appState.settings.reasoningEffort,
                            onEffortChanged: (value) {
                              if (value == null) {
                                return;
                              }
                              controller.setReasoningEffort(value);
                            },
                            selectedPermissionPreset:
                                appState.settings.permissionPreset,
                            onPermissionPresetChanged: (value) {
                              if (value == null) {
                                return;
                              }
                              controller.setPermissionPreset(value);
                            },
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
                              await controller.createThread(
                                initialPrompt: prompt,
                              );
                              if (!mounted || prompt.trim().isEmpty) {
                                return;
                              }
                              _messageController.clear();
                            },
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        flex: compact ? 26 : 24,
                        child: _PanelSurface(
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
                                    allowedPathsCsv:
                                        _policyPathsController.text,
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
                            onLoadGitDiff: (filePath) async {
                              await controller.loadGitDiff(filePath);
                              if (!mounted || _centerPanelTabIndex == 1) {
                                return;
                              }
                              setState(() {
                                _centerPanelTabIndex = 1;
                              });
                            },
                            onRespondUserInput:
                                (requestId, answersByQuestion) =>
                                    controller.respondToUserInput(
                                      requestId,
                                      answersByQuestion: answersByQuestion,
                                    ),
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

  List<String> _modelOptionsFor(
    String selectedModel,
    List<String>? workspaceModels,
  ) {
    final options = <String>[...?workspaceModels, selectedModel];
    final unique = <String>[];
    final seen = <String>{};
    for (final option in options) {
      final trimmed = option.trim();
      if (trimmed.isEmpty) {
        continue;
      }
      if (seen.add(trimmed)) {
        unique.add(trimmed);
      }
    }
    return unique;
  }
}

class _TitleBarButton extends StatefulWidget {
  const _TitleBarButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.hoverColor,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;
  final Color? hoverColor;

  @override
  State<_TitleBarButton> createState() => _TitleBarButtonState();
}

class _TitleBarButtonState extends State<_TitleBarButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final hc = widget.hoverColor ?? CodexfyPalette.surfaceHighlight;
    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            width: 36,
            height: 32,
            decoration: BoxDecoration(
              color: _hovered ? hc : Colors.transparent,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(
              widget.icon,
              size: 16,
              color: _hovered
                  ? (widget.hoverColor != null
                        ? Colors.white
                        : CodexfyPalette.textPrimary)
                  : CodexfyPalette.textMuted,
            ),
          ),
        ),
      ),
    );
  }
}

class _PanelSurface extends StatelessWidget {
  const _PanelSurface({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: CodexfyPalette.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: CodexfyPalette.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.30),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(borderRadius: BorderRadius.circular(12), child: child),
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
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 12, 10),
          child: Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  Icons.workspaces_outline,
                  size: 18,
                  color: scheme.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Workspaces',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      '${appState.workspaces.length} configured',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Add workspace',
                onPressed: onAddWorkspace,
                icon: const Icon(Icons.create_new_folder_outlined),
              ),
              IconButton(
                tooltip: 'Restart codex session',
                onPressed: onRestartCodex,
                icon: const Icon(Icons.restart_alt_outlined),
              ),
              IconButton(
                tooltip: 'Remove selected workspace',
                onPressed: onRemoveWorkspace,
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: appState.workspaces.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.folder_off_outlined,
                          size: 36,
                          color: scheme.outline,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'No workspace yet',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Add a local folder to start creating threads.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          onPressed: onAddWorkspace,
                          icon: const Icon(Icons.add),
                          label: const Text('Add Workspace'),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
                  itemCount: appState.workspaces.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final workspace = appState.workspaces[index];
                    final isSelected =
                        workspace.id == appState.selectedWorkspaceId;
                    final status =
                        appState.codexStatusByWorkspace[workspace.id];
                    final threads =
                        appState.threadsByWorkspace[workspace.id] ?? const [];
                    final archivedThreads =
                        appState.archivedThreadsByWorkspace[workspace.id] ??
                        const [];
                    return _WorkspaceCard(
                      workspace: workspace,
                      status: status,
                      threads: threads,
                      archivedThreads: archivedThreads,
                      isSelected: isSelected,
                      selectedThreadId: appState.selectedThreadId,
                      onSelectWorkspace: () => onSelectWorkspace(workspace.id),
                      onCreateThread: () => onCreateThread(workspace.id),
                      onSelectThread: (threadId) =>
                          onSelectThread(workspace.id, threadId),
                      onForkThread: (threadId) =>
                          onForkThread(workspace.id, threadId),
                      onArchiveThread: (threadId) =>
                          onArchiveThread(workspace.id, threadId),
                      onUnarchiveThread: (threadId) =>
                          onUnarchiveThread(workspace.id, threadId),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _WorkspaceCard extends StatelessWidget {
  const _WorkspaceCard({
    required this.workspace,
    required this.status,
    required this.threads,
    required this.archivedThreads,
    required this.isSelected,
    required this.selectedThreadId,
    required this.onSelectWorkspace,
    required this.onCreateThread,
    required this.onSelectThread,
    required this.onForkThread,
    required this.onArchiveThread,
    required this.onUnarchiveThread,
  });

  final Workspace workspace;
  final CodexSessionStatus? status;
  final List<ThreadSummary> threads;
  final List<ThreadSummary> archivedThreads;
  final bool isSelected;
  final String? selectedThreadId;
  final VoidCallback onSelectWorkspace;
  final VoidCallback onCreateThread;
  final ValueChanged<String> onSelectThread;
  final ValueChanged<String> onForkThread;
  final ValueChanged<String> onArchiveThread;
  final ValueChanged<String> onUnarchiveThread;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 170),
      decoration: BoxDecoration(
        color: isSelected
            ? scheme.primaryContainer.withValues(alpha: 0.28)
            : scheme.surfaceContainerHighest.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isSelected
              ? scheme.primary.withValues(alpha: 0.58)
              : scheme.outlineVariant,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: onSelectWorkspace,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
                child: Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: status?.running == true
                            ? scheme.primary
                            : scheme.outline,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _workspaceLabel(workspace.path),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            workspace.path,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    if ((status?.restartAttempts ?? 0) > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.errorContainer.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '${status?.restartAttempts ?? 0}',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _WorkspaceMetaChip(
                  icon: Icons.account_tree_outlined,
                  text: workspace.gitBranch ?? 'No branch',
                ),
                _WorkspaceMetaChip(
                  icon: workspace.gitDirty
                      ? Icons.edit_note_outlined
                      : Icons.task_alt_outlined,
                  text: workspace.gitDirty ? 'Dirty' : 'Clean',
                ),
                _WorkspaceMetaChip(
                  icon: status?.running == true
                      ? Icons.play_circle_outline
                      : Icons.pause_circle_outline,
                  text: status?.running == true ? 'Server on' : 'Server off',
                ),
              ],
            ),
            if (isSelected) ...[
              const SizedBox(height: 10),
              const Divider(height: 1),
              const SizedBox(height: 8),
              Row(
                children: [
                  Text(
                    'Threads',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: onCreateThread,
                    icon: const Icon(Icons.add_comment_outlined),
                    label: const Text('New'),
                  ),
                ],
              ),
              if (threads.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
                  child: Text(
                    'No active threads',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              for (final thread in threads)
                Material(
                  color: thread.id == selectedThreadId
                      ? scheme.primary.withValues(alpha: 0.16)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => onSelectThread(thread.id),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(8, 7, 2, 7),
                      child: Row(
                        children: [
                          Icon(
                            Icons.subdirectory_arrow_right_rounded,
                            size: 18,
                            color: _threadStatusColor(thread.status, scheme),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  thread.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodyMedium
                                      ?.copyWith(fontWeight: FontWeight.w600),
                                ),
                                Text(
                                  '${_threadStatusLabel(thread.status)} · ${DateFormat.Hm().format(thread.updatedAt)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          PopupMenuButton<String>(
                            tooltip: 'Thread actions',
                            onSelected: (value) {
                              if (value == 'fork') {
                                onForkThread(thread.id);
                              } else if (value == 'archive') {
                                onArchiveThread(thread.id);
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
                        ],
                      ),
                    ),
                  ),
                ),
              if (archivedThreads.isNotEmpty)
                Theme(
                  data: Theme.of(
                    context,
                  ).copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    tilePadding: const EdgeInsets.symmetric(horizontal: 2),
                    childrenPadding: const EdgeInsets.only(bottom: 6),
                    title: Text(
                      'Archived (${archivedThreads.length})',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    children: [
                      for (final thread in archivedThreads)
                        ListTile(
                          dense: true,
                          contentPadding: const EdgeInsets.fromLTRB(
                            10,
                            0,
                            2,
                            0,
                          ),
                          leading: Icon(
                            Icons.archive_outlined,
                            size: 16,
                            color: scheme.outline,
                          ),
                          title: Text(
                            thread.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            DateFormat.yMd().add_Hm().format(thread.updatedAt),
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.unarchive_outlined),
                            tooltip: 'Unarchive',
                            onPressed: () => onUnarchiveThread(thread.id),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _WorkspaceMetaChip extends StatelessWidget {
  const _WorkspaceMetaChip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: scheme.surface.withValues(alpha: 0.62),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: scheme.onSurface.withValues(alpha: 0.8)),
          const SizedBox(width: 5),
          Text(text, style: Theme.of(context).textTheme.labelSmall),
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
    super.key,
    required this.appState,
    required this.selectedThreadId,
    required this.timelineEvents,
    required this.messageController,
    required this.searchController,
    required this.centerPanelTabIndex,
    required this.onCenterPanelTabChanged,
    required this.canSend,
    required this.planModeEnabled,
    required this.onPlanModeChanged,
    required this.modelOptions,
    required this.selectedModel,
    required this.onModelChanged,
    required this.selectedEffort,
    required this.onEffortChanged,
    required this.selectedPermissionPreset,
    required this.onPermissionPresetChanged,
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
  final int centerPanelTabIndex;
  final ValueChanged<int> onCenterPanelTabChanged;
  final bool canSend;
  final bool planModeEnabled;
  final ValueChanged<bool> onPlanModeChanged;
  final List<String> modelOptions;
  final String selectedModel;
  final ValueChanged<String?> onModelChanged;
  final ChatReasoningEffort selectedEffort;
  final ValueChanged<ChatReasoningEffort?> onEffortChanged;
  final ChatPermissionPreset selectedPermissionPreset;
  final ValueChanged<ChatPermissionPreset?> onPermissionPresetChanged;
  final bool hasActiveTurn;
  final ValueChanged<TimelineEventType?> onChangeFilter;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onInterrupt;
  final VoidCallback onSend;
  final VoidCallback onNewThreadFromPrompt;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final userEvents = timelineEvents
        .where((event) => event.type == TimelineEventType.userMessage)
        .length;
    final agentEvents = timelineEvents
        .where((event) => event.type == TimelineEventType.agentMessage)
        .length;
    final selectedWorkspace = appState.selectedWorkspace;
    final safeTabIndex = centerPanelTabIndex < 0
        ? 0
        : (centerPanelTabIndex > 1 ? 1 : centerPanelTabIndex);
    final snapshot = appState.selectedWorkspaceId == null
        ? null
        : appState.gitSnapshotsByWorkspace[appState.selectedWorkspaceId!];

    return DefaultTabController(
      key: ValueKey(safeTabIndex),
      length: 2,
      initialIndex: safeTabIndex,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        selectedThreadId == null
                            ? 'Select a workspace and thread'
                            : 'Chat $selectedThreadId',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        selectedWorkspace == null
                            ? 'Pick a workspace to start chatting.'
                            : _workspaceLabel(selectedWorkspace.path),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                _TimelineStatChip(
                  label: 'Events',
                  value: '${timelineEvents.length}',
                ),
                const SizedBox(width: 8),
                _TimelineStatChip(label: 'User', value: '$userEvents'),
                const SizedBox(width: 8),
                _TimelineStatChip(label: 'Agent', value: '$agentEvents'),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: TabBar(
                onTap: onCenterPanelTabChanged,
                tabs: const [
                  Tab(text: 'Chat'),
                  Tab(text: 'Diff Editor'),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: TabBarView(
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _buildChatTab(context: context, scheme: scheme),
                  _buildDiffTab(
                    context: context,
                    scheme: scheme,
                    snapshot: snapshot,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChatTab({
    required BuildContext context,
    required ColorScheme scheme,
  }) {
    return Column(
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final compactFilters = constraints.maxWidth < 720;
            final filterField = DropdownButtonFormField<TimelineEventType?>(
              key: ValueKey(appState.settings.selectedFilter),
              // ignore: deprecated_member_use
              value: appState.settings.selectedFilter,
              isExpanded: true,
              items: [
                const DropdownMenuItem<TimelineEventType?>(
                  value: null,
                  child: Text('All events'),
                ),
                ...TimelineEventType.values.map(
                  (type) => DropdownMenuItem<TimelineEventType?>(
                    value: type,
                    child: Text(
                      _eventTypeLabel(type),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
              onChanged: onChangeFilter,
              decoration: const InputDecoration(labelText: 'Filter'),
            );
            final searchField = TextField(
              controller: searchController,
              onChanged: onSearchChanged,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search messages and events',
              ),
            );
            if (compactFilters) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  filterField,
                  const SizedBox(height: 10),
                  searchField,
                ],
              );
            }
            return Row(
              children: [
                Expanded(child: filterField),
                const SizedBox(width: 10),
                Expanded(flex: 2, child: searchField),
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.24),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: timelineEvents.isEmpty
                ? Center(
                    child: Text(
                      'No events yet. Send your first message to start.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  )
                : ListView.separated(
                    reverse: true,
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
                    itemCount: timelineEvents.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 2),
                    itemBuilder: (context, index) {
                      final event =
                          timelineEvents[timelineEvents.length - 1 - index];
                      return _TimelineEventTile(event: event);
                    },
                  ),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: scheme.outlineVariant),
          ),
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
          child: Column(
            children: [
              Shortcuts(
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
                    minLines: 3,
                    maxLines: 8,
                    style: Theme.of(context).textTheme.bodyLarge,
                    decoration: const InputDecoration(
                      hintText:
                          'Ask Codex to plan or edit files. Enter sends, Shift+Enter adds a new line.',
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  FilterChip(
                    selected: planModeEnabled,
                    showCheckmark: false,
                    avatar: const Icon(Icons.rule_folder_outlined, size: 16),
                    label: Text(
                      planModeEnabled ? 'Plan Mode: On' : 'Plan Mode: Off',
                    ),
                    onSelected: onPlanModeChanged,
                  ),
                  SizedBox(
                    width: 220,
                    child: DropdownButtonFormField<String>(
                      // ignore: deprecated_member_use
                      value: modelOptions.contains(selectedModel)
                          ? selectedModel
                          : modelOptions.first,
                      isExpanded: true,
                      items: modelOptions
                          .map(
                            (model) => DropdownMenuItem<String>(
                              value: model,
                              child: Text(
                                model,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: onModelChanged,
                      decoration: const InputDecoration(
                        labelText: 'Model',
                        isDense: true,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 160,
                    child: DropdownButtonFormField<ChatReasoningEffort>(
                      // ignore: deprecated_member_use
                      value: selectedEffort,
                      isExpanded: true,
                      items: ChatReasoningEffort.values
                          .map(
                            (effort) => DropdownMenuItem<ChatReasoningEffort>(
                              value: effort,
                              child: Text(_effortLabel(effort)),
                            ),
                          )
                          .toList(),
                      onChanged: onEffortChanged,
                      decoration: const InputDecoration(
                        labelText: 'Effort',
                        isDense: true,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 190,
                    child: DropdownButtonFormField<ChatPermissionPreset>(
                      // ignore: deprecated_member_use
                      value: selectedPermissionPreset,
                      isExpanded: true,
                      items: ChatPermissionPreset.values
                          .map(
                            (preset) => DropdownMenuItem<ChatPermissionPreset>(
                              value: preset,
                              child: Text(_permissionPresetLabel(preset)),
                            ),
                          )
                          .toList(),
                      onChanged: onPermissionPresetChanged,
                      decoration: const InputDecoration(
                        labelText: 'Permissions',
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Tip: include file names and expected output for faster results.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: appState.sendingMessage
                            ? null
                            : onNewThreadFromPrompt,
                        icon: const Icon(Icons.add_circle_outline),
                        label: const Text('New Thread'),
                      ),
                      OutlinedButton.icon(
                        onPressed: hasActiveTurn ? onInterrupt : null,
                        icon: const Icon(Icons.stop_circle_outlined),
                        label: const Text('Interrupt'),
                      ),
                      FilledButton.icon(
                        onPressed: canSend ? onSend : null,
                        icon: const Icon(Icons.send_outlined),
                        label: const Text('Send'),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDiffTab({
    required BuildContext context,
    required ColorScheme scheme,
    required GitSnapshot? snapshot,
  }) {
    if (appState.selectedWorkspaceId == null) {
      return const Center(child: Text('Select a workspace first.'));
    }
    if (snapshot == null) {
      return const Center(child: Text('Git status is not loaded yet.'));
    }
    if (!snapshot.isRepo) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: Text(snapshot.error ?? 'Not a git repository.'),
      );
    }

    final selectedDiffFile = appState.selectedGitDiffFile;
    final diffPreview = appState.gitDiffPreview;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _TimelineStatChip(label: 'Branch', value: snapshot.branch ?? '-'),
            _TimelineStatChip(
              label: 'Changed Files',
              value: '${snapshot.allChanged.length}',
            ),
            _TimelineStatChip(
              label: 'Selected',
              value: selectedDiffFile == null ? 'None' : '1',
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (selectedDiffFile != null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.24),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Text(
              selectedDiffFile,
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(fontFamily: 'Consolas'),
            ),
          ),
        if (selectedDiffFile != null) const SizedBox(height: 10),
        Expanded(
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: diffPreview == null
                ? Center(
                    child: Text(
                      'Select a file in the Git panel to open its diff.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  )
                : SingleChildScrollView(
                    child: SelectableText(
                      diffPreview,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontFamily: 'Consolas',
                        height: 1.4,
                      ),
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}

class _TimelineStatChip extends StatelessWidget {
  const _TimelineStatChip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: scheme.onSurface.withValues(alpha: 0.74),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            value,
            style: Theme.of(
              context,
            ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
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
    final scheme = Theme.of(context).colorScheme;
    final isUser = event.type == TimelineEventType.userMessage;
    final isAgent = event.type == TimelineEventType.agentMessage;
    final isConversation = isUser || isAgent;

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
      TimelineEventType.userMessage => scheme.primary,
      TimelineEventType.agentMessage => scheme.secondary,
      TimelineEventType.toolCall => const Color(0xFF78A5FF),
      TimelineEventType.diff => const Color(0xFFFF9E68),
      TimelineEventType.approval => const Color(0xFFF8C76C),
      TimelineEventType.error => scheme.error,
      TimelineEventType.system => scheme.outline,
    };

    final background = switch (event.type) {
      TimelineEventType.userMessage => scheme.primaryContainer.withValues(
        alpha: 0.34,
      ),
      TimelineEventType.agentMessage =>
        scheme.surfaceContainerHighest.withValues(alpha: 0.35),
      TimelineEventType.toolCall => const Color(
        0xFF15253F,
      ).withValues(alpha: 0.75),
      TimelineEventType.diff => const Color(0xFF2B1E14).withValues(alpha: 0.78),
      TimelineEventType.approval => const Color(
        0xFF302612,
      ).withValues(alpha: 0.82),
      TimelineEventType.error => scheme.errorContainer.withValues(alpha: 0.42),
      TimelineEventType.system => scheme.surfaceContainerHighest.withValues(
        alpha: 0.18,
      ),
    };
    final borderColor = switch (event.type) {
      TimelineEventType.userMessage => scheme.primary.withValues(alpha: 0.55),
      TimelineEventType.agentMessage => scheme.outlineVariant,
      TimelineEventType.toolCall => const Color(0xFF2E4B77),
      TimelineEventType.diff => const Color(0xFF875537),
      TimelineEventType.approval => const Color(0xFF8D6D2D),
      TimelineEventType.error => scheme.error.withValues(alpha: 0.68),
      TimelineEventType.system => scheme.outlineVariant,
    };

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: isConversation ? 820 : 980),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(14),
              topRight: const Radius.circular(14),
              bottomLeft: Radius.circular(isUser ? 14 : 6),
              bottomRight: Radius.circular(isUser ? 6 : 14),
            ),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, color: color, size: 17),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      _eventTypeLabel(event.type),
                      style: Theme.of(
                        context,
                      ).textTheme.labelLarge?.copyWith(color: color),
                    ),
                  ),
                  Text(
                    DateFormat.Hms().format(event.timestamp),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (isConversation)
                MarkdownBody(
                  data: event.message,
                  styleSheet: MarkdownStyleSheet.fromTheme(Theme.of(context))
                      .copyWith(
                        p: Theme.of(context).textTheme.bodyLarge,
                        code: Theme.of(
                          context,
                        ).textTheme.bodySmall?.copyWith(fontFamily: 'Consolas'),
                        blockquote: Theme.of(context).textTheme.bodyMedium
                            ?.copyWith(
                              color: scheme.onSurface.withValues(alpha: 0.84),
                            ),
                      ),
                )
              else
                SelectableText(
                  event.message,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(height: 1.45),
                ),
            ],
          ),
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
  final Future<void> Function(String, Map<String, List<String>>)
  onRespondUserInput;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final snapshot = appState.selectedWorkspaceId == null
        ? null
        : appState.gitSnapshotsByWorkspace[appState.selectedWorkspaceId!];

    return DefaultTabController(
      length: 7,
      child: Column(
        children: [
          Container(
            color: scheme.surfaceContainerHighest.withValues(alpha: 0.18),
            child: TabBar(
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
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 6),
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
                    onLoadDiff: onLoadGitDiff,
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
    required this.onLoadDiff,
  });

  final GitSnapshot? snapshot;
  final String? selectedDiffFile;
  final ValueChanged<String> onLoadDiff;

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
    final staged = snapshot!.staged.toSet();
    final unstaged = snapshot!.unstaged.toSet();
    final untracked = snapshot!.untracked.toSet();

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
        Expanded(
          child: files.isEmpty
              ? const Center(child: Text('No changed files'))
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
                  itemCount: files.length,
                  itemBuilder: (context, index) {
                    final file = files[index];
                    final isSelected = selectedDiffFile == file;
                    final status = _gitStatusForFile(
                      file: file,
                      staged: staged,
                      unstaged: unstaged,
                      untracked: untracked,
                    );
                    final scheme = Theme.of(context).colorScheme;

                    return Card(
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: isSelected
                          ? scheme.primaryContainer.withValues(alpha: 0.32)
                          : null,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => onLoadDiff(file),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                          child: Row(
                            children: [
                              Icon(
                                Icons.description_outlined,
                                size: 16,
                                color: isSelected
                                    ? scheme.primary
                                    : scheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  file,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ),
                              const SizedBox(width: 8),
                              _GitStatusChip(status: status),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

String _gitStatusForFile({
  required String file,
  required Set<String> staged,
  required Set<String> unstaged,
  required Set<String> untracked,
}) {
  if (untracked.contains(file)) {
    return 'untracked';
  }
  if (staged.contains(file) && unstaged.contains(file)) {
    return 'mixed';
  }
  if (staged.contains(file)) {
    return 'staged';
  }
  if (unstaged.contains(file)) {
    return 'unstaged';
  }
  return 'changed';
}

class _GitStatusChip extends StatelessWidget {
  const _GitStatusChip({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = switch (status) {
      'staged' => const Color(0xFF43A047),
      'unstaged' => const Color(0xFFFFA726),
      'untracked' => const Color(0xFF29B6F6),
      'mixed' => const Color(0xFFFF7043),
      _ => scheme.outline,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.7)),
      ),
      child: Text(
        status,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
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
  const _UserInputTab({required this.requests, required this.onSubmit});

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
                          Chip(label: Text(option.label)),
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
                          _controllers
                              .remove('${request.id}::${question.id}')
                              ?.dispose();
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
    final iconData = isError ? Icons.error_outline : Icons.info_outline;
    final bgColor = isError
        ? CodexfyPalette.roseGhost
        : CodexfyPalette.secondaryGhost;
    final iconColor = isError ? CodexfyPalette.rose : CodexfyPalette.secondary;
    return Container(
      color: bgColor,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        children: [
          Icon(iconData, size: 16, color: iconColor),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: CodexfyPalette.textPrimary,
              ),
            ),
          ),
          TextButton(
            onPressed: () => onDismiss(),
            child: const Text('Dismiss'),
          ),
        ],
      ),
    );
  }
}

String _effortLabel(ChatReasoningEffort effort) {
  return switch (effort) {
    ChatReasoningEffort.none => 'none',
    ChatReasoningEffort.minimal => 'minimal',
    ChatReasoningEffort.low => 'low',
    ChatReasoningEffort.medium => 'medium',
    ChatReasoningEffort.high => 'high',
    ChatReasoningEffort.xhigh => 'xhigh',
  };
}

String _permissionPresetLabel(ChatPermissionPreset preset) {
  return switch (preset) {
    ChatPermissionPreset.readOnly => 'Read only',
    ChatPermissionPreset.onRequest => 'On request',
    ChatPermissionPreset.fullAccess => 'Full access',
  };
}

String _workspaceLabel(String path) {
  // ignore: deprecated_member_use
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

String _threadStatusLabel(ThreadStatus status) {
  return switch (status) {
    ThreadStatus.active => 'Active',
    ThreadStatus.idle => 'Idle',
    ThreadStatus.completed => 'Completed',
    ThreadStatus.failed => 'Failed',
  };
}

String _eventTypeLabel(TimelineEventType type) {
  return switch (type) {
    TimelineEventType.userMessage => 'You',
    TimelineEventType.agentMessage => 'Assistant',
    TimelineEventType.toolCall => 'Tool call',
    TimelineEventType.diff => 'Proposed change',
    TimelineEventType.approval => 'Approval',
    TimelineEventType.error => 'Error',
    TimelineEventType.system => 'System',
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
