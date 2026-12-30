# One text file with the license texts of everything linked into a tool, taken
# from the sources the tool was built from. The build fails if a component has
# no license text. The list can include a library that ended up unused.
{ pkgs, name, package, staticLibraries }:
let
  inherit (pkgs) lib;
  compiler = package.compiler;
  haskellPackages = lib.filter (d: d ? isHaskellLibrary) (lib.closePropagation
    (package.getCabalDeps.libraryHaskellDepends ++ package.getCabalDeps.executableHaskellDepends));
  # Packages from the tool's own repository have a local source and are covered
  # by the tool's LICENSE file.
  thirdParty = lib.filter (d: lib.isDerivation d.src) haskellPackages;
  component = kind: d: {
    inherit kind;
    inherit (d) version;
    name = d.pname;
    src = "${d.src}";
    url = lib.findFirst (u: u != "") ""
      ([ (d.src.url or "") ] ++ (d.src.urls or [ ]) ++ [ (d.meta.homepage or "") ]);
  };
  byName = lib.sort (a: b: lib.toLower a.name < lib.toLower b.name);
  components =
    byName (map (component "C library") (staticLibraries pkgs.pkgsStatic))
    ++ [ (component "compiler" compiler // { name = "ghc"; }) ]
    ++ byName (map (component "Haskell package") thirdParty);
in
pkgs.runCommand "${name}-third-party-licenses"
{
  nativeBuildInputs = [ pkgs.python3 pkgs.gnutar pkgs.gzip pkgs.bzip2 pkgs.xz ];
  components = builtins.toJSON components;
  passAsFile = [ "components" ];
} ''
  python3 ${./notices.py} ${name} "$componentsPath" > $out
''
