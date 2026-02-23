import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/models.dart';

class LoggingService {
  static const _maxInMemoryProtocolLines = 1200;
  static const _maxProtocolBootstrapBytes = 2 * 1024 * 1024;
  static const _maxProtocolFileBytes = 8 * 1024 * 1024;

  late final Directory _baseDir;
  late final File _appLogFile;
  late final File _codexStderrFile;
  late final File _protocolFile;
  late final File _auditFile;

  final StreamController<String> _protocolStreamController =
      StreamController<String>.broadcast();
  final List<String> _protocolBuffer = [];

  Stream<String> get protocolStream => _protocolStreamController.stream;
  List<String> get recentProtocolLines =>
      List<String>.unmodifiable(_protocolBuffer);

  File get appLogFile => _appLogFile;
  File get codexStderrFile => _codexStderrFile;
  File get protocolFile => _protocolFile;
  File get auditFile => _auditFile;

  Future<void> initialize() async {
    final supportDirectory = await getApplicationSupportDirectory();
    _baseDir = Directory(p.join(supportDirectory.path, 'codexfy'));
    if (!_baseDir.existsSync()) {
      await _baseDir.create(recursive: true);
    }

    _appLogFile = File(p.join(_baseDir.path, 'app.log'));
    _codexStderrFile = File(p.join(_baseDir.path, 'codex_stderr.log'));
    _protocolFile = File(p.join(_baseDir.path, 'protocol.jsonl'));
    _auditFile = File(p.join(_baseDir.path, 'audit.log'));

    for (final file in [
      _appLogFile,
      _codexStderrFile,
      _protocolFile,
      _auditFile,
    ]) {
      if (!file.existsSync()) {
        await file.create(recursive: true);
      }
    }

    final existingProtocolLines = await _readRecentProtocolLines(_protocolFile);
    _protocolBuffer
      ..clear()
      ..addAll(existingProtocolLines);
    await _truncateProtocolFileIfNeeded();
  }

  Future<void> logApp(String message, {String level = 'INFO'}) async {
    final line = '${DateTime.now().toIso8601String()} [$level] $message';
    await _appLogFile.writeAsString('$line\n', mode: FileMode.append);
  }

  Future<void> logError(
    String message, {
    Object? error,
    StackTrace? stackTrace,
  }) async {
    final buffer = StringBuffer()
      ..write('${DateTime.now().toIso8601String()} [ERROR] $message');
    if (error != null) {
      buffer.write(' | error=$error');
    }
    if (stackTrace != null) {
      buffer.write('\n$stackTrace');
    }
    await _appLogFile.writeAsString(
      '${buffer.toString()}\n',
      mode: FileMode.append,
    );
  }

  Future<void> logCodexStderr(String line, {String? workspaceId}) async {
    final prefix = workspaceId == null ? '' : '[$workspaceId] ';
    final entry = '${DateTime.now().toIso8601String()} $prefix$line';
    await _codexStderrFile.writeAsString('$entry\n', mode: FileMode.append);
  }

  Future<void> logProtocol(String line, {String? workspaceId}) async {
    final payload = {
      'timestamp': DateTime.now().toIso8601String(),
      'workspaceId': workspaceId,
      'line': line,
    };
    final encoded = jsonEncode(payload);
    await _protocolFile.writeAsString('$encoded\n', mode: FileMode.append);

    _protocolBuffer.add(encoded);
    if (_protocolBuffer.length > _maxInMemoryProtocolLines) {
      _protocolBuffer.removeRange(
        0,
        _protocolBuffer.length - _maxInMemoryProtocolLines,
      );
    }
    _protocolStreamController.add(encoded);
  }

  Future<void> logAudit(AuditEntry entry) async {
    final line = jsonEncode(entry.toJson());
    await _auditFile.writeAsString('$line\n', mode: FileMode.append);
  }

  Future<List<String>> _readRecentProtocolLines(File file) async {
    if (!file.existsSync()) {
      return const [];
    }

    final randomAccess = await file.open();
    try {
      final length = await randomAccess.length();
      if (length <= 0) {
        return const [];
      }

      final start = math.max(0, length - _maxProtocolBootstrapBytes);
      await randomAccess.setPosition(start);
      final bytes = await randomAccess.read(length - start);
      if (bytes.isEmpty) {
        return const [];
      }

      final text = utf8.decode(bytes, allowMalformed: true);
      final parsedLines = const LineSplitter().convert(text);
      var lines = parsedLines;
      if (start > 0 && lines.isNotEmpty) {
        // The first line can be partial when reading a tail segment.
        lines = lines.sublist(1);
      }
      if (lines.length > _maxInMemoryProtocolLines) {
        return lines.sublist(lines.length - _maxInMemoryProtocolLines);
      }
      return lines;
    } finally {
      await randomAccess.close();
    }
  }

  Future<void> _truncateProtocolFileIfNeeded() async {
    if (!await _protocolFile.exists()) {
      return;
    }
    final length = await _protocolFile.length();
    if (length <= _maxProtocolFileBytes) {
      return;
    }

    final tailLines = await _readRecentProtocolLines(_protocolFile);
    final output = tailLines.isEmpty ? '' : '${tailLines.join('\n')}\n';
    await _protocolFile.writeAsString(output, flush: true);
  }

  Future<String> exportDiagnosticsZip(String targetFilePath) async {
    final archive = Archive();
    final files = [_appLogFile, _codexStderrFile, _protocolFile, _auditFile];

    for (final file in files) {
      if (!file.existsSync()) {
        continue;
      }
      final content = await file.readAsString();
      final redacted = await compute(redactSensitiveContent, content);
      final bytes = utf8.encode(redacted);
      archive.addFile(ArchiveFile(p.basename(file.path), bytes.length, bytes));
    }

    final encoded = ZipEncoder().encode(archive);

    final targetFile = File(targetFilePath);
    await targetFile.create(recursive: true);
    await targetFile.writeAsBytes(encoded, flush: true);
    await logApp('Diagnostics exported to $targetFilePath');
    return targetFile.path;
  }

  Future<void> dispose() async {
    await _protocolStreamController.close();
  }
}

String redactSensitiveContent(String input) {
  var output = input;

  // ignore: deprecated_member_use
  final tokenPattern = RegExp(r'(sk-[A-Za-z0-9]{16,})');
  output = output.replaceAllMapped(
    tokenPattern,
    (_) => '<redacted-openai-token>',
  );

  // ignore: deprecated_member_use
  final bearerPattern = RegExp(r'Bearer\s+[A-Za-z0-9._\-]+');
  output = output.replaceAllMapped(bearerPattern, (_) => 'Bearer <redacted>');

  // ignore: deprecated_member_use
  final apiKeyPattern = RegExp(
    r'("?(?:api[_-]?key|token|secret)"?\s*[:=]\s*")([^"]+)(")',
    caseSensitive: false,
  );
  output = output.replaceAllMapped(apiKeyPattern, (match) {
    return '${match.group(1)}<redacted>${match.group(3)}';
  });

  return output;
}
