# shinzui/homebrew-tap

A Homebrew tap for command-line tools, built for macOS on Apple Silicon.

## Install a tool

```bash
brew install --cask shinzui/tap/mori-lite
mori-lite --version
```

| Tool | Description |
| --- | --- |
| [`mori-lite`](docs/mori-lite.md) | Read-only client for a shared Mori registry |

The tools need nothing else installed to start. `mori-lite` uses `git` to clone projects.

Releases are not yet signed with an Apple Developer ID. The cask therefore removes macOS's quarantine attribute from the files it installs, which skips the Gatekeeper check. Homebrew still verifies the archive against the checksum in the cask.

Each archive contains the tool's license in `LICENSE` and the licenses of the software linked into it in `THIRD-PARTY-LICENSES`.

## Make a release

The tools are built with Nix and relinked so that they load only libraries shipped with macOS. You need Nix with flakes, `just`, `python3`, an authenticated `gh`, and read access to the tool's source repository.

1. Point the tool's input in `flake.nix` at the new release tag and run `nix flake lock`.
2. Run `just tarball <tool>`, and put the new version and checksum in `Casks/<tool>.rb`.
3. Run `just check` and `just rehearse <tool>`. The rehearsal installs the cask in a private copy of Homebrew under `~/.cache/homebrew-tap-rehearsal` and does not touch the installed one.
4. Commit, then run `just release <tool>`. It tags the commit and publishes the archive. A published release is never replaced; fix a problem by releasing a new version.
5. Push the branch, so that Homebrew sees the new cask.

## Add a tool

1. Make sure the tool's flake exports a Haskell package that has `.override`.
2. Add the flake as an input at a release tag, and an entry in `nix/tools.nix`. The build fails if the executable still loads a library from `/nix/store`, or if a linked component has no license text.
3. Copy an existing cask and change its names, description and homepage.
4. Rehearse and release as above, and add the tool to the table.
