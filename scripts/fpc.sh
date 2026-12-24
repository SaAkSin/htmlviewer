# Finds Free Pascal 3.2.4 and defines compile. Source this from the root of the repository.
#
# On macOS the Homebrew package is used by its full path, so that another
# version of Free Pascal can stay the default one. FPC overrides the choice.
if [ -z "$FPC" ]; then
  FPC=fpc
  for prefix in /opt/homebrew/opt/fpc /usr/local/opt/fpc; do
    if [ -x "$prefix/bin/fpc" ]; then
      FPC_PREFIX=$prefix
      break
    fi
  done
fi

if [ -n "$FPC_PREFIX" ]; then
  case $(uname -m) in
    arm64) FPC="$FPC_PREFIX/bin/ppca64" FPC_CPU=aarch64 ;;
    *) FPC="$FPC_PREFIX/bin/ppcx64" FPC_CPU=x86_64 ;;
  esac
  FPC_UNITS="$FPC_PREFIX/lib/fpc/$("$FPC" -iV)/units/$FPC_CPU-darwin"
fi

# With the options of Arti Studio. PACKAGE_PATHS has the folders of the units.
compile() {
  if [ -n "$FPC_PREFIX" ]; then
    # -n: the global configuration may belong to another version.
    set -- -n "-Fu$FPC_UNITS/rtl" "-Fu$FPC_UNITS/*" "-FD$FPC_PREFIX/bin" \
      "-XR$(xcrun --show-sdk-path)" -WM11.0 "$@"
  fi
  # shellcheck disable=SC2086
  "$FPC" -Mdelphi -Facthreads -Fcutf8 -FNVcl $PACKAGE_PATHS -O2 -vew "$@"
}
