{ inputs, system }:
{
  mori-lite = rec {
    source = inputs.mori;
    # The same package collection the tool builds itself with.
    pkgs = import source.inputs.nixpkgs { inherit system; };
    package = source.packages.${system}.mori-lite;
    executable = "mori-lite";
    # Static archives to link instead of the store dylibs; `s` is `pkgs.pkgsStatic`.
    staticLibraries = s: [ s.gmp s.libffi s.libiconv s.zlib ];
    # pkg-config modules whose private dependencies must be added to the link.
    pkgConfigModules = [ ];
    license = source + "/LICENSE";
  };
}
