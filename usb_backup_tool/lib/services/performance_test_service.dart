import 'dart:io';
import 'dart:math';

class PerformanceProgress {
  const PerformanceProgress({
    required this.progress,
    required this.status,
  });

  final double progress;
  final String status;
}

class PerformanceResult {
  const PerformanceResult({
    required this.driveName,
    required this.sequentialReadMbps,
    required this.sequentialWriteMbps,
    required this.randomReadIops,
    required this.randomWriteIops,
    required this.averageLatencyMs,
    required this.status,
  });

  final String driveName;
  final double sequentialReadMbps;
  final double sequentialWriteMbps;
  final int randomReadIops;
  final int randomWriteIops;
  final double averageLatencyMs;
  final String status;
}

class PerformanceTestService {
  static const int _testFileSize = 64 * 1024 * 1024;
  static const int _chunkSize = 1024 * 1024;
  static const int _randomBlockSize = 4 * 1024;
  static const int _randomOperations = 1500;

  Future<PerformanceResult> runTest({
    required String drivePath,
    required String driveName,
    required void Function(PerformanceProgress progress) onProgress,
  }) async {
    await _ensureDriveConnected(drivePath);

    final testFile = File(
      _join(drivePath, 'usb_backup_tool_performance_test.tmp'),
    );
    final chunk = List<int>.generate(_chunkSize, (index) => index % 251);
    final randomBlock = List<int>.generate(
      _randomBlockSize,
      (index) => (index * 31) % 251,
    );

    try {
      onProgress(
        const PerformanceProgress(
          progress: 0.05,
          status: 'Running sequential write test...',
        ),
      );
      final writeMbps = await _sequentialWrite(
        drivePath: drivePath,
        file: testFile,
        chunk: chunk,
      );

      onProgress(
        const PerformanceProgress(
          progress: 0.35,
          status: 'Running sequential read test...',
        ),
      );
      final readMbps = await _sequentialRead(
        drivePath: drivePath,
        file: testFile,
      );

      onProgress(
        const PerformanceProgress(
          progress: 0.60,
          status: 'Running random read test...',
        ),
      );
      final randomRead = await _randomRead(
        drivePath: drivePath,
        file: testFile,
      );

      onProgress(
        const PerformanceProgress(
          progress: 0.78,
          status: 'Running random write test...',
        ),
      );
      final randomWrite = await _randomWrite(
        drivePath: drivePath,
        file: testFile,
        block: randomBlock,
      );

      final averageLatency =
          1000 / max(1, (randomRead + randomWrite) / 2).toDouble();
      final status = _statusFor(readMbps, writeMbps, randomRead, randomWrite);

      onProgress(
        const PerformanceProgress(
          progress: 1,
          status: 'Performance test completed.',
        ),
      );

      return PerformanceResult(
        driveName: driveName,
        sequentialReadMbps: readMbps,
        sequentialWriteMbps: writeMbps,
        randomReadIops: randomRead,
        randomWriteIops: randomWrite,
        averageLatencyMs: averageLatency,
        status: status,
      );
    } finally {
      if (await testFile.exists()) {
        await testFile.delete();
      }
    }
  }

  Future<double> _sequentialWrite({
    required String drivePath,
    required File file,
    required List<int> chunk,
  }) async {
    final stopwatch = Stopwatch()..start();
    final sink = file.openWrite();

    try {
      var written = 0;
      while (written < _testFileSize) {
        await _ensureDriveConnected(drivePath);
        sink.add(chunk);
        written += chunk.length;
      }
    } finally {
      await sink.close();
    }

    stopwatch.stop();
    return _mbPerSecond(_testFileSize, stopwatch.elapsed);
  }

  Future<double> _sequentialRead({
    required String drivePath,
    required File file,
  }) async {
    final stopwatch = Stopwatch()..start();
    var read = 0;

    await for (final chunk in file.openRead()) {
      await _ensureDriveConnected(drivePath);
      read += chunk.length;
    }

    stopwatch.stop();
    return _mbPerSecond(read, stopwatch.elapsed);
  }

  Future<int> _randomRead({
    required String drivePath,
    required File file,
  }) async {
    final random = Random(7);
    final access = await file.open(mode: FileMode.read);
    final stopwatch = Stopwatch()..start();

    try {
      for (var index = 0; index < _randomOperations; index++) {
        await _ensureDriveConnected(drivePath);
        final position = _randomPosition(random);
        await access.setPosition(position);
        await access.read(_randomBlockSize);
      }
    } finally {
      await access.close();
    }

    stopwatch.stop();
    return _iops(_randomOperations, stopwatch.elapsed);
  }

  Future<int> _randomWrite({
    required String drivePath,
    required File file,
    required List<int> block,
  }) async {
    final random = Random(11);
    final access = await file.open(mode: FileMode.writeOnly);
    final stopwatch = Stopwatch()..start();

    try {
      for (var index = 0; index < _randomOperations; index++) {
        await _ensureDriveConnected(drivePath);
        final position = _randomPosition(random);
        await access.setPosition(position);
        await access.writeFrom(block);
      }
      await access.flush();
    } finally {
      await access.close();
    }

    stopwatch.stop();
    return _iops(_randomOperations, stopwatch.elapsed);
  }

  int _randomPosition(Random random) {
    final blockCount = _testFileSize ~/ _randomBlockSize;
    return random.nextInt(blockCount) * _randomBlockSize;
  }

  double _mbPerSecond(int bytes, Duration elapsed) {
    final seconds = elapsed.inMicroseconds / 1000000;
    if (seconds <= 0) {
      return 0;
    }
    return (bytes / 1024 / 1024) / seconds;
  }

  int _iops(int operations, Duration elapsed) {
    final seconds = elapsed.inMicroseconds / 1000000;
    if (seconds <= 0) {
      return 0;
    }
    return (operations / seconds).round();
  }

  String _statusFor(
    double readMbps,
    double writeMbps,
    int randomReadIops,
    int randomWriteIops,
  ) {
    if (readMbps >= 800 && writeMbps >= 500 && randomReadIops >= 8000) {
      return 'Excellent';
    }
    if (readMbps >= 250 && writeMbps >= 150 && randomReadIops >= 2500) {
      return 'Good';
    }
    if (readMbps >= 80 && writeMbps >= 40) {
      return 'Average';
    }
    return 'Slow';
  }

  Future<void> _ensureDriveConnected(String drivePath) async {
    if (!await Directory(drivePath).exists()) {
      throw Exception('USB drive was disconnected. Performance test stopped.');
    }
  }

  String _join(String first, String second) {
    if (first.endsWith(Platform.pathSeparator)) {
      return '$first$second';
    }
    return '$first${Platform.pathSeparator}$second';
  }
}
