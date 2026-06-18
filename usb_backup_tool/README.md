# USB Backup Tool

A very small Flutter Windows desktop application that detects real Windows storage drives and copies their files to a folder selected by the user.

## Run

```powershell
cd C:\Users\katar\Documents\flutter\usb_backup_tool
& 'C:\Program Files\flutter\bin\flutter.bat' config --enable-windows-desktop
& 'C:\Program Files\flutter\bin\flutter.bat' pub get
& 'C:\Program Files\flutter\bin\flutter.bat' run -d windows
```

## Build

```powershell
cd C:\Users\katar\Documents\flutter\usb_backup_tool
& 'C:\Program Files\flutter\bin\flutter.bat' build windows
```

The app is Windows-only. It uses native Windows APIs from the Flutter Windows runner to list mounted storage drives and show the folder picker.

The backup logic uses SHA256, MD5, file size, and modified time to skip duplicate content. After copying a file, it compares the original and copied file hashes before counting the file as verified.

If Flutter waits forever after an interrupted command, close Flutter/Dart processes from Task Manager, then delete these two stale lock files as Administrator if they exist:

```text
C:\Program Files\flutter\bin\cache\lockfile
C:\Program Files\flutter\bin\cache\flutter.bat.lock
```
