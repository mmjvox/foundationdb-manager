cmake_minimum_required(VERSION 3.21)

project(fdb-manager VERSION 0.1 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(Qt6 REQUIRED COMPONENTS Core Gui Quick QuickControls2)

qt_standard_project_setup(REQUIRES 6.5)
if(COMMAND qt_policy)
    qt_policy(SET QTP0004 NEW)
endif()

set(FDB_DIR "${CMAKE_CURRENT_SOURCE_DIR}/third_party/fdb")
set(FDB_TUPLE_DIR "${CMAKE_CURRENT_SOURCE_DIR}/third_party/fdb_tuple")

qt_add_executable(fdb-manager
    src/main.cpp
    src/FdbClient.h
    src/FdbClient.cpp
    src/KeyValueModel.h
    src/KeyValueModel.cpp
    "${FDB_TUPLE_DIR}/src/FdbTuple.cpp"
)

qt_add_qml_module(fdb-manager
    URI FdbManager
    VERSION 1.0
    QML_FILES
        qml/Main.qml
        qml/AppButton.qml
        qml/AppTextField.qml
        qml/AppToggle.qml
        qml/AppSpinBox.qml
        qml/AppComboBox.qml
        qml/StatusBadge.qml
        qml/MetricCard.qml
)

target_include_directories(fdb-manager PRIVATE
    "${CMAKE_CURRENT_SOURCE_DIR}/src"
    "${FDB_DIR}"
    "${FDB_TUPLE_DIR}/include"
)

target_link_libraries(fdb-manager PRIVATE
    Qt6::Core
    Qt6::Gui
    Qt6::Quick
    Qt6::QuickControls2
    "${FDB_DIR}/libfdb_c.so"
)

set_target_properties(fdb-manager PROPERTIES
    BUILD_RPATH "${FDB_DIR}"
    INSTALL_RPATH "${FDB_DIR}"
)
