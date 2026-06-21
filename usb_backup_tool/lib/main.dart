import 'dart:async';

import 'package:flutter/material.dart';
import 'services/system_info_service.dart';
import 'models/storage_device.dart';
import 'services/backup_service.dart';
import 'services/secure_erase_service.dart';
import 'services/usb_detection_service.dart';
import 'services/windows_service.dart';

void main() {
  runApp(const UsbBackupApp());
}

class UsbBackupApp extends StatelessWidget {
  const UsbBackupApp({super.key}); // constructor

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'USB Backup Tool',

      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF7C3AED)),
        scaffoldBackgroundColor: const Color(0xFF3B0A6D),
        useMaterial3: true,
      ),
      home: const BackupHomePage(),
    );
  }
}

class BackupHomePage extends StatefulWidget {
  const BackupHomePage({super.key});

  @override
  State<BackupHomePage> createState() => _BackupHomePageState();
}

class _BackupHomePageState extends State<BackupHomePage> {
  final UsbDetectionService _usbService = UsbDetectionService();
  final BackupService _backupService = BackupService();
  final SecureEraseService _secureEraseService = SecureEraseService();

  final SystemInfoService _systemInfoService = SystemInfoService();

  StreamSubscription<List<StorageDevice>>? _deviceSubscription;
  List<StorageDevice> _devices = <StorageDevice>[];
  StorageDevice? _selectedDevice;
  String? _backupFolder;
  String _status = 'Waiting for an external USB storage device...';
  double _progress = 0;
  bool _isBackingUp = false;
  List<String> _eraseTargets = <String>[];
  String _eraseStatus = 'Select files or folders from the connected USB drive.';
  double _eraseProgress = 0;
  String _eraseSpeed = '0 B/s';
  String _eraseElapsed = '00:00';
  bool _isErasing = false;
  int _selectedOption = 0;

  SystemInfo? _systemInfo;
  String _systemInfoStatus = 'Open System Information and refresh details.';
  bool _isLoadingSystemInfo = false;

  final List<_FeatureOption> _options = const [
    _FeatureOption('Disk Information', Icons.storage_rounded),
    _FeatureOption('SMART', Icons.health_and_safety_rounded),
    _FeatureOption('Secure Erase', Icons.delete_forever_rounded),
    _FeatureOption('Data Transfer', Icons.drive_folder_upload_rounded),
    _FeatureOption('Performance Testing', Icons.speed_rounded),
    _FeatureOption('Scanning Error', Icons.fact_check_rounded),
    _FeatureOption('System Information', Icons.computer_rounded),
    _FeatureOption('Coming Soon', Icons.add_circle_outline_rounded),
    _FeatureOption('Coming Soon', Icons.add_circle_outline_rounded),
  ];

  @override
  void initState() {
    super.initState();
    _deviceSubscription = _usbService.devices.listen(_onStorageDevicesChanged);
    _usbService.start();
  }

  void _onStorageDevicesChanged(List<StorageDevice> devices) {
    setState(() {
      _devices = devices;
      if (devices.isEmpty) {
        _selectedDevice = null;
        _status = 'Waiting for an external USB storage device...';
      } else if (_selectedDevice == null ||
          !devices.any((device) => device.path == _selectedDevice!.path)) {
        _selectedDevice = devices.first;
        _status = 'Detected: ${_selectedDevice!.displayName}';
      }
    });
  }

  Future<void> _selectBackupFolder() async {
    final folder = await WindowsService.pickFolder();
    if (folder == null) {
      return;
    }

    setState(() {
      _backupFolder = folder;
      _status = 'Backup folder selected.';
    });
  }

  Future<void> _startBackup() async {
    final device = _selectedDevice;
    final destination = _backupFolder;

    if (device == null) {
      _showMessage('Please connect an external USB storage device first.');
      return;
    }

    if (destination == null) {
      _showMessage('Please select a backup folder first.');
      return;
    }

    setState(() {
      _isBackingUp = true;
      _progress = 0;
      _status = 'Preparing backup...';
    });

    try {
      final result = await _backupService.backupDrive(
        sourceDrive: device.path,
        backupFolder: destination,
        onProgress: (progress) {
          if (!mounted) {
            return;
          }
          setState(() {
            _progress = progress;
            _status =
                'Backing up files... ${(_progress * 100).toStringAsFixed(0)}%';
          });
        },
      );

      if (!mounted) {
        return;
      }
      setState(() {
        _progress = 1;
        _status =
            'Backup completed. ${result.filesCopied} copied, ${result.filesVerified} verified, ${result.duplicatesSkipped} duplicates skipped.';
      });
      _showMessage('Backup completed successfully.');
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _status = 'Backup failed: $error';
      });
      _showMessage('Backup failed: $error');
    } finally {
      if (mounted) {
        setState(() {
          _isBackingUp = false;
        });
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  void dispose() {
    _deviceSubscription?.cancel();
    _usbService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF3B0A6D),
      appBar: AppBar(
        title: const Text('USB Backup Tool'),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF2E075C), Color(0xFF6D28D9), Color(0xFF0891B2)],
          ),
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: const Color(0xFFE0F7FF).withOpacity(0.92),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                    color: Colors.white.withOpacity(0.7),
                    width: 1.4,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.22),
                      blurRadius: 28,
                      offset: const Offset(0, 14),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'USB Backup Tool',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Color(0xFF34105F),
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'External USB Drive Utility',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Color(0xFF7C3AED),
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 18),
                    _FeatureGrid(
                      options: _options,
                      selectedIndex: _selectedOption,
                      onSelected: (index) {
                        setState(() {
                          _selectedOption = index;
                        });
                      },
                    ),
                    const SizedBox(height: 18),
                    _buildSelectedFeature(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSelectedFeature() {
    switch (_selectedOption) {
      case 0:
        return _DiskInformationPanel(device: _selectedDevice);
      case 2:
        return _buildSecureErasePanel();
      case 3:
        return _buildDataTransferPanel();
      case 6:
        return _buildSystemInformationPanel();
      default:
        return _ComingSoonPanel(option: _options[_selectedOption].title);
    }
  }

  Widget _buildDataTransferPanel() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _InfoRow(
          label: 'Detected USB devices',
          value:
              _selectedDevice?.displayName ??
              'No external USB storage detected',
        ),
        const SizedBox(height: 12),
        if (_devices.length > 1)
          DropdownButtonFormField<String>(
            initialValue: _selectedDevice?.path,
            isExpanded: true,
            decoration: _fieldDecoration('Choose USB device'),
            dropdownColor: const Color(0xFFE0F7FF),
            items: _devices
                .map(
                  (device) => DropdownMenuItem(
                    value: device.path,
                    child: Text(
                      device.displayName,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                )
                .toList(),
            onChanged: _isBackingUp
                ? null
                : (value) {
                    setState(() {
                      _selectedDevice = _devices.firstWhere(
                        (device) => device.path == value,
                      );
                    });
                  },
          ),
        if (_devices.length > 1) const SizedBox(height: 12),
        _InfoRow(
          label: 'Selected backup path ',
          value: _backupFolder ?? 'No folder selected',
        ),
        const SizedBox(height: 12),
        _InfoRow(label: 'Backup status', value: _status),
        const SizedBox(height: 20),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: _isBackingUp ? _progress : null,
            minHeight: 11,
            backgroundColor: Colors.white.withOpacity(0.7),
            color: const Color(0xFF06B6D4),
          ),
        ),
        const SizedBox(height: 24),

        Wrap(
          spacing: 12,
          runSpacing: 12,
          alignment: WrapAlignment.center,
          children: [
            _BubbleButton(
              text: 'Select Backup Folder',
              filled: false,
              onPressed: _isBackingUp ? null : _selectBackupFolder,
            ),
            _BubbleButton(
              text: 'Start Backup',
              filled: true,
              onPressed: _isBackingUp ? null : _startBackup,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSystemInformationPanel() {
    final info = _systemInfo;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _InfoRow(label: 'System status', value: _systemInfoStatus),
        const SizedBox(height: 12),
        if (info != null) ...[
          _DetailRow(label: 'Device name', value: info.deviceName),
          _DetailRow(label: 'Windows', value: info.windowsName),
          _DetailRow(label: 'Windows version', value: info.windowsVersion),
          _DetailRow(label: 'Manufacturer', value: info.manufacturer),
          _DetailRow(label: 'Laptop / device model', value: info.model),
          _DetailRow(label: 'System directory', value: info.systemDirectory),
          _DetailRow(label: 'OS architecture', value: info.osArchitecture),
          const SizedBox(height: 12),
        ],
        Center(
          child: _BubbleButton(
            text: _isLoadingSystemInfo ? 'Reading Info...' : 'Refresh Info',
            filled: true,
            onPressed: _isLoadingSystemInfo ? null : _refreshSystemInfo,
          ),
        ),
      ],
    );
  }

  Future<void> _refreshSystemInfo() async {
    setState(() {
      _isLoadingSystemInfo = true;
      _systemInfoStatus = 'Reading laptop system information...';
    });

    try {
      final info = await _systemInfoService.getSystemInfo();
      if (!mounted) {
        return;
      }
      setState(() {
        _systemInfo = info;
        _systemInfoStatus = 'System information loaded.';
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _systemInfo = null;
        _systemInfoStatus = 'Unable to read system information: $error';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingSystemInfo = false;
        });
      }
    }
  }

  Widget _buildSecureErasePanel() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _InfoRow(
          label: 'Detected USB device',
          value:
              _selectedDevice?.displayName ??
              'No external USB storage detected',
        ),
        const SizedBox(height: 12),
        _InfoRow(
          label: 'Selected erase items',
          value: _eraseTargets.isEmpty
              ? 'No files or folders selected'
              : _eraseTargets.join('\n'),
        ),
        const SizedBox(height: 12),
        _InfoRow(label: 'Erase status', value: _eraseStatus),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _InfoRow(label: 'Speed', value: _eraseSpeed),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _InfoRow(label: 'Elapsed time', value: _eraseElapsed),
            ),
          ],
        ),
        const SizedBox(height: 20),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: _isErasing ? _eraseProgress : null,
            minHeight: 11,
            backgroundColor: Colors.white.withOpacity(0.7),
            color: const Color(0xFF7C3AED),
          ),
        ),
        const SizedBox(height: 24),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          alignment: WrapAlignment.center,
          children: [
            _BubbleButton(
              text: 'Select Files',
              filled: false,
              onPressed: _isErasing ? null : _selectEraseFiles,
            ),
            _BubbleButton(
              text: 'Select Folder',
              filled: false,
              onPressed: _isErasing ? null : _selectEraseFolder,
            ),
            _BubbleButton(
              text: 'Secure Erase',
              filled: true,
              onPressed: _isErasing ? null : _confirmAndErase,
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _selectEraseFiles() async {
    final device = _selectedDevice;
    if (device == null) {
      _showMessage('Please connect an external USB storage device first.');
      return;
    }

    final files = await WindowsService.pickFiles(initialFolder: device.path);
    final validFiles = files
        .where((path) => _isInsideSelectedDrive(path))
        .toList();
    if (validFiles.length != files.length) {
      _showMessage('Only files inside the selected USB drive can be erased.');
    }

    setState(() {
      _eraseTargets = {..._eraseTargets, ...validFiles}.toList();
      _eraseStatus = '${_eraseTargets.length} item(s) selected for erase.';
    });
  }

  Future<void> _selectEraseFolder() async {
    final device = _selectedDevice;
    if (device == null) {
      _showMessage('Please connect an external USB storage device first.');
      return;
    }

    final folder = await WindowsService.pickFolder();
    if (folder == null) {
      return;
    }

    if (!_isInsideSelectedDrive(folder) || _samePath(folder, device.path)) {
      _showMessage(
        'Please select a folder inside the USB drive, not the drive root.',
      );
      return;
    }

    setState(() {
      _eraseTargets = {..._eraseTargets, folder}.toList();
      _eraseStatus = '${_eraseTargets.length} item(s) selected for erase.';
    });
  }

  Future<void> _confirmAndErase() async {
    final device = _selectedDevice;
    if (device == null) {
      _showMessage('Please connect an external USB storage device first.');
      return;
    }

    if (_eraseTargets.isEmpty) {
      _showMessage('Please select files or folders to erase.');
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm secure erase'),
        content: Text(
          'This will overwrite and delete ${_eraseTargets.length} selected item(s). This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Erase'),
          ),
        ],
      ),
    );

    if (confirmed != true) {
      return;
    }

    setState(() {
      _isErasing = true;
      _eraseProgress = 0;
      _eraseSpeed = '0 B/s';
      _eraseElapsed = '00:00';
      _eraseStatus = 'Secure erase started...';
    });

    try {
      final result = await _secureEraseService.eraseTargets(
        sourceDrive: device.path,
        targets: List<String>.from(_eraseTargets),
        onProgress: (progress) {
          if (!mounted) {
            return;
          }
          setState(() {
            _eraseProgress = progress.progress.clamp(0.0, 1.0).toDouble();
            _eraseSpeed =
                '${_formatBytes(progress.speedBytesPerSecond.round())}/s';
            _eraseElapsed = _formatDuration(progress.elapsed);
            _eraseStatus = 'Erasing: ${progress.currentPath}';
          });
        },
      );

      if (!mounted) {
        return;
      }
      setState(() {
        _eraseTargets = <String>[];
        _eraseProgress = 1;
        _eraseSpeed =
            '${_formatBytes(result.elapsed.inMilliseconds <= 0 ? 0 : (result.bytesProcessed / (result.elapsed.inMilliseconds / 1000)).round())}/s';
        _eraseElapsed = _formatDuration(result.elapsed);
        _eraseStatus =
            'Secure erase completed. ${result.filesDeleted} file(s) deleted.';
      });
      _showMessage('Secure erase completed successfully.');
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _eraseStatus = 'Secure erase stopped: $error';
      });
      _showMessage('Secure erase stopped: $error');
    } finally {
      if (mounted) {
        setState(() {
          _isErasing = false;
        });
      }
    }
  }

  bool _isInsideSelectedDrive(String path) {
    final device = _selectedDevice;
    if (device == null) {
      return false;
    }
    return path.toLowerCase().startsWith(device.path.toLowerCase());
  }

  bool _samePath(String first, String second) {
    var normalizedFirst = first.toLowerCase();
    var normalizedSecond = second.toLowerCase();
    if (normalizedFirst.endsWith('\\')) {
      normalizedFirst = normalizedFirst.substring(
        0,
        normalizedFirst.length - 1,
      );
    }
    if (normalizedSecond.endsWith('\\')) {
      normalizedSecond = normalizedSecond.substring(
        0,
        normalizedSecond.length - 1,
      );
    }
    return normalizedFirst == normalizedSecond;
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    final hours = duration.inHours;

    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:$minutes:$seconds';
    }
    return '$minutes:$seconds';
  }

  String _formatBytes(int bytes) {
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

  InputDecoration _fieldDecoration(String label) {
    return InputDecoration(
      labelText: label,
      filled: true,
      fillColor: const Color(0xFFBAF3FF),
      labelStyle: const TextStyle(color: Color(0xFF34105F)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: Color(0xFF67E8F9), width: 1.5),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: Color(0xFF7C3AED), width: 2),
      ),
    );
  }
}

class _FeatureOption {
  const _FeatureOption(this.title, this.icon);

  final String title;
  final IconData icon;
}

class _FeatureGrid extends StatelessWidget {
  const _FeatureGrid({
    required this.options,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<_FeatureOption> options;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: options.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.22,
      ),
      itemBuilder: (context, index) {
        final option = options[index];
        final selected = index == selectedIndex;

        return InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => onSelected(index),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: selected
                  ? const Color(0xFF7C3AED)
                  : const Color(0xFFBAF3FF),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: selected ? Colors.white : const Color(0xFF67E8F9),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: selected
                      ? const Color(0xFF7C3AED).withOpacity(0.32)
                      : const Color(0xFF06B6D4).withOpacity(0.16),
                  blurRadius: 14,
                  offset: const Offset(0, 7),
                ),
              ],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  option.icon,
                  color: selected ? Colors.white : const Color(0xFF34105F),
                  size: 25,
                ),
                const SizedBox(height: 8),
                Text(
                  option.title,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: selected ? Colors.white : const Color(0xFF34105F),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _DiskInformationPanel extends StatelessWidget {
  const _DiskInformationPanel({required this.device});

  final StorageDevice? device;

  @override
  Widget build(BuildContext context) {
    final selectedDevice = device;

    if (selectedDevice == null) {
      return const _ComingSoonPanel(
        option: 'Disk Information',
        message: 'Connect an external USB drive to view disk information.',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _DiskUsageBar(device: selectedDevice),
        _InfoRow(
          label: 'Connected USB drive',
          value: selectedDevice.displayName,
        ),
        const SizedBox(height: 12),
        const SizedBox(height: 12),
        _DetailRow(label: 'Drive letter', value: selectedDevice.path),
        _DetailRow(
          label: 'Volume name',
          value: selectedDevice.volumeName.isEmpty
              ? 'Not named'
              : selectedDevice.volumeName,
        ),
        _DetailRow(
          label: 'File system',
          value: selectedDevice.fileSystem.isEmpty
              ? 'Unknown'
              : selectedDevice.fileSystem,
        ),
        _DetailRow(label: 'Drive type', value: selectedDevice.type),
        _DetailRow(label: 'Total capacity', value: selectedDevice.totalText),
        _DetailRow(label: 'Free space', value: selectedDevice.freeText),
        _DetailRow(label: 'Used space', value: selectedDevice.usedText),
      ],
    );
  }
}

class _DiskUsageBar extends StatelessWidget {
  const _DiskUsageBar({required this.device});

  final StorageDevice device;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFBAF3FF).withOpacity(0.72),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF67E8F9), width: 1.4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Disk usage',
            style: TextStyle(
              color: Color(0xFF34105F),
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: device.usedFraction,
              minHeight: 12,
              backgroundColor: Colors.white.withOpacity(0.72),
              color: const Color(0xFF7C3AED),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${device.usedText} used of ${device.totalText}',
            style: const TextStyle(
              color: Color(0xFF123047),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: Color(0xFF34105F),
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                color: Color(0xFF123047),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ComingSoonPanel extends StatelessWidget {
  const _ComingSoonPanel({required this.option, this.message});

  final String option;
  final String? message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFBAF3FF).withOpacity(0.72),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF67E8F9), width: 1.4),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.construction_rounded,
            color: Color(0xFF7C3AED),
            size: 34,
          ),
          const SizedBox(height: 10),
          Text(
            option,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF34105F),
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message ??
                'This feature is ready in the menu and can be implemented next.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF123047),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _BubbleButton extends StatelessWidget {
  const _BubbleButton({
    required this.text,
    required this.filled,
    required this.onPressed,
  });

  final String text;
  final bool filled;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;

    return SizedBox(
      width: 260,
      height: 54,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(99),
          gradient: enabled
              ? LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: filled
                      ? const [
                          Color(0xFF38BDF8),
                          Color(0xFF06B6D4),
                          Color(0xFF7C3AED),
                        ]
                      : const [
                          Color(0xFFFFFFFF),
                          Color(0xFFBAF3FF),
                          Color(0xFF67E8F9),
                        ],
                )
              : const LinearGradient(
                  colors: [Color(0xFFCBD5E1), Color(0xFFE2E8F0)],
                ),
          boxShadow: enabled
              ? [
                  BoxShadow(
                    color: const Color(0xFF06B6D4).withOpacity(0.35),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                  BoxShadow(
                    color: Colors.white.withOpacity(0.8),
                    blurRadius: 8,
                    offset: const Offset(-3, -3),
                  ),
                ]
              : const [],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(99),
            onTap: onPressed,
            child: Stack(
              children: [
                Positioned(
                  left: 18,
                  top: 8,
                  child: Container(
                    width: 52,
                    height: 14,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.65),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                Center(
                  child: Text(
                    text,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: filled ? Colors.white : const Color(0xFF34105F),
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFBAF3FF).withOpacity(0.72),
        border: Border.all(color: const Color(0xFF67E8F9), width: 1.4),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF06B6D4).withOpacity(0.14),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: textTheme.labelLarge?.copyWith(
              color: const Color(0xFF34105F),
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          SelectableText(
            value,
            style: textTheme.bodyLarge?.copyWith(
              color: const Color(0xFF123047),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
