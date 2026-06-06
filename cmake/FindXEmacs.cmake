# FindXEmacs.cmake - Locate the XEmacs binary and extract configuration
#
# Provides:
#   XEMACS_FOUND            - True if xemacs was found
#   XEMACS_EXECUTABLE       - Path to xemacs binary
#   XEMACS_VERSION          - Version string (e.g., "21.5-b36")
#   XEMACS_BATCH_CLEAN      - Command list for batch mode (no packages, no configured paths)
#   XEMACS_BATCH            - Command list for vanilla batch mode
#   XEMACS_PACKAGE_PREFIX   - Late package directory (e.g., /usr/share/xemacs)

find_program(XEMACS_EXECUTABLE
  NAMES xemacs
  HINTS "${XEMACS_ROOT}/bin" ENV PATH
  DOC "Path to the XEmacs binary"
)

if(XEMACS_EXECUTABLE)
  execute_process(
    COMMAND "${XEMACS_EXECUTABLE}" -batch
            -eval "(princ emacs-version)"
    OUTPUT_VARIABLE XEMACS_VERSION
    OUTPUT_STRIP_TRAILING_WHITESPACE
    ERROR_QUIET
    TIMEOUT 10
  )

  execute_process(
    COMMAND "${XEMACS_EXECUTABLE}" -no-packages -no-configured-paths -batch
            -eval "(princ (car (last configure-package-path)))"
    OUTPUT_VARIABLE XEMACS_PACKAGE_PREFIX
    OUTPUT_STRIP_TRAILING_WHITESPACE
    ERROR_QUIET
    TIMEOUT 10
  )

  set(XEMACS_BATCH_CLEAN
    "${XEMACS_EXECUTABLE}" -no-autoloads -no-packages -no-configured-paths -batch
    -eval "(setq stack-trace-on-error t load-always-display-messages t load-ignore-out-of-date-elc-files t load-show-full-path-in-messages t)"
  )

  set(XEMACS_BATCH
    "${XEMACS_EXECUTABLE}" -vanilla -batch
    -eval "(setq stack-trace-on-error t load-always-display-messages t load-ignore-out-of-date-elc-files t load-show-full-path-in-messages t)"
  )

  set(XEMACS_FOUND TRUE)
else()
  set(XEMACS_FOUND FALSE)
endif()

include(FindPackageHandleStandardArgs)
find_package_handle_standard_args(XEmacs
  REQUIRED_VARS XEMACS_EXECUTABLE XEMACS_VERSION
  VERSION_VAR XEMACS_VERSION
)

mark_as_advanced(XEMACS_EXECUTABLE)
