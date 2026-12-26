# The Flutter tooling requires that developers have a version of Visual Studio
# installed that includes CMake 3.14 or later. You should not increase this
# version, as doing so will cause the plugin to fail to compile for some
# customers of the plugin.
cmake_minimum_required(VERSION 3.14)

# Project-level configuration.
set(PROJECT_NAME "moodiary_native")
project(${PROJECT_NAME} LANGUAGES CXX)

# Explicitly opt in to modern CMake behaviors to avoid warnings with recent
# versions of CMake.
cmake_policy(VERSION 3.14...3.25)

# This value is used when generating builds using this plugin, so it must
# not be changed.
set(PLUGIN_NAME "moodiary_native_plugin")

# Locate the Windows SDK built-in C++/WinRT headers (no NuGet required).
set(_MOODIARY_CPPWINRT_DIR "")
set(_MOODIARY_SDK_VER "")
if(CMAKE_VS_WINDOWS_TARGET_PLATFORM_VERSION)
  set(_MOODIARY_SDK_VER "${CMAKE_VS_WINDOWS_TARGET_PLATFORM_VERSION}")
elseif(DEFINED ENV{WindowsSDKVersion})
  string(REGEX REPLACE "[/\\\\]+$" "" _MOODIARY_SDK_VER "$ENV{WindowsSDKVersion}")
endif()

set(_MOODIARY_SDK_ROOTS "")
if(DEFINED ENV{WindowsSdkDir})
  string(REGEX REPLACE "[/\\\\]+$" "" _MOODIARY_ENV_SDK_ROOT "$ENV{WindowsSdkDir}")
  list(APPEND _MOODIARY_SDK_ROOTS "${_MOODIARY_ENV_SDK_ROOT}")
endif()
get_filename_component(_MOODIARY_REG_KITS_ROOT
  "[HKEY_LOCAL_MACHINE\\SOFTWARE\\Microsoft\\Windows Kits\\Installed Roots;KitsRoot10]"
  ABSOLUTE)
if(IS_DIRECTORY "${_MOODIARY_REG_KITS_ROOT}")
  list(APPEND _MOODIARY_SDK_ROOTS "${_MOODIARY_REG_KITS_ROOT}")
endif()
if(DEFINED ENV{ProgramFiles\(x86\)})
  list(APPEND _MOODIARY_SDK_ROOTS "$ENV{ProgramFiles\(x86\)}/Windows Kits/10")
endif()
list(APPEND _MOODIARY_SDK_ROOTS "C:/Program Files (x86)/Windows Kits/10")
list(REMOVE_DUPLICATES _MOODIARY_SDK_ROOTS)

if(_MOODIARY_SDK_VER)
  foreach(_root IN LISTS _MOODIARY_SDK_ROOTS)
    if(EXISTS "${_root}/Include/${_MOODIARY_SDK_VER}/cppwinrt/winrt/base.h")
      set(_MOODIARY_CPPWINRT_DIR "${_root}/Include/${_MOODIARY_SDK_VER}/cppwinrt")
      break()
    endif()
  endforeach()
endif()

if(NOT _MOODIARY_CPPWINRT_DIR)
  foreach(_root IN LISTS _MOODIARY_SDK_ROOTS)
    file(GLOB _sdk_candidates LIST_DIRECTORIES TRUE "${_root}/Include/10.*")
    if(_sdk_candidates)
      list(SORT _sdk_candidates)
      list(REVERSE _sdk_candidates)
      foreach(_cand IN LISTS _sdk_candidates)
        if(EXISTS "${_cand}/cppwinrt/winrt/base.h")
          set(_MOODIARY_CPPWINRT_DIR "${_cand}/cppwinrt")
          break()
        endif()
      endforeach()
    endif()
    if(_MOODIARY_CPPWINRT_DIR)
      break()
    endif()
  endforeach()
endif()

if(NOT _MOODIARY_CPPWINRT_DIR)
  message(FATAL_ERROR
    "Windows SDK C++/WinRT headers (cppwinrt/winrt/base.h) not found.")
endif()

list(APPEND PLUGIN_SOURCES
  "file_staging.g.cpp"
  "file_staging.g.h"
  "file_staging_win.cpp"
  "file_staging_win.h"
  "html_clipboard.g.cpp"
  "html_clipboard.g.h"
  "html_clipboard_win.cpp"
  "html_clipboard_win.h"
  "image_transfer.g.cpp"
  "image_transfer.g.h"
  "image_transfer_win.cpp"
  "image_transfer_win.h"
  "location.g.cpp"
  "location.g.h"
  "location_win.cpp"
  "location_win.h"
  "moodiary_native_plugin.cpp"
  "moodiary_native_plugin.h"
  "notification_permission.g.cpp"
  "notification_permission.g.h"
  "notification_permission_win.cpp"
  "notification_permission_win.h"
  "reminder_notifications.g.cpp"
  "reminder_notifications.g.h"
  "reminder_notifications_win.cpp"
  "reminder_notifications_win.h"
  "win_utils.cpp"
  "win_utils.h"
)

add_library(${PLUGIN_NAME} SHARED
  "include/moodiary_native/moodiary_native_plugin_c_api.h"
  "moodiary_native_plugin_c_api.cpp"
  ${PLUGIN_SOURCES}
)

apply_standard_settings(${PLUGIN_NAME})

# C++/WinRT and Pigeon generated sources require C++ exceptions enabled.
get_target_property(_MOODIARY_COMPILE_DEFS ${PLUGIN_NAME} COMPILE_DEFINITIONS)
if(_MOODIARY_COMPILE_DEFS)
  list(REMOVE_ITEM _MOODIARY_COMPILE_DEFS "_HAS_EXCEPTIONS=0")
  set_target_properties(${PLUGIN_NAME} PROPERTIES
    COMPILE_DEFINITIONS "${_MOODIARY_COMPILE_DEFS}")
endif()

set_target_properties(${PLUGIN_NAME} PROPERTIES
  CXX_VISIBILITY_PRESET hidden)
# Use C++20 so Windows SDK C++/WinRT headers use standard <coroutine> instead
# of the deprecated <experimental/coroutine> removed in newer MSVC toolsets.
target_compile_features(${PLUGIN_NAME} PRIVATE cxx_std_20)
target_compile_definitions(${PLUGIN_NAME} PRIVATE
  FLUTTER_PLUGIN_IMPL
  NOMINMAX
  WIN32_LEAN_AND_MEAN
)
target_compile_options(${PLUGIN_NAME} PRIVATE /bigobj)

target_include_directories(${PLUGIN_NAME} INTERFACE
  "${CMAKE_CURRENT_SOURCE_DIR}/include")
target_include_directories(${PLUGIN_NAME} SYSTEM PRIVATE
  "${_MOODIARY_CPPWINRT_DIR}")

target_link_libraries(${PLUGIN_NAME} PRIVATE
  flutter
  flutter_wrapper_plugin
  windowsapp
  windowscodecs
  ole32
  shell32
  shlwapi
  runtimeobject
  advapi32
)

set(moodiary_native_bundled_libraries
  ""
  PARENT_SCOPE
)
