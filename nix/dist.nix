{ pkgs, name, executable, package, version, license, notices }:
rec {
  dist = pkgs.runCommand "${name}-dist-${version}" { } ''
    mkdir -p $out/bin $out/completions
    cp ${package}/bin/${executable} $out/bin/
    cp ${license} $out/LICENSE
    cp ${notices} $out/THIRD-PARTY-LICENSES
    $out/bin/${executable} --bash-completion-script ${executable} > $out/completions/${executable}.bash
    $out/bin/${executable} --zsh-completion-script ${executable} > $out/completions/_${executable}
    $out/bin/${executable} --fish-completion-script ${executable} > $out/completions/${executable}.fish
  '';
  tarball = pkgs.runCommand "${name}-tarball-${version}" { nativeBuildInputs = [ pkgs.gnutar pkgs.gzip ]; } ''
    mkdir -p $out
    tar --sort=name --mtime='@0' --owner=0 --group=0 --numeric-owner --mode='u+w,go-w' \
      -C ${dist} -cf - . | gzip -n -9 > $out/${name}-${version}-darwin-arm64.tar.gz
  '';
}
