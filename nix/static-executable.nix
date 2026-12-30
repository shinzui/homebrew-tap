{ pkgs, package, executable, staticLibraries, pkgConfigModules ? [ ] }:
let
  inherit (pkgs) lib;
  outputsOf = d: map (o: d.${o}) (d.outputs or [ "out" ]);
  libraryOutputs = lib.concatMap outputsOf (staticLibraries pkgs.pkgsStatic);
  # One directory holding only static archives, so no dylib can be picked from it.
  archives = pkgs.runCommand "${executable}-static-archives" { } ''
    mkdir -p $out/lib/pkgconfig
    for p in ${lib.concatStringsSep " " (map toString libraryOutputs)}; do
      for f in $p/lib/*.a; do
        if [ -e "$f" ]; then ln -sf "$f" $out/lib/; fi
      done
      for f in $p/lib/pkgconfig/*.pc; do
        if [ -e "$f" ]; then ln -sf "$f" $out/lib/pkgconfig/; fi
      done
    done
  '';
in
pkgs.haskell.lib.compose.overrideCabal
  (old: {
    enableSharedLibraries = false;
    enableSharedExecutables = false;
    # First on purpose: see the explanation below.
    configureFlags = [ "--extra-lib-dirs=${archives}/lib" ] ++ (old.configureFlags or [ ]);
    preConfigure = (old.preConfigure or "") + lib.optionalString (pkgConfigModules != [ ]) ''
      for l in $(PKG_CONFIG_PATH=${archives}/lib/pkgconfig \
          ${pkgs.pkg-config-unwrapped}/bin/pkg-config --static --libs-only-l \
          ${lib.concatStringsSep " " pkgConfigModules}); do
        configureFlags+=" --ghc-option=-optl$l"
      done
    '';
    postInstall = (old.postInstall or "") + ''
      foreign=$(otool -L $out/bin/${executable} | tail -n +2 | awk '{print $1}' \
        | grep -vE '^(/usr/lib/|/System/Library/)' || true)
      if [ -n "$foreign" ]; then
        echo "${executable} is not self-contained; it still loads:"
        echo "$foreign"
        exit 1
      fi
    '';
  })
  package
