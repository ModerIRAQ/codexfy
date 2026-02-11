import 'dart:io';

import '../models/models.dart';

class DoctorService {
  const DoctorService();

  Future<DependencyReport> runChecks({String? codexExecutablePath}) async {
    final codexCheck = await _checkCodex(
      codexExecutablePath: codexExecutablePath,
    );
    final codexAppServerCheck = await _checkCodexAppServer(
      codexExecutablePath: codexExecutablePath,
    );
    final gitCheck = await _checkGit();

    return DependencyReport(
      codex: codexCheck,
      codexAppServer: codexAppServerCheck,
      git: gitCheck,
      checkedAt: DateTime.now(),
    );
  }

  Future<DependencyCheck> _checkCodex({String? codexExecutablePath}) async {
    final executable = _resolveExecutable(codexExecutablePath);

    try {
      final exists = codexExecutablePath?.trim().isNotEmpty == true
          ? await File(executable).exists()
          : await _isOnPath(executable);
      if (!exists) {
        return const DependencyCheck(
          name: 'codex',
          state: DependencyState.missing,
          message: 'Codex executable was not found.',
          resolution:
              'Install Codex CLI or configure the executable path in Settings.',
        );
      }

      final result = await _runExecutable(executable, ['--version']);
      if (result.exitCode != 0) {
        return DependencyCheck(
          name: 'codex',
          state: DependencyState.missing,
          message: result.stderr.toString().trim().isEmpty
              ? 'Codex found but version check failed.'
              : result.stderr.toString().trim(),
          resolution:
              'Verify Codex installation and ensure it can run in a terminal.',
        );
      }

      return DependencyCheck(
        name: 'codex',
        state: DependencyState.ok,
        version: result.stdout.toString().trim(),
        message: 'Codex executable is available.',
      );
    } catch (error) {
      return DependencyCheck(
        name: 'codex',
        state: DependencyState.missing,
        message: error.toString(),
        resolution: 'Install Codex and restart the app.',
      );
    }
  }

  Future<DependencyCheck> _checkCodexAppServer({
    String? codexExecutablePath,
  }) async {
    final executable = _resolveExecutable(codexExecutablePath);
    try {
      final result = await _runExecutable(executable, ['app-server', '--help']);
      if (result.exitCode == 0) {
        return const DependencyCheck(
          name: 'codex app-server',
          state: DependencyState.ok,
          message: 'codex app-server command is available.',
        );
      }

      final stderr = result.stderr.toString().trim();
      final stdout = result.stdout.toString().trim();
      final details = stderr.isNotEmpty ? stderr : stdout;
      return DependencyCheck(
        name: 'codex app-server',
        state: DependencyState.missing,
        message: details.isEmpty
            ? 'Unable to execute codex app-server --help.'
            : details,
        resolution: 'Install a Codex CLI build that includes app-server.',
      );
    } catch (error) {
      return DependencyCheck(
        name: 'codex app-server',
        state: DependencyState.missing,
        message: error.toString(),
        resolution: 'Install Codex app-server support and retry.',
      );
    }
  }

  Future<DependencyCheck> _checkGit() async {
    try {
      final exists = await _isOnPath('git');
      if (!exists) {
        return const DependencyCheck(
          name: 'git',
          state: DependencyState.missing,
          message: 'Git executable was not found.',
          resolution:
              'Install Git for Windows and ensure it is available in PATH.',
        );
      }

      final result = await Process.run('git', ['--version']);
      if (result.exitCode != 0) {
        return DependencyCheck(
          name: 'git',
          state: DependencyState.missing,
          message: result.stderr.toString().trim().isEmpty
              ? 'Git exists but failed to run.'
              : result.stderr.toString().trim(),
          resolution: 'Reinstall Git and ensure PATH is configured correctly.',
        );
      }

      return DependencyCheck(
        name: 'git',
        state: DependencyState.ok,
        version: result.stdout.toString().trim(),
        message: 'Git executable is available.',
      );
    } catch (error) {
      return DependencyCheck(
        name: 'git',
        state: DependencyState.missing,
        message: error.toString(),
        resolution: 'Install Git and restart the app.',
      );
    }
  }

  Future<bool> _isOnPath(String executable) async {
    final command = Platform.isWindows ? 'where' : 'which';
    final result = await Process.run(command, [executable]);
    return result.exitCode == 0;
  }

  String _resolveExecutable(String? rawPath) {
    final raw = rawPath?.trim();
    if (raw == null || raw.isEmpty) {
      return 'codex';
    }
    if ((raw.startsWith('"') && raw.endsWith('"')) ||
        (raw.startsWith("'") && raw.endsWith("'"))) {
      return raw.substring(1, raw.length - 1).trim();
    }
    return raw;
  }

  Future<ProcessResult> _runExecutable(
    String executable,
    List<String> arguments,
  ) {
    return Process.run(executable, arguments, runInShell: Platform.isWindows);
  }
}
