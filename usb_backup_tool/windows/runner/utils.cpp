#include "utils.h"

#include <flutter_windows.h>
#include <io.h>
#include <shellapi.h>
#include <stdio.h>
#include <windows.h>

#include <iostream>

#include "win32_window.h"

void CreateAndAttachConsole() {
  if (::AllocConsole()) {
    FILE* unused;
    freopen_s(&unused, "CONOUT$", "w", stdout);
    freopen_s(&unused, "CONOUT$", "w", stderr);
    std::ios::sync_with_stdio();
    FlutterDesktopResyncOutputStreams();
  }
}

std::vector<std::string> GetCommandLineArguments() {
  int argc;
  wchar_t** argv = ::CommandLineToArgvW(::GetCommandLineW(), &argc);
  if (argv == nullptr) {
    return std::vector<std::string>();
  }

  std::vector<std::string> command_line_arguments;

  for (int index = 1; index < argc; index++) {
    int target_length = ::WideCharToMultiByte(CP_UTF8, 0, argv[index], -1,
                                              nullptr, 0, nullptr, nullptr);
    std::string argument(target_length, 0);
    ::WideCharToMultiByte(CP_UTF8, 0, argv[index], -1, argument.data(),
                          target_length, nullptr, nullptr);
    command_line_arguments.push_back(argument);
  }

  ::LocalFree(argv);
  return command_line_arguments;
}

int Scale(int source, double scale_factor) {
  return static_cast<int>(source * scale_factor);
}

Win32Window* GetThisFromHandle(HWND const window) noexcept {
  return reinterpret_cast<Win32Window*>(
      GetWindowLongPtr(window, GWLP_USERDATA));
}
