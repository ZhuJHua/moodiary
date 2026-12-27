cmake_minimum_required(VERSION 3.14)

set(PROJECT_NAME "moodiary_native")
project(${PROJECT_NAME} LANGUAGES CXX)

cmake_policy(VERSION 3.14...3.25)

set(PLUGIN_NAME "moodiary_native_plugin")

add_library(${PLUGIN_NAME} SHARED
  "include/moodiary_native/moodiary_native_plugin_c_api.h"
  "include/moodiary_native/reminder_tap.h"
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

target_link_libraries(${PLUGIN_NAME} PRIVATE
  flutter
  flutter_wrapper_plugin
  windowsapp
  windowscodecs
  ole32
  shell32
)

set(moodiary_native_bundled_libraries "" PARENT_SCOPE)
