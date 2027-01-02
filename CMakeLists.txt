cmake_minimum_required(VERSION 3.21)

project(fdb-manager VERSION 0.2.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(Qt6 REQUIRED COMPONENTS Core Gui Quick QuickControls2 Svg)
find_package(Boost REQUIRED)

qt_standard_project_setup(REQUIRES 6.5)
if(COMMAND qt_policy)
    qt_policy(SET QTP0004 NEW)
endif()

set(FDB_DIR "${CMAKE_CURRENT_SOURCE_DIR}/third_party/fdb")
set(FDB_TUPLE_DIR "${CMAKE_CURRENT_SOURCE_DIR}/third_party/fdb_tuple")

qt_add_executable(fdb-manager
    src/main.cpp
    src/KvBackend.h
    src/FdbClient.h
    src/FdbClient.cpp
    src/KeyValueModel.h
    src/KeyValueModel.cpp
    "${FDB_TUPLE_DIR}/src/FdbTuple.cpp"
)

option(FDB_MANAGER_USE_ROCKSDB "Enable optional RocksDB backend" OFF)
if(FDB_MANAGER_USE_ROCKSDB)
    find_package(RocksDB QUIET)
    if(RocksDB_FOUND)
        target_sources(fdb-manager PRIVATE src/RocksDbBackend.h src/RocksDbBackend.cpp)
        target_link_libraries(fdb-manager PRIVATE RocksDB::rocksdb)
        target_compile_definitions(fdb-manager PRIVATE FDB_MANAGER_HAS_ROCKSDB=1)
    else()
        find_library(ROCKSDB_LIB NAMES rocksdb REQUIRED)
        target_sources(fdb-manager PRIVATE src/RocksDbBackend.h src/RocksDbBackend.cpp)
        target_link_libraries(fdb-manager PRIVATE "${ROCKSDB_LIB}")
        target_compile_definitions(fdb-manager PRIVATE FDB_MANAGER_HAS_ROCKSDB=1)
    endif()
endif()

set_source_files_properties(qml/Theme.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)

qt_add_qml_module(fdb-manager
    URI FdbManager
    VERSION 1.0
    RESOURCES
        qml/icons/moon.svg
        qml/icons/sun.svg
        qml/icons/foundationdb.svg
    QML_FILES
        qml/Main.qml
        qml/AppButton.qml
        qml/AppTextField.qml
        qml/AppToggle.qml
        qml/AppSpinBox.qml
        qml/AppComboBox.qml
        qml/StatusBadge.qml
        qml/MetricCard.qml
        qml/CardShadow.qml
        qml/Background.qml
        qml/Theme.qml
        qml/Icon.qml
)

target_include_directories(fdb-manager PRIVATE
    "${CMAKE_CURRENT_SOURCE_DIR}/src"
    "${FDB_DIR}"
    "${FDB_TUPLE_DIR}/include"
)

target_compile_definitions(fdb-manager PRIVATE
    APP_VERSION="${PROJECT_VERSION}"
)

option(FDB_MANAGER_USE_CONAN_FDB "Link against FoundationDBClient Conan package if available" OFF)
if(FDB_MANAGER_USE_CONAN_FDB)
    find_package(FoundationDBClient REQUIRED)
    target_link_libraries(fdb-manager PRIVATE
        Qt6::Core
        Qt6::Gui
        Qt6::Quick
        Qt6::QuickControls2
        Qt6::Svg
        Boost::headers
        FoundationDB::fdb_c
    )
    set_target_properties(fdb-manager PROPERTIES
        BUILD_RPATH "$ORIGIN/../lib:$ORIGIN/fdblib"
        INSTALL_RPATH "$ORIGIN/../lib:$ORIGIN/fdblib"
    )
else()
    find_library(FDB_C_LIBRARY NAMES fdb_c
        HINTS "${CMAKE_CURRENT_BINARY_DIR}/fdblib" /usr/local/lib /usr/lib /usr/lib64
        REQUIRED
    )
    target_link_libraries(fdb-manager PRIVATE
        Qt6::Core
        Qt6::Gui
        Qt6::Quick
        Qt6::QuickControls2
        Boost::headers
        "${FDB_C_LIBRARY}"
    )
    set_target_properties(fdb-manager PROPERTIES
        BUILD_RPATH "$ORIGIN/../lib:$ORIGIN/fdblib"
        INSTALL_RPATH "$ORIGIN/../lib:$ORIGIN/fdblib"
    )
endif()

option(FDB_MANAGER_BUILD_TESTS "Build unit tests for FdbTuple and KeyValueModel" ON)
if(FDB_MANAGER_BUILD_TESTS)
    enable_testing()
    add_executable(fdb_manager_tests
        tests/test_core.cpp
        src/KeyValueModel.h
        src/KeyValueModel.cpp
        "${FDB_TUPLE_DIR}/src/FdbTuple.cpp"
    )
    target_include_directories(fdb_manager_tests PRIVATE
        "${CMAKE_CURRENT_SOURCE_DIR}/src"
        "${FDB_TUPLE_DIR}/include"
    )
    target_link_libraries(fdb_manager_tests PRIVATE
        Qt6::Core
        Boost::headers
    )
    add_test(NAME fdb_manager_tests COMMAND fdb_manager_tests)
endif()


if(WIN32 OR (UNIX AND NOT ANDROID AND NOT IOS))
include(GNUInstallDirs)
install(TARGETS fdb-manager
    BUNDLE DESTINATION .
    LIBRARY DESTINATION ${CMAKE_INSTALL_LIBDIR}
    RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR}
)

qt_generate_deploy_qml_app_script(
    TARGET fdb-manager
    OUTPUT_SCRIPT deploy_script
    NO_TRANSLATIONS
)
install(SCRIPT ${deploy_script})
else()
    message(STATUS "Skipping installation for unsupported platform: ${CMAKE_SYSTEM_NAME}")
endif()
