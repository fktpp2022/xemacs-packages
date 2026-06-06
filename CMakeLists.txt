# XEmacs Elisp Packages - CMake Build System
#
# Usage:
#   cmake -B build
#   cmake --build build -j$(nproc)
#   ctest --test-dir build
#   cd build && cpack -G DEB
#
# This builds all configured XEmacs elisp packages, generating:
# - auto-autoloads.el (autoload cookies)
# - custom-load.el (customization group mappings)
# - custom-defines.el (custom variable definitions)
# - .elc byte-compiled files
# - Native OS packages (.deb/.rpm) via CPack

cmake_minimum_required(VERSION 3.16)
project(XEmacsPackages VERSION 1.0 LANGUAGES NONE)

include(CTest)

list(APPEND CMAKE_MODULE_PATH "${CMAKE_CURRENT_SOURCE_DIR}/cmake")

find_package(XEmacs REQUIRED)
include(XEmacsPackage)
include(XEmacsPackageCPack)

# Installation prefixes matching XEmacs runtime expectations:
#   ${prefix}/share/xemacs/xemacs-packages/
#   ${prefix}/share/xemacs/mule-packages/
set(XEMACS_PKG_INSTALL_PREFIX "share/xemacs/xemacs-packages"
    CACHE PATH "Install prefix for non-mule packages")
set(XEMACS_MULE_PKG_INSTALL_PREFIX "share/xemacs/mule-packages"
    CACHE PATH "Install prefix for mule packages")

# Build priority order (basic packages first, complex ones last).
# This matches the xemacs-packages/Makefile PACKAGES variable ordering.
set(XEMACS_NONMULE_PACKAGES
  xemacs-base fsf-compat mail-lib
  apel cc-mode dired ecrypto edit-utils elib eterm ispell
  os-utils sh-script text-modes
  edebug efs net-utils xemacs-devel
  cedet-common speedbar
  cookie ediff emerge gnus ilisp
  mailcrypt mh-e pcl-cvs pgg prog-modes
  ps-print rmail sasl sieve supercite
  tm tramp vc vm w3 bbdb
)

set(XEMACS_MULE_PACKAGES
  mule-base
)

# Register source directories for cross-package load-path references
foreach(_pkg ${XEMACS_NONMULE_PACKAGES})
  set(_dir "${CMAKE_CURRENT_SOURCE_DIR}/xemacs-packages/${_pkg}")
  if(IS_DIRECTORY "${_dir}")
    set(XEMACS_PKG_SOURCE_DIR_${_pkg} "${_dir}" CACHE INTERNAL "")
  endif()
endforeach()
foreach(_pkg ${XEMACS_MULE_PACKAGES})
  set(_dir "${CMAKE_CURRENT_SOURCE_DIR}/mule-packages/${_pkg}")
  if(IS_DIRECTORY "${_dir}")
    set(XEMACS_PKG_SOURCE_DIR_${_pkg} "${_dir}" CACHE INTERNAL "")
  endif()
endforeach()

# Add non-mule packages
foreach(_pkg ${XEMACS_NONMULE_PACKAGES})
  if(IS_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}/xemacs-packages/${_pkg}"
     AND EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/xemacs-packages/${_pkg}/CMakeLists.txt")
    add_subdirectory("xemacs-packages/${_pkg}")
  endif()
endforeach()

# Add mule packages
foreach(_pkg ${XEMACS_MULE_PACKAGES})
  if(IS_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}/mule-packages/${_pkg}"
     AND EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/mule-packages/${_pkg}/CMakeLists.txt")
    add_subdirectory("mule-packages/${_pkg}")
  endif()
endforeach()

# CPack must come last, after all components are registered
include(CPack)
