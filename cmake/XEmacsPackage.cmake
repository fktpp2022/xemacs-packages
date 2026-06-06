# XEmacsPackage.cmake - Core build functions for XEmacs elisp packages
#
# Provides:
#   xemacs_add_package()       - Main entry point for defining a package
#   xemacs_generate_pkg_el()   - Generate _pkg.el
#   xemacs_generate_autoloads() - Generate auto-autoloads.el, custom-load.el, custom-defines.el
#   xemacs_byte_compile()      - Byte-compile .el files to .elc
#   xemacs_install_package()   - Install rules for the package
#   xemacs_add_tests()         - CTest registration for package tests

set(XEMACS_PACKAGE_COMPILE "${CMAKE_SOURCE_DIR}/package-compile.el"
    CACHE FILEPATH "Path to package-compile.el")

# The global two-phase build targets (created once by top-level)
if(NOT TARGET all-autoloads)
  add_custom_target(all-autoloads ALL COMMENT "All package autoloads generated")
endif()
if(NOT TARGET all-bytecompile)
  add_custom_target(all-bytecompile ALL COMMENT "All packages byte-compiled")
  add_dependencies(all-bytecompile all-autoloads)
endif()

# ============================================================================
# xemacs_add_package - Main entry point
# ============================================================================
function(xemacs_add_package)
  cmake_parse_arguments(PKG
    "STANDARD_DOCS"
    "NAME;VERSION;PKG_TYPE;CATEGORY;AUTOLOAD_PATH;AUTHOR_VERSION;MAINTAINER;ELCS_1_DEST"
    "REQUIRES;ELCS;PRELOADS;DONTCOMPILE;EXPLICIT_DOCS;EXTRA_TEXI_FILES;EXTRA_SOURCES;LIBSRC_FILES;ELCS_1;TEST_FILES;DATA_FILES;DATA_DEST;DATA_1_FILES;DATA_1_DEST;DATA_2_FILES;DATA_2_DEST;DATA_3_FILES;DATA_3_DEST;DATA_4_FILES;DATA_4_DEST;DATA_5_FILES;DATA_5_DEST"
    ${ARGN}
  )

  if(NOT PKG_AUTOLOAD_PATH)
    set(PKG_AUTOLOAD_PATH ".")
  endif()
  if(NOT PKG_AUTHOR_VERSION)
    set(PKG_AUTHOR_VERSION "No-Upstream-Ver")
  endif()
  if(NOT PKG_MAINTAINER)
    set(PKG_MAINTAINER "XEmacs Development Team <xemacs-beta@xemacs.org>")
  endif()

  # Filter self-references from REQUIRES (mirrors BDEPENDS in XEmacs.rules)
  set(_requires "")
  foreach(_dep ${PKG_REQUIRES})
    if(NOT _dep STREQUAL PKG_NAME)
      list(APPEND _requires "${_dep}")
    endif()
  endforeach()

  # Determine source and autoload directories
  if(PKG_AUTOLOAD_PATH STREQUAL ".")
    set(_autoload_src_dir "${CMAKE_CURRENT_SOURCE_DIR}")
  else()
    set(_autoload_src_dir "${CMAKE_CURRENT_SOURCE_DIR}/${PKG_AUTOLOAD_PATH}")
  endif()

  # Determine install prefix based on category
  if(PKG_CATEGORY STREQUAL "mule")
    set(_install_base "${XEMACS_MULE_PKG_INSTALL_PREFIX}")
  else()
    set(_install_base "${XEMACS_PKG_INSTALL_PREFIX}")
  endif()

  # --- Phase 1: _pkg.el ---
  xemacs_generate_pkg_el(
    "${PKG_NAME}" "${PKG_VERSION}" "${PKG_AUTHOR_VERSION}" "${PKG_PKG_TYPE}"
    "${_autoload_src_dir}"
  )

  # --- Phase 2: Autoloads ---
  xemacs_generate_autoloads("${PKG_NAME}" "${_autoload_src_dir}" "${_requires}")

  # --- Phase 3: Byte-compilation ---
  xemacs_byte_compile("${PKG_NAME}"
    ELCS "${PKG_ELCS}"
    ELCS_1 "${PKG_ELCS_1}"
    REQUIRES "${_requires}"
    PRELOADS "${PKG_PRELOADS}"
    AUTOLOAD_SRC_DIR "${_autoload_src_dir}"
  )

  # --- Phase 4: Install ---
  xemacs_install_package("${PKG_NAME}"
    INSTALL_BASE "${_install_base}"
    AUTOLOAD_PATH "${PKG_AUTOLOAD_PATH}"
    AUTOLOAD_SRC_DIR "${_autoload_src_dir}"
    ELCS "${PKG_ELCS}"
    ELCS_1 "${PKG_ELCS_1}"
    ELCS_1_DEST "${PKG_ELCS_1_DEST}"
    EXTRA_SOURCES "${PKG_EXTRA_SOURCES}"
    DATA_FILES "${PKG_DATA_FILES}" DATA_DEST "${PKG_DATA_DEST}"
    DATA_1_FILES "${PKG_DATA_1_FILES}" DATA_1_DEST "${PKG_DATA_1_DEST}"
    DATA_2_FILES "${PKG_DATA_2_FILES}" DATA_2_DEST "${PKG_DATA_2_DEST}"
    DATA_3_FILES "${PKG_DATA_3_FILES}" DATA_3_DEST "${PKG_DATA_3_DEST}"
    DATA_4_FILES "${PKG_DATA_4_FILES}" DATA_4_DEST "${PKG_DATA_4_DEST}"
    DATA_5_FILES "${PKG_DATA_5_FILES}" DATA_5_DEST "${PKG_DATA_5_DEST}"
    LIBSRC_FILES "${PKG_LIBSRC_FILES}"
  )

  # --- Phase 5: CTest ---
  if(PKG_TEST_FILES AND BUILD_TESTING)
    xemacs_add_tests("${PKG_NAME}" "${PKG_TEST_FILES}" "${_requires}")
  endif()

  # --- Phase 6: CPack component ---
  xemacs_register_cpack_component("${PKG_NAME}" "${PKG_VERSION}" "${_requires}")
endfunction()

# ============================================================================
# xemacs_generate_pkg_el - Generate _pkg.el metadata file
# ============================================================================
function(xemacs_generate_pkg_el PKG_NAME PKG_VERSION AUTHOR_VERSION PKG_TYPE AUTOLOAD_SRC_DIR)
  set(_pkg_file "${AUTOLOAD_SRC_DIR}/_pkg.el")
  if(NOT EXISTS "${_pkg_file}")
    file(WRITE "${_pkg_file}"
      ";;;###autoload\n"
      "(package-provide '${PKG_NAME}\n"
      "\t\t :version ${PKG_VERSION}\n"
      "\t\t :author-version \"${AUTHOR_VERSION}\"\n"
      "\t\t :type '${PKG_TYPE})\n"
    )
  endif()
endfunction()

# ============================================================================
# xemacs_generate_autoloads - Generate auto-autoloads.el, custom-load.el,
#                             custom-defines.el
# ============================================================================
function(xemacs_generate_autoloads PKG_NAME AUTOLOAD_SRC_DIR REQUIRES)
  set(_xemacs_base_dir "${XEMACS_PKG_SOURCE_DIR_xemacs-base}")
  set(_autoload_file "${AUTOLOAD_SRC_DIR}/auto-autoloads.el")
  set(_custom_load_file "${AUTOLOAD_SRC_DIR}/custom-load.el")
  set(_custom_defines_file "${AUTOLOAD_SRC_DIR}/custom-defines.el")

  # Collect all .el source files for dependency tracking
  file(GLOB _el_sources "${AUTOLOAD_SRC_DIR}/*.el")

  # --- auto-autoloads.el ---
  add_custom_command(
    OUTPUT "${_autoload_file}"
    COMMAND ${XEMACS_BATCH_CLEAN}
      -eval "(setq load-path (list (expand-file-name \"mule\" lisp-directory) lisp-directory))"
      -eval "(setq load-path (cons \"${_xemacs_base_dir}\" load-path))"
      -eval "(packages-load-package-auto-autoloads load-path)"
      -l autoload -f batch-update-directory-autoloads
      "${PKG_NAME}" "."
    WORKING_DIRECTORY "${AUTOLOAD_SRC_DIR}"
    COMMENT "Generating auto-autoloads for ${PKG_NAME}"
    VERBATIM
  )

  # --- custom-load.el ---
  add_custom_command(
    OUTPUT "${_custom_load_file}"
    COMMAND ${XEMACS_BATCH_CLEAN}
      -eval "(setq load-path (list (expand-file-name \"mule\" lisp-directory) lisp-directory))"
      -eval "(packages-load-package-auto-autoloads load-path)"
      -l cus-dep -f Custom-make-dependencies "."
    WORKING_DIRECTORY "${AUTOLOAD_SRC_DIR}"
    DEPENDS "${_autoload_file}"
    COMMENT "Generating custom-load for ${PKG_NAME}"
    VERBATIM
  )

  # --- custom-defines.el ---
  add_custom_command(
    OUTPUT "${_custom_defines_file}"
    COMMAND ${XEMACS_BATCH_CLEAN}
      -eval "(setq load-path (list (expand-file-name \"mule\" lisp-directory) lisp-directory))"
      -eval "(setq load-path (cons \"${_xemacs_base_dir}\" load-path))"
      -eval "(packages-load-package-auto-autoloads load-path)"
      -l autoload -f batch-update-directory-custom-defines
      "${PKG_NAME}" "."
    WORKING_DIRECTORY "${AUTOLOAD_SRC_DIR}"
    DEPENDS "${_autoload_file}"
    COMMENT "Generating custom-defines for ${PKG_NAME}"
    VERBATIM
  )

  # Autoloads target for this package
  add_custom_target(${PKG_NAME}-autoloads
    DEPENDS "${_autoload_file}" "${_custom_load_file}" "${_custom_defines_file}"
  )

  # Wire into global two-phase ordering
  add_dependencies(all-autoloads ${PKG_NAME}-autoloads)

  # Depend on REQUIRES packages' autoloads
  foreach(_dep ${REQUIRES})
    if(TARGET ${_dep}-autoloads)
      add_dependencies(${PKG_NAME}-autoloads ${_dep}-autoloads)
    endif()
  endforeach()
endfunction()

# ============================================================================
# xemacs_byte_compile - Byte-compile .el files
# ============================================================================
function(xemacs_byte_compile PKG_NAME)
  cmake_parse_arguments(BC "" "AUTOLOAD_SRC_DIR" "ELCS;ELCS_1;REQUIRES;PRELOADS" ${ARGN})

  # Build the BOOT_XEMACS equivalent command args
  set(_compile_args
    -eval "(setq load-path (list (expand-file-name \"mule\" lisp-directory) lisp-directory))"
    -l "${XEMACS_PACKAGE_COMPILE}" --
  )
  foreach(_req ${BC_REQUIRES})
    list(APPEND _compile_args "${_req}")
  endforeach()
  list(APPEND _compile_args --)
  foreach(_pl ${BC_PRELOADS})
    list(APPEND _compile_args "${_pl}")
  endforeach()

  set(_all_elcs "")
  set(_all_els "")
  set(_el_names "")
  foreach(_elc ${BC_ELCS})
    string(REGEX REPLACE "\\.elc$" ".el" _el "${_elc}")
    set(_el_path "${BC_AUTOLOAD_SRC_DIR}/${_el}")
    set(_elc_path "${BC_AUTOLOAD_SRC_DIR}/${_elc}")
    list(APPEND _all_elcs "${_elc_path}")
    list(APPEND _all_els "${_el_path}")
    list(APPEND _el_names "${_el}")
  endforeach()

  if(_all_elcs)
    list(LENGTH _all_elcs _num_elcs)
    # Single batch invocation compiles all .el files for this package
    # (avoids intra-package require races under parallel build)
    add_custom_command(
      OUTPUT ${_all_elcs}
      COMMAND ${XEMACS_BATCH_CLEAN} ${_compile_args}
        -f batch-byte-compile ${_el_names}
      WORKING_DIRECTORY "${BC_AUTOLOAD_SRC_DIR}"
      DEPENDS ${_all_els} all-autoloads
      COMMENT "Byte-compiling ${PKG_NAME} (${_num_elcs} files)"
      VERBATIM
    )

    add_custom_target(${PKG_NAME}-bytecompile
      DEPENDS ${_all_elcs}
    )
    add_dependencies(${PKG_NAME}-bytecompile all-autoloads)

    # Enforce REQUIRES compile ordering
    foreach(_dep ${BC_REQUIRES})
      if(TARGET ${_dep}-bytecompile)
        add_dependencies(${PKG_NAME}-bytecompile ${_dep}-bytecompile)
      endif()
    endforeach()

    add_dependencies(all-bytecompile ${PKG_NAME}-bytecompile)
  endif()

  # ELCS_1: secondary files relative to CMAKE_CURRENT_SOURCE_DIR
  if(BC_ELCS_1)
    set(_elcs1_all "")
    set(_els1_all "")
    set(_el1_names "")
    foreach(_elc ${BC_ELCS_1})
      string(REGEX REPLACE "\\.elc$" ".el" _el "${_elc}")
      list(APPEND _elcs1_all "${CMAKE_CURRENT_SOURCE_DIR}/${_elc}")
      list(APPEND _els1_all "${CMAKE_CURRENT_SOURCE_DIR}/${_el}")
      list(APPEND _el1_names "${_el}")
    endforeach()

    add_custom_command(
      OUTPUT ${_elcs1_all}
      COMMAND ${XEMACS_BATCH_CLEAN} ${_compile_args}
        -f batch-byte-compile ${_el1_names}
      WORKING_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}"
      DEPENDS ${_els1_all} all-autoloads
      COMMENT "Byte-compiling ${PKG_NAME} ELCS_1"
      VERBATIM
    )

    if(TARGET ${PKG_NAME}-bytecompile)
      set_property(TARGET ${PKG_NAME}-bytecompile APPEND PROPERTY
        ADDITIONAL_CLEAN_FILES ${_elcs1_all})
      # Add to existing target's depends
      add_custom_target(${PKG_NAME}-bytecompile-extra DEPENDS ${_elcs1_all})
      add_dependencies(${PKG_NAME}-bytecompile ${PKG_NAME}-bytecompile-extra)
    else()
      add_custom_target(${PKG_NAME}-bytecompile DEPENDS ${_elcs1_all})
      add_dependencies(${PKG_NAME}-bytecompile all-autoloads)
      add_dependencies(all-bytecompile ${PKG_NAME}-bytecompile)
    endif()
  endif()
endfunction()

# ============================================================================
# xemacs_install_package - Install rules
# ============================================================================
function(xemacs_install_package PKG_NAME)
  cmake_parse_arguments(INS "" "INSTALL_BASE;AUTOLOAD_PATH;AUTOLOAD_SRC_DIR;ELCS_1_DEST"
    "ELCS;ELCS_1;EXTRA_SOURCES;DATA_FILES;DATA_DEST;DATA_1_FILES;DATA_1_DEST;DATA_2_FILES;DATA_2_DEST;DATA_3_FILES;DATA_3_DEST;DATA_4_FILES;DATA_4_DEST;DATA_5_FILES;DATA_5_DEST;LIBSRC_FILES"
    ${ARGN})

  set(_component "pkg-${PKG_NAME}")
  set(_lisp_dest "${INS_INSTALL_BASE}/lisp/${PKG_NAME}")

  # Install .el source files
  file(GLOB _el_files "${INS_AUTOLOAD_SRC_DIR}/*.el")
  if(_el_files)
    install(FILES ${_el_files}
      DESTINATION "${_lisp_dest}"
      COMPONENT "${_component}"
    )
  endif()

  # Install .elc files (same dir as sources — in-source build)
  set(_elc_files "")
  foreach(_elc ${INS_ELCS})
    list(APPEND _elc_files "${INS_AUTOLOAD_SRC_DIR}/${_elc}")
  endforeach()
  if(_elc_files)
    install(FILES ${_elc_files}
      DESTINATION "${_lisp_dest}"
      COMPONENT "${_component}"
    )
  endif()

  # Generated files (auto-autoloads.elc, custom-load.elc, custom-defines.elc)
  foreach(_gen auto-autoloads custom-load custom-defines)
    if(EXISTS "${INS_AUTOLOAD_SRC_DIR}/${_gen}.elc")
      install(FILES "${INS_AUTOLOAD_SRC_DIR}/${_gen}.elc"
        DESTINATION "${_lisp_dest}"
        COMPONENT "${_component}"
      )
    endif()
    if(EXISTS "${INS_AUTOLOAD_SRC_DIR}/${_gen}.el")
      install(FILES "${INS_AUTOLOAD_SRC_DIR}/${_gen}.el"
        DESTINATION "${_lisp_dest}"
        COMPONENT "${_component}"
      )
    endif()
  endforeach()

  # _pkg.el
  if(EXISTS "${INS_AUTOLOAD_SRC_DIR}/_pkg.el")
    install(FILES "${INS_AUTOLOAD_SRC_DIR}/_pkg.el"
      DESTINATION "${_lisp_dest}"
      COMPONENT "${_component}"
    )
  endif()

  # Extra sources
  foreach(_src ${INS_EXTRA_SOURCES})
    if(EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/${_src}")
      install(FILES "${CMAKE_CURRENT_SOURCE_DIR}/${_src}"
        DESTINATION "${_lisp_dest}"
        COMPONENT "${_component}"
      )
    endif()
  endforeach()

  # ELCS_1 -> secondary lisp subdirectory
  if(INS_ELCS_1 AND INS_ELCS_1_DEST)
    set(_elcs1_dest "${INS_INSTALL_BASE}/lisp/${INS_ELCS_1_DEST}")
    foreach(_elc ${INS_ELCS_1})
      string(REGEX REPLACE "\\.elc$" ".el" _el "${_elc}")
      if(EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/${_el}")
        install(FILES "${CMAKE_CURRENT_SOURCE_DIR}/${_el}"
          DESTINATION "${_elcs1_dest}" COMPONENT "${_component}")
      endif()
      install(FILES "${CMAKE_CURRENT_SOURCE_DIR}/${_elc}"
        DESTINATION "${_elcs1_dest}" COMPONENT "${_component}" OPTIONAL)
    endforeach()
  endif()

  # DATA_FILES installations (up to DATA_5)
  if(INS_DATA_FILES AND INS_DATA_DEST)
    foreach(_f ${INS_DATA_FILES})
      if(EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/${_f}")
        install(FILES "${CMAKE_CURRENT_SOURCE_DIR}/${_f}"
          DESTINATION "${INS_INSTALL_BASE}/etc/${INS_DATA_DEST}"
          COMPONENT "${_component}")
      endif()
    endforeach()
  endif()
  foreach(_n 1 2 3 4 5)
    if(INS_DATA_${_n}_FILES AND INS_DATA_${_n}_DEST)
      foreach(_f ${INS_DATA_${_n}_FILES})
        if(EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/${_f}")
          install(FILES "${CMAKE_CURRENT_SOURCE_DIR}/${_f}"
            DESTINATION "${INS_INSTALL_BASE}/etc/${INS_DATA_${_n}_DEST}"
            COMPONENT "${_component}")
        endif()
      endforeach()
    endif()
  endforeach()

  # lib-src files
  if(INS_LIBSRC_FILES)
    foreach(_f ${INS_LIBSRC_FILES})
      if(EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/${_f}")
        install(FILES "${CMAKE_CURRENT_SOURCE_DIR}/${_f}"
          DESTINATION "${INS_INSTALL_BASE}/lib-src"
          COMPONENT "${_component}")
      endif()
    endforeach()
  endif()
endfunction()

# ============================================================================
# xemacs_add_tests - Register CTest tests
# ============================================================================
function(xemacs_add_tests PKG_NAME TEST_FILES REQUIRES)
  foreach(_test_file ${TEST_FILES})
    get_filename_component(_test_name "${_test_file}" NAME_WE)
    add_test(
      NAME "pkg-${PKG_NAME}-${_test_name}"
      COMMAND ${XEMACS_BATCH}
        -l test-harness -f batch-test-emacs
        "${CMAKE_CURRENT_SOURCE_DIR}/${_test_file}"
    )
    set_tests_properties("pkg-${PKG_NAME}-${_test_name}" PROPERTIES
      TIMEOUT 120
      LABELS "${PKG_NAME}"
    )
  endforeach()
endfunction()

# ============================================================================
# xemacs_register_cpack_component - Register CPack component per package
# ============================================================================
function(xemacs_register_cpack_component PKG_NAME PKG_VERSION REQUIRES)
  set(_component "pkg-${PKG_NAME}")
  string(TOUPPER "${_component}" _COMPONENT)

  # Debian dependencies
  set(_deb_deps "xemacs (>= 21.5.36)")
  foreach(_dep ${REQUIRES})
    string(APPEND _deb_deps ", xemacs-pkg-${_dep}")
  endforeach()

  set(CPACK_DEBIAN_${_COMPONENT}_PACKAGE_NAME "xemacs-pkg-${PKG_NAME}" CACHE INTERNAL "")
  set(CPACK_DEBIAN_${_COMPONENT}_PACKAGE_DEPENDS "${_deb_deps}" CACHE INTERNAL "")
  set(CPACK_DEBIAN_${_COMPONENT}_PACKAGE_SECTION "editors" CACHE INTERNAL "")

  # RPM dependencies
  set(_rpm_deps "xemacs >= 21.5.36")
  foreach(_dep ${REQUIRES})
    string(APPEND _rpm_deps " xemacs-pkg-${_dep}")
  endforeach()

  set(CPACK_RPM_${_COMPONENT}_PACKAGE_NAME "xemacs-pkg-${PKG_NAME}" CACHE INTERNAL "")
  set(CPACK_RPM_${_COMPONENT}_PACKAGE_REQUIRES "${_rpm_deps}" CACHE INTERNAL "")

  # Append to global component list
  set(CPACK_COMPONENTS_ALL ${CPACK_COMPONENTS_ALL} "${_component}" CACHE INTERNAL "")
endfunction()
