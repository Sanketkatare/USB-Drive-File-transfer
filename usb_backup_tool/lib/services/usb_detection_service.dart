import 'dart:async';

import '../models/storage_device.dart';
import 'windows_service.dart';

class UsbDetectionService {
  final StreamController<List<StorageDevice>> _controller =
      StreamController<List<StorageDevice>>.broadcast();

  Timer? _timer;
  List<StorageDevice> _lastDevices = <StorageDevice>[];

  Stream<List<StorageDevice>> get devices => _controller.stream;

  void start() {
    _checkNow();
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => _checkNow());
  }

  Future<void> _checkNow() async {
    try {
      final currentDevices = await WindowsService.getStorageDevices();
      currentDevices.sort((first, second) => first.path.compareTo(second.path));

      if (!_sameList(_lastDevices, currentDevices)) {
        _lastDevices = currentDevices;
        _controller.add(List<StorageDevice>.unmodifiable(currentDevices));
      }
    } catch (error) {
      _controller.addError(error);
    }
  }

  bool _sameList(List<StorageDevice> first, List<StorageDevice> second) {
    if (first.length != second.length) {
      return false;
    }

    for (var index = 0; index < first.length; index++) {
      if (first[index].path != second[index].path ||
          first[index].type != second[index].type) {
        return false;
      }
    }

    return true;
  }

  void dispose() {
    _timer?.cancel();
    _controller.close();
  }
}
