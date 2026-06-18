import 'package:flutter/services.dart';

import '../models/storage_device.dart';

class WindowsService {
  static const MethodChannel _channel = MethodChannel(
    'usb_backup_tool/windows',
  );

  static Future<List<StorageDevice>> getStorageDevices() async {
    final devices = await _channel.invokeListMethod<dynamic>(
      'getStorageDevices',
    );
    return (devices ?? <dynamic>[])
        .map((device) => StorageDevice.fromMap(device as Map<dynamic, dynamic>))
        .where((device) => device.path.isNotEmpty)
        .toList();
  }

  static Future<String?> pickFolder() {
    return _channel.invokeMethod<String>('pickFolder');
  }

  static Future<List<String>> pickFiles({String? initialFolder}) async {
    final files = await _channel.invokeListMethod<String>(
      'pickFiles',
      <String, String?>{'initialFolder': initialFolder},
    );
    return files ?? <String>[];
  }
}
