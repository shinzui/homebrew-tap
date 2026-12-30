{
  description = "Homebrew tap and release tooling for shinzui's command-line tools";

  inputs = {
    mori.url = "github:shinzui/mori/v9.0.0.0";
    # Tooling for this repository's own dev shell reuses a nixpkgs already in the graph.
    nixpkgs.follows = "mori/nixpkgs";
  };

  outputs = inputs: import ./nix/outputs.nix { inherit inputs; };
}
