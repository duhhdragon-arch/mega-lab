#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include <algorithm>

#include "flutter_window.h"
#include "utils.h"

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  // Centralizada na área útil do monitor principal (sem a barra de tarefas).
  // Create() multiplica posição e tamanho pela escala da tela.
  Win32Window::Size size(1360, 800);
  Win32Window::Point origin(10, 10);
  RECT area;
  if (::SystemParametersInfo(SPI_GETWORKAREA, 0, &area, 0)) {
    const double escala = ::GetDpiForSystem() / 96.0;
    const int largura = static_cast<int>((area.right - area.left) / escala);
    const int altura = static_cast<int>((area.bottom - area.top) / escala);
    size = Win32Window::Size(std::min(1360, largura), std::min(800, altura));
    origin = Win32Window::Point((largura - static_cast<int>(size.width)) / 2,
                                (altura - static_cast<int>(size.height)) / 2);
  }
  if (!window.Create(L"Mega Lab", origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}
