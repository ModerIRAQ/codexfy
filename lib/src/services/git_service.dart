import 'dart:io';

import '../models/models.dart';

class GitService {
  const GitService();

  Future<GitSnapshot> inspectWorkspace({
    required String workspaceId,
    required String workspacePath,
  }) async {
    try {
      final rootResult = await Process.run(
        'git',
        ['-C', workspacePath, 'rev-parse', '--show-toplevel'],
      );

      if (rootResult.exitCode != 0) {
        return GitSnapshot(
          workspaceId: workspaceId,
          checkedAt: DateTime.now(),
          isRepo: false,
          error: rootResult.stderr.toString().trim().isEmpty
              ? 'Not a git repository.'
              : rootResult.stderr.toString().trim(),
        );
      }

      final gitRoot = rootResult.stdout.toString().trim();
      final statusResult = await Process.run(
        'git',
        ['-C', workspacePath, 'status', '--porcelain=v1', '-b'],
      );
      if (statusResult.exitCode != 0) {
        return GitSnapshot(
          workspaceId: workspaceId,
          checkedAt: DateTime.now(),
          isRepo: true,
          gitRoot: gitRoot,
          error: statusResult.stderr.toString().trim().isEmpty
              ? 'Unable to read git status.'
              : statusResult.stderr.toString().trim(),
        );
      }

      final lines = statusResult.stdout
          .toString()
          .split('\n')
          .map((line) => line.trimRight())
          .where((line) => line.isNotEmpty)
          .toList();

      String? branch;
      final staged = <String>[];
      final unstaged = <String>[];
      final untracked = <String>[];

      for (final line in lines) {
        if (line.startsWith('## ')) {
          final branchPart = line.substring(3).split('...').first.trim();
          branch = branchPart;
          continue;
        }

        if (line.length < 3) {
          continue;
        }

        final status = line.substring(0, 2);
        final file = line.substring(3).trim();

        if (status == '??') {
          untracked.add(file);
          continue;
        }

        final stagedCode = status[0];
        final unstagedCode = status[1];

        if (stagedCode != ' ') {
          staged.add(file);
        }
        if (unstagedCode != ' ') {
          unstaged.add(file);
        }
      }

      return GitSnapshot(
        workspaceId: workspaceId,
        checkedAt: DateTime.now(),
        branch: branch,
        gitRoot: gitRoot,
        isRepo: true,
        staged: staged,
        unstaged: unstaged,
        untracked: untracked,
      );
    } catch (error) {
      return GitSnapshot(
        workspaceId: workspaceId,
        checkedAt: DateTime.now(),
        isRepo: false,
        error: error.toString(),
      );
    }
  }

  Future<String> diffForFile({
    required String workspacePath,
    required String filePath,
  }) async {
    final result = await Process.run(
      'git',
      ['-C', workspacePath, 'diff', '--', filePath],
    );
    if (result.exitCode != 0) {
      throw ProcessException(
        'git',
        ['-C', workspacePath, 'diff', '--', filePath],
        result.stderr.toString(),
        result.exitCode,
      );
    }
    return result.stdout.toString();
  }

  Future<void> restoreFile({
    required String workspacePath,
    required String filePath,
  }) async {
    final result = await Process.run(
      'git',
      ['-C', workspacePath, 'restore', '--', filePath],
    );
    if (result.exitCode != 0) {
      throw ProcessException(
        'git',
        ['-C', workspacePath, 'restore', '--', filePath],
        result.stderr.toString(),
        result.exitCode,
      );
    }
  }

  Future<bool> isTrackedFile({
    required String workspacePath,
    required String filePath,
  }) async {
    final result = await Process.run(
      'git',
      ['-C', workspacePath, 'ls-files', '--error-unmatch', '--', filePath],
    );
    return result.exitCode == 0;
  }
}
