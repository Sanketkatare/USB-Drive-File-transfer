#include "flutter_window.h"

#include <shobjidl.h>
#include <shlobj.h>
#include <windows.h>
#include <winioctl.h>

#include <memory>
#include <optional>
#include <string>
#include <vector>

namespace {

std::string Utf8FromWide(const std::wstring& text) {
  if (text.empty()) {
    return "";
  }

  int size = WideCharToMultiByte(CP_UTF8, 0, text.c_str(),
                                 static_cast<int>(text.size()), nullptr, 0,
                                 nullptr, nullptr);
  std::string result(size, 0);
  WideCharToMultiByte(CP_UTF8, 0, text.c_str(), static_cast<int>(text.size()),
                      result.data(), size, nullptr, nullptr);
  return result;
}

std::string DriveTypeName(UINT drive_type) {
  switch (drive_type) {
    case DRIVE_REMOVABLE:
      return "Removable";
    case DRIVE_FIXED:
      return "Fixed";
    case DRIVE_REMOTE:
      return "Network";
    case DRIVE_CDROM:
      return "Optical";
    case DRIVE_RAMDISK:
      return "RAM Disk";
    default:
      return "Unknown";
  }
}

std::string DriveTypeLabel(UINT drive_type) {
  switch (drive_type) {
    case DRIVE_REMOVABLE:
      return "USB removable storage";
    case DRIVE_FIXED:
      return "USB external SSD / hard drive";
    case DRIVE_REMOTE:
      return "Network storage";
    case DRIVE_CDROM:
      return "CD / DVD drive";
    case DRIVE_RAMDISK:
      return "RAM disk";
    default:
      return "Unknown storage";
  }
}

uint64_t ToUint64(ULARGE_INTEGER value) {
  return static_cast<uint64_t>(value.QuadPart);
}

bool IsUsbStorageDrive(const wchar_t* drive) {
  std::wstring volume_path = L"\\\\.\\";
  volume_path.push_back(drive[0]);
  volume_path.push_back(L':');

  HANDLE volume = CreateFileW(volume_path.c_str(), 0,
                              FILE_SHARE_READ | FILE_SHARE_WRITE, nullptr,
                              OPEN_EXISTING, 0, nullptr);
  if (volume == INVALID_HANDLE_VALUE) {
    return false;
  }

  STORAGE_PROPERTY_QUERY query = {};
  query.PropertyId = StorageDeviceProperty;
  query.QueryType = PropertyStandardQuery;

  BYTE buffer[1024] = {};
  DWORD bytes_returned = 0;
  BOOL success = DeviceIoControl(volume, IOCTL_STORAGE_QUERY_PROPERTY, &query,
                                 sizeof(query), buffer, sizeof(buffer),
                                 &bytes_returned, nullptr);
  CloseHandle(volume);

  if (!success) {
    return false;
  }

  STORAGE_DEVICE_DESCRIPTOR* descriptor =
      reinterpret_cast<STORAGE_DEVICE_DESCRIPTOR*>(buffer);
  return descriptor->BusType == BusTypeUsb;
}

std::vector<flutter::EncodableValue> GetStorageDevices() {
  std::vector<flutter::EncodableValue> devices;
  wchar_t buffer[256];
  DWORD length = GetLogicalDriveStringsW(256, buffer);

  if (length == 0 || length > 256) {
    return devices;
  }

  wchar_t* drive = buffer;
  while (*drive != L'\0') {
    UINT drive_type = GetDriveTypeW(drive);

    if (drive_type != DRIVE_NO_ROOT_DIR && drive_type != DRIVE_UNKNOWN &&
        IsUsbStorageDrive(drive)) {
      flutter::EncodableMap device;
      device[flutter::EncodableValue("path")] =
          flutter::EncodableValue(Utf8FromWide(drive));
      device[flutter::EncodableValue("type")] =
          flutter::EncodableValue(DriveTypeName(drive_type));
      device[flutter::EncodableValue("label")] =
          flutter::EncodableValue(DriveTypeLabel(drive_type));

      wchar_t volume_name[MAX_PATH + 1] = {};
      wchar_t file_system[MAX_PATH + 1] = {};
      if (GetVolumeInformationW(drive, volume_name, MAX_PATH, nullptr, nullptr,
                                nullptr, file_system, MAX_PATH)) {
        device[flutter::EncodableValue("volumeName")] =
            flutter::EncodableValue(Utf8FromWide(volume_name));
        device[flutter::EncodableValue("fileSystem")] =
            flutter::EncodableValue(Utf8FromWide(file_system));
      } else {
        device[flutter::EncodableValue("volumeName")] =
            flutter::EncodableValue("");
        device[flutter::EncodableValue("fileSystem")] =
            flutter::EncodableValue("");
      }

      ULARGE_INTEGER free_bytes_available = {};
      ULARGE_INTEGER total_bytes = {};
      ULARGE_INTEGER total_free_bytes = {};
      if (GetDiskFreeSpaceExW(drive, &free_bytes_available, &total_bytes,
                              &total_free_bytes)) {
        device[flutter::EncodableValue("totalBytes")] =
            flutter::EncodableValue(static_cast<int64_t>(ToUint64(total_bytes)));
        device[flutter::EncodableValue("freeBytes")] = flutter::EncodableValue(
            static_cast<int64_t>(ToUint64(total_free_bytes)));
      } else {
        device[flutter::EncodableValue("totalBytes")] =
            flutter::EncodableValue(static_cast<int64_t>(0));
        device[flutter::EncodableValue("freeBytes")] =
            flutter::EncodableValue(static_cast<int64_t>(0));
      }

      devices.emplace_back(device);
    }
    drive += wcslen(drive) + 1;
  }

  return devices;
}

std::optional<std::string> PickFolder(HWND owner) {
  IFileDialog* dialog = nullptr;
  HRESULT result = CoCreateInstance(CLSID_FileOpenDialog, nullptr,
                                    CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&dialog));
  if (FAILED(result)) {
    return std::nullopt;
  }

  DWORD options = 0;
  dialog->GetOptions(&options);
  dialog->SetOptions(options | FOS_PICKFOLDERS | FOS_FORCEFILESYSTEM);
  dialog->SetTitle(L"Select Backup Folder");

  result = dialog->Show(owner);
  if (FAILED(result)) {
    dialog->Release();
    return std::nullopt;
  }

  IShellItem* item = nullptr;
  result = dialog->GetResult(&item);
  if (FAILED(result)) {
    dialog->Release();
    return std::nullopt;
  }

  PWSTR path = nullptr;
  result = item->GetDisplayName(SIGDN_FILESYSPATH, &path);
  if (FAILED(result)) {
    item->Release();
    dialog->Release();
    return std::nullopt;
  }

  std::string folder = Utf8FromWide(path);
  CoTaskMemFree(path);
  item->Release();
  dialog->Release();
  return folder;
}

std::vector<flutter::EncodableValue> PickFiles(HWND owner,
                                               const std::string& initial) {
  std::vector<flutter::EncodableValue> files;
  IFileOpenDialog* dialog = nullptr;
  HRESULT result = CoCreateInstance(CLSID_FileOpenDialog, nullptr,
                                    CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&dialog));
  if (FAILED(result)) {
    return files;
  }

  DWORD options = 0;
  dialog->GetOptions(&options);
  dialog->SetOptions(options | FOS_ALLOWMULTISELECT | FOS_FORCEFILESYSTEM);
  dialog->SetTitle(L"Select Files To Erase");

  if (!initial.empty()) {
    int wide_size = MultiByteToWideChar(CP_UTF8, 0, initial.c_str(), -1, nullptr,
                                        0);
    std::wstring wide_initial(wide_size, 0);
    MultiByteToWideChar(CP_UTF8, 0, initial.c_str(), -1, wide_initial.data(),
                        wide_size);

    IShellItem* folder = nullptr;
    if (SUCCEEDED(SHCreateItemFromParsingName(wide_initial.c_str(), nullptr,
                                             IID_PPV_ARGS(&folder)))) {
      dialog->SetFolder(folder);
      folder->Release();
    }
  }

  result = dialog->Show(owner);
  if (FAILED(result)) {
    dialog->Release();
    return files;
  }

  IShellItemArray* results = nullptr;
  result = dialog->GetResults(&results);
  if (FAILED(result)) {
    dialog->Release();
    return files;
  }

  DWORD count = 0;
  results->GetCount(&count);
  for (DWORD index = 0; index < count; index++) {
    IShellItem* item = nullptr;
    if (SUCCEEDED(results->GetItemAt(index, &item))) {
      PWSTR path = nullptr;
      if (SUCCEEDED(item->GetDisplayName(SIGDN_FILESYSPATH, &path))) {
        files.emplace_back(Utf8FromWide(path));
        CoTaskMemFree(path);
      }
      item->Release();
    }
  }

  results->Release();
  dialog->Release();
  return files;
}

}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);

  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }

  windows_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      flutter_controller_->engine()->messenger(), "usb_backup_tool/windows",
      &flutter::StandardMethodCodec::GetInstance());

  windows_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        if (call.method_name() == "getStorageDevices") {
          result->Success(flutter::EncodableValue(GetStorageDevices()));
          return;
        }

        if (call.method_name() == "pickFolder") {
          std::optional<std::string> folder = PickFolder(GetHandle());
          if (folder.has_value()) {
            result->Success(flutter::EncodableValue(folder.value()));
          } else {
            result->Success();
          }
          return;
        }

        if (call.method_name() == "pickFiles") {
          std::string initial;
          const auto* arguments =
              std::get_if<flutter::EncodableMap>(call.arguments());
          if (arguments) {
            auto iterator =
                arguments->find(flutter::EncodableValue("initialFolder"));
            if (iterator != arguments->end()) {
              if (const auto* value =
                      std::get_if<std::string>(&iterator->second)) {
                initial = *value;
              }
            }
          }

          result->Success(flutter::EncodableValue(PickFiles(GetHandle(), initial)));
          return;
        }

        result->NotImplemented();
      });

  SetChildContent(flutter_controller_->view()->GetNativeWindow());
  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  if (flutter_controller_) {
    windows_channel_ = nullptr;
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                                      WPARAM const wparam,
                                      LPARAM const lparam) noexcept {
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
