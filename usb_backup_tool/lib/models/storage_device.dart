class StorageDevice {
  const StorageDevice({
    required this.path,
    required this.type,
    required this.label,
    required this.volumeName,
    required this.fileSystem,
    required this.totalBytes,
    required this.freeBytes,
  });

  final String path;
  final String type;
  final String label;
  final String volumeName;
  final String fileSystem;
  final int totalBytes;
  final int freeBytes;

  factory StorageDevice.fromMap(Map<dynamic, dynamic> map) {
    return StorageDevice(
      path: map['path'] as String? ?? '',
      type: map['type'] as String? ?? 'Unknown',
      label: map['label'] as String? ?? 'Unknown storage',
      volumeName: map['volumeName'] as String? ?? '',
      fileSystem: map['fileSystem'] as String? ?? '',
      totalBytes: map['totalBytes'] as int? ?? 0,
      freeBytes: map['freeBytes'] as int? ?? 0,
    );
  }

  String get displayName => '$path - $label';

  String get usedText => _formatBytes(totalBytes - freeBytes);

  String get freeText => _formatBytes(freeBytes);

  String get totalText => _formatBytes(totalBytes);

  double get usedFraction {
    if (totalBytes <= 0) {
      return 0;
    }
    return (totalBytes - freeBytes) / totalBytes;
  }

  static String _formatBytes(int bytes) {
    if (bytes <= 0) {
      return '0 B';
    }

    const units = ['B', 'KB', 'MB', 'GB', 'TB'];
    var size = bytes.toDouble();
    var unitIndex = 0;

    while (size >= 1024 && unitIndex < units.length - 1) {
      size = size / 1024;
      unitIndex++;
    }

    return '${size.toStringAsFixed(size >= 10 ? 1 : 2)} ${units[unitIndex]}';
  }
}
