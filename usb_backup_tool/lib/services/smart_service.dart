import 'dart:convert';
import 'dart:io';

class SmartInfo {
  const SmartInfo({
    required this.driveLetter,
    required this.friendlyName,
    required this.healthStatus,
    required this.operationalStatus,
    required this.busType,
    required this.temperatureCelsius,
    required this.powerOnHours,
    required this.totalDataWrittenBytes,
    required this.badBlocks,
    required this.readErrorRate,
    required this.powerCycleCount,
    required this.remainingLifePercent,
    required this.wear,
    required this.readErrorsTotal,
    required this.writeErrorsTotal,
  });

  final String driveLetter;
  final String friendlyName;
  final String healthStatus;
  final String operationalStatus;
  final String busType;
  final int? temperatureCelsius;
  final int? powerOnHours;
  final int? totalDataWrittenBytes;
  final int? badBlocks;
  final double? readErrorRate;
  final int? powerCycleCount;
  final int? remainingLifePercent;
  final int? wear;
  final int? readErrorsTotal;
  final int? writeErrorsTotal;

  factory SmartInfo.fromJson(Map<String, dynamic> json) {
    return SmartInfo(
      driveLetter: json['DriveLetter']?.toString() ?? '',
      friendlyName: json['FriendlyName']?.toString() ?? 'Unknown drive',
      healthStatus: json['HealthStatus']?.toString() ?? 'Unknown',
      operationalStatus: json['OperationalStatus']?.toString() ?? 'Unknown',
      busType: json['BusType']?.toString() ?? 'Unknown',
      temperatureCelsius: _toInt(json['Temperature']),
      powerOnHours: _toInt(json['PowerOnHours']),
      totalDataWrittenBytes: _toInt(json['TotalDataWrittenBytes']),
      badBlocks: _toInt(json['BadBlocks']),
      readErrorRate: _toDouble(json['ReadErrorRate']),
      powerCycleCount: _toInt(json['PowerCycleCount']),
      remainingLifePercent: _toInt(json['RemainingLifePercent']),
      wear: _toInt(json['Wear']),
      readErrorsTotal: _toInt(json['ReadErrorsTotal']),
      writeErrorsTotal: _toInt(json['WriteErrorsTotal']),
    );
  }

  static int? _toInt(dynamic value) {
    if (value == null) {
      return null;
    }
    if (value is int) {
      return value;
    }
    return int.tryParse(value.toString());
  }

  static double? _toDouble(dynamic value) {
    if (value == null) {
      return null;
    }
    if (value is double) {
      return value;
    }
    if (value is int) {
      return value.toDouble();
    }
    return double.tryParse(value.toString());
  }
}

class SmartService {
  Future<SmartInfo> getSmartInfo(String drivePath) async {
    if (drivePath.isEmpty) {
      throw Exception('No USB drive selected.');
    }

    final driveLetter = drivePath[0].toUpperCase();
    final script = '''
\$ErrorActionPreference = 'Stop'
function Get-Value(\$object, [string[]]\$names) {
  if (\$object -eq \$null) { return \$null }
  foreach (\$name in \$names) {
    \$property = \$object.PSObject.Properties[\$name]
    if (\$property -ne \$null -and \$property.Value -ne \$null) {
      return \$property.Value
    }
  }
  return \$null
}
\$letter = '$driveLetter'
\$partition = Get-Partition -DriveLetter \$letter
\$disk = \$partition | Get-Disk
\$physical = Get-PhysicalDisk | Where-Object { \$_.DeviceId -eq \$disk.Number } | Select-Object -First 1
\$reliability = \$null
if (\$physical -ne \$null) {
  \$reliability = Get-StorageReliabilityCounter -PhysicalDisk \$physical -ErrorAction SilentlyContinue
}
\$wear = Get-Value \$reliability @('Wear')
\$remainingLife = Get-Value \$reliability @('RemainingLife', 'PercentLifeRemaining', 'LifeRemaining')
if (\$remainingLife -eq \$null -and \$wear -ne \$null) {
  \$remainingLife = 100 - [int]\$wear
}
\$powerOnHours = Get-Value \$reliability @('PowerOnHours')
\$readErrors = Get-Value \$reliability @('ReadErrorsTotal')
\$readErrorRate = \$null
if (\$readErrors -ne \$null -and \$powerOnHours -ne \$null -and [int64]\$powerOnHours -gt 0) {
  \$readErrorRate = [double]\$readErrors / [double]\$powerOnHours
}
[PSCustomObject]@{
  DriveLetter = \$letter
  FriendlyName = if (\$physical -ne \$null) { \$physical.FriendlyName } else { \$disk.FriendlyName }
  HealthStatus = if (\$physical -ne \$null) { \$physical.HealthStatus.ToString() } else { \$disk.HealthStatus.ToString() }
  OperationalStatus = if (\$physical -ne \$null) { (\$physical.OperationalStatus -join ', ') } else { (\$disk.OperationalStatus -join ', ') }
  BusType = \$disk.BusType.ToString()
  Temperature = Get-Value \$reliability @('Temperature')
  PowerOnHours = \$powerOnHours
  TotalDataWrittenBytes = Get-Value \$reliability @('TotalBytesWritten', 'BytesWritten', 'WriteBytes', 'HostBytesWritten', 'NandBytesWritten')
  BadBlocks = Get-Value \$reliability @('BadBlockCount', 'BadBlocks', 'ReallocatedSectorsCount', 'ReallocatedSectorCount', 'MediaErrors')
  ReadErrorRate = \$readErrorRate
  PowerCycleCount = Get-Value \$reliability @('PowerCycleCount', 'StartStopCycleCount')
  RemainingLifePercent = \$remainingLife
  Wear = \$wear
  ReadErrorsTotal = \$readErrors
  WriteErrorsTotal = Get-Value \$reliability @('WriteErrorsTotal')
} | ConvertTo-Json -Compress
''';

    final result = await Process.run(
      'powershell.exe',
      <String>[
        '-NoProfile',
        '-ExecutionPolicy',
        'Bypass',
        '-Command',
        script,
      ],
    );

    if (result.exitCode != 0) {
      final error = result.stderr.toString().trim();
      throw Exception(error.isEmpty ? 'Unable to read SMART information.' : error);
    }

    final output = result.stdout.toString().trim();
    if (output.isEmpty) {
      throw Exception('Windows returned no SMART information.');
    }

    return SmartInfo.fromJson(jsonDecode(output) as Map<String, dynamic>);
  }
}
