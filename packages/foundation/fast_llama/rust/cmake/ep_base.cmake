# Keep ExternalProject_Add (ggml-vulkan's vulkan-shaders-gen) under Windows MAX_PATH (260).
if (WIN32)
    string(MD5 _fl_ep_hash "${CMAKE_BINARY_DIR}")
    string(SUBSTRING "${_fl_ep_hash}" 0 8 _fl_ep_hash)
    file(TO_CMAKE_PATH "$ENV{TEMP}/fl-${_fl_ep_hash}" _fl_ep_base)
    set_property(DIRECTORY PROPERTY EP_BASE "${_fl_ep_base}")
endif()
