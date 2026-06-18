import 'dart:convert';
import 'dart:io';

class SystemInfo {
  const SystemInfo({
    required this.deviceName,
    required this.windowsName,
    required this.windowsVersion,
    required this.manufacturer,
    required this.model,
    required this.systemDirectory,
    required this.osArchitecture,
  });

  final String deviceName;
  final String windowsName;
  final String windowsVersion;
  final String manufacturer;
  final String model;
  final String systemDirectory;
  final String osArchitecture;

  factory SystemInfo.fromJson(Map<String, dynamic> json) {
    return SystemInfo(
      deviceName: json['DeviceName']?.toString() ?? 'Unknown',
      windowsName: json['WindowsName']?.toString() ?? 'Unknown',
      windowsVersion: json['WindowsVersion']?.toString() ?? 'Unknown',
      manufacturer: json['Manufacturer']?.toString() ?? 'Unknown',
      model: json['Model']?.toString() ?? 'Unknown',
      systemDirectory: json['SystemDirectory']?.toString() ?? 'Unknown',
      osArchitecture: json['OSArchitecture']?.toString() ?? 'Unknown',
    );
  }
}

class SystemInfoService {
  Future<SystemInfo> getSystemInfo() async {
    const script = '''
\$ErrorActionPreference = 'Stop'
\$computer = Get-CimInstance Win32_ComputerSystem
\$os = Get-CimInstance Win32_OperatingSystem
[PSCustomObject]@{
  DeviceName = \$computer.Name
  WindowsName = \$os.Caption
  WindowsVersion = \$os.Version
  Manufacturer = \$computer.Manufacturer
  Model = \$computer.Model
  SystemDirectory = \$os.SystemDirectory
  OSArchitecture = \$os.OSArchitecture
} | ConvertTo-Json -Compress
''';

    final result = await Process.run('powershell.exe', <String>[
      '-NoProfile',
      '-ExecutionPolicy',
      'Bypass',
      '-Command',
      script,
    ]);

    if (result.exitCode != 0) {
      final error = result.stderr.toString().trim();

      throw Exception(
        error.isEmpty ? 'Unable to read system information.' : error,
      );
    }

    final output = result.stdout.toString().trim();
    if (output.isEmpty) {
      throw Exception('Windows returned no system information.');
    }

    return SystemInfo.fromJson(jsonDecode(output) as Map<String, dynamic>);
  }
}
