# XEmacsPackageCPack.cmake - CPack configuration for per-package distribution
#
# Each elisp package becomes a separate .deb/.rpm via component-based packaging.

set(CPACK_PACKAGE_NAME "xemacs-packages")
set(CPACK_PACKAGE_VERSION "${PROJECT_VERSION}")
set(CPACK_PACKAGE_VENDOR "XEmacs Development Team")
set(CPACK_PACKAGE_CONTACT "xemacs@xemacs.org")
set(CPACK_PACKAGE_HOMEPAGE_URL "https://www.xemacs.org/")
set(CPACK_PACKAGE_DESCRIPTION_SUMMARY "XEmacs Elisp Packages")
if(EXISTS "${CMAKE_SOURCE_DIR}/COPYING")
  set(CPACK_RESOURCE_FILE_LICENSE "${CMAKE_SOURCE_DIR}/COPYING")
endif()

# Enable component-based packaging (one package per component)
set(CPACK_DEB_COMPONENT_INSTALL ON)
set(CPACK_RPM_COMPONENT_INSTALL ON)

# Source package settings
set(CPACK_SOURCE_GENERATOR "TGZ")
set(CPACK_SOURCE_IGNORE_FILES
  "/\\\\.git/"
  "/build/"
  "~$"
  "\\\\.elc$"
  "auto-autoloads\\\\.el$"
  "custom-load\\\\.el$"
  "custom-defines\\\\.el$"
)

# Platform-specific generators
if(CMAKE_SYSTEM_NAME MATCHES "Linux")
  set(CPACK_GENERATOR "TGZ")

  find_program(DPKG_EXECUTABLE dpkg)
  if(DPKG_EXECUTABLE)
    list(APPEND CPACK_GENERATOR "DEB")
    set(CPACK_DEBIAN_PACKAGE_SECTION "editors")
    set(CPACK_DEBIAN_PACKAGE_PRIORITY "optional")
    set(CPACK_DEBIAN_ENABLE_COMPONENT_DEPENDS ON)
  endif()

  find_program(RPMBUILD_EXECUTABLE rpmbuild)
  if(RPMBUILD_EXECUTABLE)
    list(APPEND CPACK_GENERATOR "RPM")
    set(CPACK_RPM_PACKAGE_LICENSE "GPLv2+")
    set(CPACK_RPM_PACKAGE_GROUP "Applications/Editors")
    set(CPACK_RPM_PACKAGE_URL "https://www.xemacs.org/")
  endif()
elseif(CMAKE_SYSTEM_NAME MATCHES "Darwin")
  set(CPACK_GENERATOR "TGZ")
elseif(CMAKE_SYSTEM_NAME MATCHES "Windows")
  set(CPACK_GENERATOR "ZIP")
endif()

# CPACK_COMPONENTS_ALL is built up by xemacs_register_cpack_component() calls
# include(CPack) is deferred to the end of the top-level CMakeLists.txt
