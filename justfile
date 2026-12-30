# List the recipes
default:
  @just --list

# Build a tool's self-contained executable
build tool:
  nix build .#{{tool}}

# Build a tool's release archive and print its checksum
tarball tool:
  nix build .#{{tool}}-tarball
  shasum -a 256 result/*.tar.gz

# Install, run and uninstall a tool's cask in an isolated Homebrew
rehearse tool:
  scripts/rehearse {{tool}}

# Check the flake, the scripts and the casks
check:
  nix flake check
  nix develop --command shellcheck scripts/rehearse scripts/rehearsal-brew scripts/release
  scripts/rehearsal-brew style Casks

# Publish a tool's archive as a GitHub release (public and permanent)
release tool:
  scripts/release {{tool}}
