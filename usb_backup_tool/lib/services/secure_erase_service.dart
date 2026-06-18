import 'dart:async';
import 'dart:io';

class SecureEraseProgress {
  const SecureEraseProgress({
    required this.progress,
    required this.bytesProcessed,
    required this.speedBytesPerSecond,
    required this.elapsed,
    required this.currentPath,
  });

  final double progress;
  final int bytesProcessed;
  final double speedBytesPerSecond;
  final Duration elapsed;
  final String currentPath;
}

class SecureEraseResult {
  const SecureEraseResult({
    required this.filesDeleted,
    required this.bytesProcessed,
    required this.elapsed,
  });

  final int filesDeleted;
  final int bytesProcessed;
  final Duration elapsed;
}

class SecureEraseService {
  static const int _chunkSize = 1024 * 1024;

  Future<SecureEraseResult> eraseTargets({
    required String sourceDrive,
    required List<String> targets,
    required void Function(SecureEraseProgress progress) onProgress,
  }) async {
    if (targets.isEmpty) {
      throw Exception('Please select files or folders to erase.');
    }

    final drive = Directory(sourceDrive);
    if (!await drive.exists()) {
      throw Exception('USB drive is not connected.');
    }

    for (final target in targets) {
      if (!_isInsideDrive(target, sourceDrive)) {
        throw Exception('Selected item is not inside the connected USB drive.');
      }
      if (_samePath(target, sourceDrive)) {
        throw Exception('The whole drive root cannot be erased from this screen.');
      }
    }

    final files = await _collectFiles(targets);
    final totalBytes = await _countBytes(files);
    final stopwatch = Stopwatch()..start();

    var bytesProcessed = 0;
    var filesDeleted = 0;

    for (final file in files) {
      await _ensureDriveConnected(sourceDrive);
      final fileLength = await file.length();

      await _overwriteFile(
        file: file,
        sourceDrive: sourceDrive,
        onChunk: (chunkBytes) {
          bytesProcessed += chunkBytes;
          final elapsedSeconds = stopwatch.elapsedMilliseconds / 1000;
          final speed = elapsedSeconds <= 0 ? 0 : bytesProcessed / elapsedSeconds;

          onProgress(
            SecureEraseProgress(
              progress: totalBytes <= 0 ? 0 : bytesProcessed / totalBytes,
              bytesProcessed: bytesProcessed,
              speedBytesPerSecond: speed.toDouble(),
              elapsed: stopwatch.elapsed,
              currentPath: file.path,
            ),
          );
        },
      );

      await _ensureDriveConnected(sourceDrive);
      await file.delete();
      filesDeleted++;

      if (fileLength == 0) {
        onProgress(
          SecureEraseProgress(
            progress: filesDeleted / files.length,
            bytesProcessed: bytesProcessed,
            speedBytesPerSecond: 0,
            elapsed: stopwatch.elapsed,
            currentPath: file.path,
          ),
        );
      }
    }

    for (final target in targets) {
      final directory = Directory(target);
      if (await directory.exists()) {
        await _ensureDriveConnected(sourceDrive);
        await directory.delete(recursive: true);
      }
    }

    stopwatch.stop();
    onProgress(
      SecureEraseProgress(
        progress: 1,
        bytesProcessed: bytesProcessed,
        speedBytesPerSecond: stopwatch.elapsedMilliseconds <= 0
            ? 0
            : bytesProcessed / (stopwatch.elapsedMilliseconds / 1000),
        elapsed: stopwatch.elapsed,
        currentPath: 'Completed',
      ),
    );

    return SecureEraseResult(
      filesDeleted: filesDeleted,
      bytesProcessed: bytesProcessed,
      elapsed: stopwatch.elapsed,
    );
  }

  Future<List<File>> _collectFiles(List<String> targets) async {
    final files = <File>[];

    for (final target in targets) {
      final file = File(target);
      if (await file.exists()) {
        files.add(file);
        continue;
      }

      final directory = Directory(target);
      if (await directory.exists()) {
        await for (final entity in directory.list(
          recursive: true,
          followLinks: false,
        )) {
          if (entity is File) {
            files.add(entity);
          }
        }
      }
    }

    return files;
  }

  Future<int> _countBytes(List<File> files) async {
    var total = 0;
    for (final file in files) {
      total += await file.length();
    }
    return total;
  }

  Future<void> _overwriteFile({
    required File file,
    required String sourceDrive,
    required void Function(int chunkBytes) onChunk,
  }) async {
    final length = await file.length();
    if (length == 0) {
      return;
    }

    final zeros = List<int>.filled(_chunkSize, 0);
    final randomAccessFile = await file.open(mode: FileMode.writeOnly);

    try {
      var remaining = length;
      while (remaining > 0) {
        await _ensureDriveConnected(sourceDrive);
        final writeSize = remaining > _chunkSize ? _chunkSize : remaining;
        await randomAccessFile.writeFrom(zeros, 0, writeSize);
        remaining -= writeSize;
        onChunk(writeSize);
      }
      await randomAccessFile.flush();
    } finally {
      await randomAccessFile.close();
    }
  }

  Future<void> _ensureDriveConnected(String sourceDrive) async {
    if (!await Directory(sourceDrive).exists()) {
      throw Exception('USB drive was disconnected. Secure erase stopped.');
    }
  }

  bool _isInsideDrive(String path, String sourceDrive) {
    final normalizedPath = path.toLowerCase();
    final normalizedDrive = sourceDrive.toLowerCase();
    return normalizedPath.startsWith(normalizedDrive);
  }

  bool _samePath(String first, String second) {
    var normalizedFirst = first.toLowerCase();
    var normalizedSecond = second.toLowerCase();

    if (normalizedFirst.endsWith(Platform.pathSeparator)) {
      normalizedFirst = normalizedFirst.substring(0, normalizedFirst.length - 1);
    }
    if (normalizedSecond.endsWith(Platform.pathSeparator)) {
      normalizedSecond =
          normalizedSecond.substring(0, normalizedSecond.length - 1);
    }

    return normalizedFirst == normalizedSecond;
  }
}
