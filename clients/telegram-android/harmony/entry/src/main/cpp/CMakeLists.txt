cmake_minimum_required(VERSION 3.5.0)
project(telegram_native)

set(NATIVERENDER_ROOT_PATH ${CMAKE_CURRENT_SOURCE_DIR})

add_library(telegram_native SHARED
    telegram_native_bridge.cpp
)

target_include_directories(telegram_native PRIVATE
    ${NATIVERENDER_ROOT_PATH}
)

target_link_libraries(telegram_native PUBLIC libace_napi.z.so)

add_library(entry SHARED
    petrelgram_entry_bridge.cpp
)

target_include_directories(entry PRIVATE
    ${NATIVERENDER_ROOT_PATH}
)

target_link_libraries(entry PUBLIC libace_napi.z.so)
