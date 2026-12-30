{ inputs }:
let
  system = "aarch64-darwin";
  inherit (inputs.nixpkgs) lib;
  pkgs = inputs.nixpkgs.legacyPackages.${system};
  mkStaticDarwinExecutable = import ./static-executable.nix;
  mkDist = import ./dist.nix;

  built = lib.mapAttrs
    (name: tool: rec {
      package = mkStaticDarwinExecutable {
        inherit (tool) pkgs package executable staticLibraries pkgConfigModules;
      };
      inherit (mkDist {
        inherit name package;
        inherit (tool) pkgs executable license;
        inherit (tool.package) version;
        notices = import ./notices.nix {
          inherit name;
          inherit (tool) pkgs package staticLibraries;
        };
      }) dist tarball;
    })
    (import ./tools.nix { inherit inputs system; });
in
{
  packages.${system} = lib.concatMapAttrs
    (name: b: {
      ${name} = b.package;
      "${name}-dist" = b.dist;
      "${name}-tarball" = b.tarball;
    })
    built;

  checks.${system} = lib.mapAttrs' (name: b: lib.nameValuePair "${name}-self-contained" b.package) built;

  devShells.${system}.default = pkgs.mkShellNoCC {
    packages = [ pkgs.just pkgs.gh pkgs.jq pkgs.shellcheck ];
  };
}
