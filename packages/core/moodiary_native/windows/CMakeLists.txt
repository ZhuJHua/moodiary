cmake_minimum_required(VERSION 3.14)

set(PROJECT_NAME "moodiary_native")
project(${PROJECT_NAME} LANGUAGES CXX)

cmake_policy(VERSION 3.14...3.25)

set(PLUGIN_NAME "moodiary_native_plugin")

# Locate the Windows SDK built-in C++/WinRT headers (no NuGet required).
set(_sdk_ver "${CMAKE_VS_WINDOWS_TARGET_PLATFORM_VERSION}")
if(NOT _sdk_ver AND DEFINED ENV{WindowsSDKVersion})
  string(REGEX REPLACE "[/\\\\]+$" "" _sdk_ver "$ENV{WindowsSDKVersion}")
endif()

get_filename_component(_reg_kits_root
  "[HKEY_LOCAL_MACHINE\\SOFTWARE\\Microsoft\\Windows Kits\\Installed Roots;KitsRoot10]"
  ABSOLUTE)
set(_sdk_roots)
foreach(_candidate
    "$ENV{WindowsSdkDir}"
    "${_reg_kits_root}"
    "$ENV{ProgramFiles\(x86\)}/Windows Kits/10"
    "C:/Program Files (x86)/Windows Kits/10")
  string(REGEX REPLACE "[/\\\\]+$" "" _candidate "${_candidate}")
  if(_candidate AND IS_DIRECTORY "${_candidate}")
    list(APPEND _sdk_roots "${_candidate}")
  endif()
endforeach()
list(REMOVE_DUPLICATES _sdk_roots)

set(_cppwinrt_candidates)
if(_sdk_ver)
  foreach(_root IN LISTS _sdk_roots)
    list(APPEND _cppwinrt_candidates "${_root}/Include/${_sdk_ver}")
  endforeach()
endif()
foreach(_root IN LISTS _sdk_roots)
  file(GLOB _ver_dirs LIST_DIRECTORIES TRUE "${_root}/Include/10.*")
  if(_ver_dirs)
    list(SORT _ver_dirs)
    list(REVERSE _ver_dirs)
    list(APPEND _cppwinrt_candidates ${_ver_dirs})
  endif()
endforeach()

set(_cppwinrt_dir "")
foreach(_cand IN LISTS _cppwinrt_candidates)
  if(EXISTS "${_cand}/cppwinrt/winrt/base.h")
    set(_cppwinrt_dir "${_cand}/cppwinrt")
    break()
  endif()
endforeach()
if(NOT _cppwinrt_dir)
  message(FATAL_ERROR
    "Windows SDK C++/WinRT headers (cppwinrt/winrt/base.h) not found.")
endif()

add_library(${PLUGIN_NAME} SHARED
  "include/moodiary_native/moodiary_native_plugin_c_api.h"
  "moodiary_native_plugin_c_api.cpp"
  "moodiary_native_plugin.cpp"
  "moodiary_native_plugin.h"
  "win_utils.cpp"
  "win_utils.h"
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
  "notification_permission.g.cpp"
  "notification_permission.g.h"
  "notification_permission_win.cpp"
  "notification_permission_win.h"
  "reminder_notifications.g.cpp"
  "reminder_notifications.g.h"
  "reminder_notifications_win.cpp"
  "reminder_notifications_win.h"
)

apply_standard_settings(${PLUGIN_NAME})

# C++/WinRT and Pigeon generated sources require C++ exceptions enabled.
get_target_property(_compile_defs ${PLUGIN_NAME} COMPILE_DEFINITIONS)
if(_compile_defs)
  list(REMOVE_ITEM _compile_defs "_HAS_EXCEPTIONS=0")
  set_target_properties(${PLUGIN_NAME} PROPERTIES
    COMPILE_DEFINITIONS "${_compile_defs}")
endif()

set_target_properties(${PLUGIN_NAME} PROPERTIES CXX_VISIBILITY_PRESET hidden)
# C++20 makes SDK C++/WinRT use standard <coroutine> instead of removed <experimental/coroutine>.
target_compile_features(${PLUGIN_NAME} PRIVATE cxx_std_20)
target_compile_definitions(${PLUGIN_NAME} PRIVATE
  FLUTTER_PLUGIN_IMPL
  NOMINMAX
  WIN32_LEAN_AND_MEAN
)
target_compile_options(${PLUGIN_NAME} PRIVATE /bigobj)

target_include_directories(${PLUGIN_NAME} INTERFACE
  "${CMAKE_CURRENT_SOURCE_DIR}/include")
target_include_directories(${PLUGIN_NAME} SYSTEM PRIVATE "${_cppwinrt_dir}")

target_link_libraries(${PLUGIN_NAME} PRIVATE
  flutter
  flutter_wrapper_plugin
  windowsapp
  windowscodecs
  ole32
  shell32
)

set(moodiary_native_bundled_libraries "" PARENT_SCOPE)
