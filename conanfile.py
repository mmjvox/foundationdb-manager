from conan import ConanFile
from conan.tools.cmake import CMake, CMakeDeps, CMakeToolchain, cmake_layout
from conan.tools.files import copy
import os


class FdbManagerConan(ConanFile):
    name = "fdb-manager"
    version = "0.1.0"
    license = "MIT"
    description = "Lightweight Qt 6 / QML + C++20 GUI manager for FoundationDB"
    settings = "os", "compiler", "build_type", "arch"

    options = {
        "build_tests": [True, False],
        "qt_prefix": ["ANY", None],
        "use_conan_fdb": [True, False],
        "use_rocksdb": [True, False],
    }
    default_options = {
        "build_tests": True,
        "qt_prefix": None,
        "use_conan_fdb": True,
        "use_rocksdb": False,
    }

    exports_sources = (
        "CMakeLists.txt",
        "src/*",
        "qml/*",
        "tests/*",
        "third_party/*",
    )

    def requirements(self):
        # FdbTuple uses boost::multiprecision::cpp_int (header-only)
        self.requires("boost/1.83.0", headers=True, libs=False)
        # Qt 6 (Core, Gui, Quick, QuickControls2)
        if not self.options.qt_prefix:
            self.requires("qt/6.7.3")
        if self.options.use_conan_fdb:
            self.requires("foundationdb-client/7.4.8")
        # Otherwise falls back to third_party/fdb/libfdb_c.so
        if self.options.use_rocksdb:
            self.requires("rocksdb/9.7.3")

    def configure(self):
        if not self.options.qt_prefix:
            self.options["qt"].shared = True
            self.options["qt"].qtdeclarative = True
            self.options["qt"].qtquickcontrols2 = True

    def layout(self):
        cmake_layout(self)

    def generate(self):
        deps = CMakeDeps(self)
        deps.generate()

        tc = CMakeToolchain(self)
        tc.generator = "Ninja"
        tc.variables["FDB_MANAGER_BUILD_TESTS"] = self.options.build_tests
        tc.variables["FDB_MANAGER_USE_CONAN_FDB"] = self.options.use_conan_fdb
        tc.variables["FDB_MANAGER_USE_ROCKSDB"] = self.options.use_rocksdb
        if self.options.qt_prefix:
            tc.cache_variables["CMAKE_PREFIX_PATH"] = str(self.options.qt_prefix)
            tc.variables["Qt6_DIR"] = os.path.join(str(self.options.qt_prefix), "lib", "cmake", "Qt6")
        tc.generate()

    def build(self):
        cmake = CMake(self)
        cmake.configure()
        cmake.build()

    def package(self):
        bin_dir = os.path.join(self.package_folder, "bin")
        copy(
            self,
            "fdb-manager",
            src=self.build_folder,
            dst=bin_dir,
            keep_path=False,
        )
        if self.options.use_conan_fdb and self.dependencies["foundationdb-client"].options.shared:
            fdb_dep = self.dependencies["foundationdb-client"]
            copy(
                self,
                "libfdb_c.so*",
                src=fdb_dep.cpp_info.libdirs[0],
                dst=os.path.join(bin_dir, "fdblib"),
                keep_path=False,
            )
