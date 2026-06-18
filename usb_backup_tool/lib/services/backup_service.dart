import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';

class BackupResult {
  const BackupResult({
    required this.filesCopied,
    required this.duplicatesSkipped,
    required this.filesVerified,
    required this.bytesCopied,
  });

  final int filesCopied;
  final int duplicatesSkipped;
  final int filesVerified;
  final int bytesCopied;
}

class FileFingerprint {
  const FileFingerprint({
    required this.sha256Hash,
    required this.md5Hash,
    required this.size,
    required this.modified,
  });

  final String sha256Hash;
  final String md5Hash;
  final int size;
  final DateTime modified;

  String get duplicateKey =>
      '$sha256Hash|$md5Hash|$size|${modified.millisecondsSinceEpoch}';
}

class BackupService {
  Future<BackupResult> backupDrive({
    required String sourceDrive,
    required String backupFolder,
    required void Function(double progress) onProgress,
  }) async {
    final source = Directory(sourceDrive);
    if (!await source.exists()) {
      throw Exception('USB drive not found.');
    }

    if (_isBackupFolderInsideSourceDrive(backupFolder, sourceDrive)) {
      throw Exception(
        'Please select a backup folder on the PC, not on the USB drive.',
      );
    }

    final destinationRoot = Directory(
      _makeDestinationPath(backupFolder, sourceDrive),
    );
    await destinationRoot.create(recursive: true);

    final files = await _listFiles(source);
    final totalBytes = await _countBytes(files);

    if (files.isEmpty) {
      onProgress(1);
      return const BackupResult(
        filesCopied: 0,
        duplicatesSkipped: 0,
        filesVerified: 0,
        bytesCopied: 0,
      );
    }

    var progressBytes = 0;
    var copiedBytes = 0;
    var filesCopied = 0;
    var duplicatesSkipped = 0;
    var filesVerified = 0;
    final copiedFingerprints = <String>{};

    for (final file in files) {
      final sourceFingerprint = await _fingerprintFile(file);
      if (copiedFingerprints.contains(sourceFingerprint.duplicateKey)) {
        duplicatesSkipped++;
        progressBytes += sourceFingerprint.size;
        if (totalBytes > 0) {
          onProgress(progressBytes / totalBytes);
        }
        continue;
      }

      final relativePath = _relativePath(file.path, source.path);
      final targetPath = _join(destinationRoot.path, relativePath);
      final targetFile = File(targetPath);

      await targetFile.parent.create(recursive: true);
      final bytesWritten = await _copyFile(
        sourceFile: file,
        targetFile: targetFile,
        onChunkCopied: (chunkSize) {
          progressBytes += chunkSize;
          copiedBytes += chunkSize;
          if (totalBytes > 0) {
            onProgress(progressBytes / totalBytes);
          }
        },
      );

      final copiedFingerprint = await _fingerprintFile(targetFile);
      if (sourceFingerprint.sha256Hash != copiedFingerprint.sha256Hash ||
          sourceFingerprint.md5Hash != copiedFingerprint.md5Hash ||
          sourceFingerprint.size != copiedFingerprint.size ||
          sourceFingerprint.modified.millisecondsSinceEpoch !=
              copiedFingerprint.modified.millisecondsSinceEpoch) {
        throw Exception(
          'Verification failed for ${file.path}. Original and copied hashes or metadata do not match.',
        );
      }

      copiedFingerprints.add(sourceFingerprint.duplicateKey);
      filesCopied++;
      filesVerified++;
      if (bytesWritten == 0 && totalBytes == 0) {
        onProgress(filesCopied / files.length);
      }
    }

    onProgress(1);
    return BackupResult(
      filesCopied: filesCopied,
      duplicatesSkipped: duplicatesSkipped,
      filesVerified: filesVerified,
      bytesCopied: copiedBytes,
    );
  }

  Future<List<File>> _listFiles(Directory root) async {
    final files = <File>[];

    await for (final entity in root.list(recursive: true, followLinks: false)) {
      if (entity is File) {
        files.add(entity);
      }
    }

    return files;
  }

  Future<int> _countBytes(List<File> files) async {
    var total = 0;

    for (final file in files) {
      try {
        total += await file.length();
      } on FileSystemException {
        // Files can disappear or become locked while the USB drive is in use.
      }
    }

    return total;
  }

  Future<int> _copyFile({
    required File sourceFile,
    required File targetFile,
    required void Function(int chunkSize) onChunkCopied,
  }) async {
    var bytesWritten = 0;
    final sink = targetFile.openWrite();

    try {
      await for (final chunk in sourceFile.openRead()) {
        sink.add(chunk);
        bytesWritten += chunk.length;
        onChunkCopied(chunk.length);
      }
    } finally {
      await sink.close();
    }

    final modified = await sourceFile.lastModified();
    await targetFile.setLastModified(modified);
    return bytesWritten;
  }

  Future<FileFingerprint> _fingerprintFile(File file) async {
    final sha256Hash = await sha256.bind(file.openRead()).first;
    final md5Hash = await md5.bind(file.openRead()).first;

    return FileFingerprint(
      sha256Hash: sha256Hash.toString(),
      md5Hash: md5Hash.toString(),
      size: await file.length(),
      modified: await file.lastModified(),
    );
  }

  String _makeDestinationPath(String backupFolder, String sourceDrive) {
    final driveName = sourceDrive.replaceAll(':\\', '').replaceAll(':', '');
    final now = DateTime.now();
    final date =
        '${now.year}-${_twoDigits(now.month)}-${_twoDigits(now.day)}_${_twoDigits(now.hour)}-${_twoDigits(now.minute)}-${_twoDigits(now.second)}';
    return _join(backupFolder, 'USB_${driveName}_Backup_$date');
  }

  bool _isBackupFolderInsideSourceDrive(
    String backupFolder,
    String sourceDrive,
  ) {
    final folder = backupFolder.toLowerCase();
    final drive = sourceDrive.toLowerCase();
    return folder == drive || folder.startsWith(drive);
  }

  String _relativePath(String fullPath, String rootPath) {
    final normalizedRoot = rootPath.endsWith(Platform.pathSeparator)
        ? rootPath
        : '$rootPath${Platform.pathSeparator}';

    if (fullPath.startsWith(normalizedRoot)) {
      return fullPath.substring(normalizedRoot.length);
    }

    return fullPath.split(Platform.pathSeparator).last;
  }

  String _join(String first, String second) {
    if (first.endsWith(Platform.pathSeparator)) {
      return '$first$second';
    }
    return '$first${Platform.pathSeparator}$second';
  }

  String _twoDigits(int value) => value.toString().padLeft(2, '0');
}
