import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'logging_service.dart';

class CodexServerEvent {
  const CodexServerEvent({
    required this.workspaceId,
    required this.timestamp,
    required this.rawLine,
    required this.isError,
    this.payload,
  });

  final String workspaceId;
  final DateTime timestamp;
  final String rawLine;
  final bool isError;
  final Map<String, dynamic>? payload;
}

class CodexSessionStatus {
  const CodexSessionStatus({
    required this.workspaceId,
    required this.running,
    required this.restartAttempts,
    this.lastError,
    this.lastExitCode,
  });

  final String workspaceId;
  final bool running;
  final int restartAttempts;
  final String? lastError;
  final int? lastExitCode;
}

class CodexProcessSupervisor {
  CodexProcessSupervisor(this._loggingService);

  final LoggingService _loggingService;
  final Map<String, _WorkspaceSession> _sessions = {};

  final StreamController<CodexServerEvent> _eventController =
      StreamController<CodexServerEvent>.broadcast();
  final StreamController<CodexSessionStatus> _statusController =
      StreamController<CodexSessionStatus>.broadcast();

  Stream<CodexServerEvent> get events => _eventController.stream;
  Stream<CodexSessionStatus> get statuses => _statusController.stream;

  CodexSessionStatus statusOf(String workspaceId) {
    final session = _sessions[workspaceId];
    return CodexSessionStatus(
      workspaceId: workspaceId,
      running: session?.process != null,
      restartAttempts: session?.restartAttempts ?? 0,
      lastError: session?.lastError,
      lastExitCode: session?.lastExitCode,
    );
  }

  Future<void> startForWorkspace({
    required String workspaceId,
    required String workspacePath,
    String? codexExecutablePath,
  }) async {
    final session = _sessions.putIfAbsent(
      workspaceId,
      () => _WorkspaceSession(
        workspaceId: workspaceId,
        workspacePath: workspacePath,
      ),
    );

    session.workspacePath = workspacePath;
    session.codexExecutablePath = codexExecutablePath;
    session.desiredRunning = true;

    if (session.process != null) {
      return;
    }

    await _spawn(session);
  }

  Future<void> stopForWorkspace(String workspaceId) async {
    final session = _sessions[workspaceId];
    if (session == null) {
      return;
    }

    session.desiredRunning = false;
    session.restartTimer?.cancel();
    session.restartTimer = null;

    final process = session.process;
    if (process != null) {
      process.kill();
      await process.exitCode.timeout(
        const Duration(seconds: 2),
        onTimeout: () => -1,
      );
    }

    _drainPendingRequests(
      session,
      StateError('Session stopped for workspace ${session.workspaceId}.'),
    );

    session.process = null;
    _publishStatus(session);
  }

  Future<void> restartForWorkspace(String workspaceId) async {
    final session = _sessions[workspaceId];
    if (session == null) {
      return;
    }

    await stopForWorkspace(workspaceId);
    session.desiredRunning = true;
    await _spawn(session);
  }

  Future<Map<String, dynamic>> sendRequest({
    required String workspaceId,
    required String method,
    Map<String, dynamic>? params,
    Duration timeout = const Duration(seconds: 25),
  }) async {
    final session = _sessions[workspaceId];
    if (session == null || session.process == null) {
      throw StateError('Codex session is not running for workspace $workspaceId.');
    }

    final id = '${workspaceId}_${session.requestCounter++}';
    final request = {
      'jsonrpc': '2.0',
      'id': id,
      'method': method,
      'params': params ?? const <String, dynamic>{},
    };

    final completer = Completer<Map<String, dynamic>>();
    session.pendingRequests[id] = completer;

    final encoded = jsonEncode(request);
    session.process!.stdin.writeln(encoded);
    await _loggingService.logProtocol(encoded, workspaceId: workspaceId);

    return completer.future.timeout(timeout, onTimeout: () {
      session.pendingRequests.remove(id);
      throw TimeoutException(
        'Timed out waiting for response to $method for workspace $workspaceId.',
      );
    });
  }

  Future<void> dispose() async {
    final ids = _sessions.keys.toList();
    for (final workspaceId in ids) {
      await stopForWorkspace(workspaceId);
    }
    await _eventController.close();
    await _statusController.close();
  }

  Future<void> _spawn(_WorkspaceSession session) async {
    final executable = session.codexExecutablePath?.trim().isNotEmpty == true
        ? session.codexExecutablePath!.trim()
        : 'codex';

    try {
      await _loggingService.logApp(
        'Starting codex app-server for ${session.workspaceId} at ${session.workspacePath}.',
      );
      final process = await Process.start(
        executable,
        const ['app-server'],
        runInShell: Platform.isWindows,
        workingDirectory: session.workspacePath,
      );

      session.process = process;
      session.lastError = null;
      session.lastExitCode = null;
      session.restartAttempts = 0;
      _publishStatus(session);

      process.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(
        (line) => _handleStdoutLine(session, line),
        onError: (Object error, StackTrace stackTrace) async {
          session.lastError = error.toString();
          await _loggingService.logError(
            'Stdout stream error for ${session.workspaceId}',
            error: error,
            stackTrace: stackTrace,
          );
        },
      );

      process.stderr
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen((line) async {
        await _loggingService.logCodexStderr(line, workspaceId: session.workspaceId);
      });

      unawaited(process.exitCode.then((exitCode) async {
        await _handleProcessExit(session, exitCode);
      }));
    } catch (error, stackTrace) {
      session.lastError = error.toString();
      session.lastExitCode = null;
      session.process = null;
      await _loggingService.logError(
        'Failed to start codex app-server for ${session.workspaceId}',
        error: error,
        stackTrace: stackTrace,
      );
      _publishStatus(session);

      if (!session.desiredRunning) {
        return;
      }
      _scheduleRestart(session);
    }
  }

  Future<void> _handleStdoutLine(_WorkspaceSession session, String line) async {
    await _loggingService.logProtocol(line, workspaceId: session.workspaceId);

    try {
      final decoded = jsonDecode(line);
      if (decoded is! Map<String, dynamic>) {
        _eventController.add(
          CodexServerEvent(
            workspaceId: session.workspaceId,
            timestamp: DateTime.now(),
            rawLine: line,
            payload: null,
            isError: true,
          ),
        );
        return;
      }

      final responseId = decoded['id']?.toString();
      if (responseId != null && session.pendingRequests.containsKey(responseId)) {
        final completer = session.pendingRequests.remove(responseId)!;
        if (decoded.containsKey('error')) {
          completer.completeError(StateError(jsonEncode(decoded['error'])));
        } else {
          completer.complete(decoded);
        }
        return;
      }

      _eventController.add(
        CodexServerEvent(
          workspaceId: session.workspaceId,
          timestamp: DateTime.now(),
          rawLine: line,
          payload: decoded,
          isError: decoded['error'] != null,
        ),
      );
    } catch (_) {
      _eventController.add(
        CodexServerEvent(
          workspaceId: session.workspaceId,
          timestamp: DateTime.now(),
          rawLine: line,
          payload: null,
          isError: true,
        ),
      );
    }
  }

  Future<void> _handleProcessExit(_WorkspaceSession session, int exitCode) async {
    final wasExpected = !session.desiredRunning;
    session.process = null;
    session.lastExitCode = exitCode;

    _drainPendingRequests(
      session,
      StateError(
        'Codex process exited for ${session.workspaceId} with code $exitCode.',
      ),
    );

    await _loggingService.logApp(
      'Codex app-server exited for ${session.workspaceId} with code $exitCode.',
      level: wasExpected ? 'INFO' : 'WARN',
    );

    _publishStatus(session);

    if (wasExpected) {
      return;
    }

    _scheduleRestart(session);
  }

  void _scheduleRestart(_WorkspaceSession session) {
    if (!session.desiredRunning) {
      return;
    }

    session.restartAttempts += 1;
    final seconds = min(30, pow(2, session.restartAttempts - 1).toInt());
    final delay = Duration(seconds: seconds);

    session.restartTimer?.cancel();
    session.restartTimer = Timer(delay, () {
      _spawn(session);
    });

    _publishStatus(session);
  }

  void _publishStatus(_WorkspaceSession session) {
    _statusController.add(
      CodexSessionStatus(
        workspaceId: session.workspaceId,
        running: session.process != null,
        restartAttempts: session.restartAttempts,
        lastError: session.lastError,
        lastExitCode: session.lastExitCode,
      ),
    );
  }

  void _drainPendingRequests(_WorkspaceSession session, Object error) {
    final pending = session.pendingRequests.values.toList();
    session.pendingRequests.clear();
    for (final completer in pending) {
      if (!completer.isCompleted) {
        completer.completeError(error);
      }
    }
  }
}

class _WorkspaceSession {
  _WorkspaceSession({
    required this.workspaceId,
    required this.workspacePath,
  });

  final String workspaceId;
  String workspacePath;
  String? codexExecutablePath;
  Process? process;
  bool desiredRunning = false;
  int requestCounter = 1;
  int restartAttempts = 0;
  int? lastExitCode;
  String? lastError;
  Timer? restartTimer;
  final Map<String, Completer<Map<String, dynamic>>> pendingRequests = {};
}
