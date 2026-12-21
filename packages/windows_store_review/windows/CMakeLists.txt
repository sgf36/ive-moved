cmake_minimum_required(VERSION 3.14)

set(PROJECT_NAME "windows_store_review")
project(${PROJECT_NAME} LANGUAGES CXX)

cmake_policy(VERSION 3.14...3.25)

set(PLUGIN_NAME "windows_store_review_plugin")

# C++/WinRT coroutines need C++20.
set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

list(APPEND PLUGIN_SOURCES
  "windows_store_review_plugin.cpp"
  "windows_store_review_plugin.h"
)

add_library(${PLUGIN_NAME} SHARED
  "include/windows_store_review/windows_store_review_plugin_c_api.h"
  "windows_store_review_plugin_c_api.cpp"
  ${PLUGIN_SOURCES}
)

apply_standard_settings(${PLUGIN_NAME})
target_compile_features(${PLUGIN_NAME} PUBLIC cxx_std_20)
set_target_properties(${PLUGIN_NAME} PROPERTIES
  CXX_VISIBILITY_PRESET hidden)
target_compile_definitions(${PLUGIN_NAME} PRIVATE FLUTTER_PLUGIN_IMPL)
# C++/WinRT throws; the runner default of _HAS_EXCEPTIONS=0 would break it.
target_compile_definitions(${PLUGIN_NAME} PRIVATE "_HAS_EXCEPTIONS=1")
target_compile_options(${PLUGIN_NAME} PRIVATE /EHsc)

target_include_directories(${PLUGIN_NAME} INTERFACE
  "${CMAKE_CURRENT_SOURCE_DIR}/include")
target_link_libraries(${PLUGIN_NAME} PRIVATE flutter flutter_wrapper_plugin)
target_link_libraries(${PLUGIN_NAME} PRIVATE "WindowsApp.lib")

set(windows_store_review_bundled_libraries
  ""
  PARENT_SCOPE
)
