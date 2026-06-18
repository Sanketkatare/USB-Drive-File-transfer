#ifndef RUNNER_UTILS_H_
#define RUNNER_UTILS_H_

#include <windows.h>

#include <string>
#include <vector>

class Win32Window;

void CreateAndAttachConsole();
std::vector<std::string> GetCommandLineArguments();
int Scale(int source, double scale_factor);
Win32Window* GetThisFromHandle(HWND const window) noexcept;

#endif
