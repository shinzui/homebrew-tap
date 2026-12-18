---
id: 1
slug: distribute-self-contained-cli-binaries-through-a-homebrew-tap
title: "Distribute self-contained CLI binaries through a Homebrew tap"
kind: exec-plan
created_at: 2026-12-18T04:13:52Z
provenance:
  created_by:
    model: "claude-fable-5-2"
    harness: "claude-code"
    at: 2026-12-18T04:13:52Z
---

# Distribute self-contained CLI binaries through a Homebrew tap

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.
If durable project context changes, update or create ADRs in docs/adr/ in the same change.
Record friction met while implementing in the friction-log bundle as it occurs (see FRICTION.md).


## Purpose / Big Picture

After this plan, someone with an Apple Silicon Mac and Homebrew, and without Nix, can install the `hanmoto` command-line tool with one command and run it:

```bash
brew install --cask shinzui/tap/hanmoto
hanmoto --version
```

Today that is impossible. `hanmoto` is built with Nix, and the resulting executable loads five libraries from `/nix/store`, a directory that exists only on machines with Nix installed. On any other Mac it fails at launch. There is also no published release and no Homebrew tap.

This plan delivers two things in this repository. The first is a build that produces a self-contained `hanmoto` executable, meaning one that loads only libraries shipped with macOS. The second is the Homebrew tap itself: a cask (Homebrew's package definition for prebuilt software) for `hanmoto`, the tooling that builds a release archive and publishes it as a GitHub release of this repository, and a rehearsal that proves an install works before anything is published.

The owner has other command-line tools built the same way. The design therefore keeps everything specific to one tool in three small places (one flake input, one registry entry, one cask file), so that adding the next tool does not require new machinery. Onboarding a second tool is not part of this plan's acceptance.

The scope is macOS on Apple Silicon. Linux is out of scope. Code signing is staged: releases start unsigned with a workaround in the cask, and a final milestone replaces the workaround with proper signing once the owner has an Apple developer account.


## Progress

- [ ] Milestone 1: `nix build .#hanmoto` in this repository produces a `hanmoto` executable whose `otool -L` output lists only paths under `/usr/lib/` and `/System/Library/`, and which prints its version.
- [ ] Milestone 2: `nix build .#hanmoto-tarball` produces a reproducible `hanmoto-<version>-darwin-arm64.tar.gz` holding the executable, three shell-completion scripts and the license.
- [ ] Milestone 3: `Casks/hanmoto.rb` installs, runs and uninstalls through Homebrew in a local rehearsal (`just rehearse hanmoto`), and `brew style` reports no offenses.
- [ ] Milestone 4 (needs the owner's go-ahead at the time): the GitHub repository is renamed `homebrew-tap` and public, release `hanmoto-v<version>` carries the tarball, and `brew install --cask shinzui/tap/hanmoto` works from GitHub.
- [ ] Milestone 5 (blocked until the owner enrolls in the Apple Developer Program): releases are signed with a Developer ID and notarized, and the cask no longer removes the quarantine attribute.


## Surprises & Discoveries

(None yet.)


## Decision Log

- Decision: Ship macOS on Apple Silicon (`aarch64-darwin`) only. Linux is a separate future plan.
  Rationale: Owner's decision on 2026-12-17. A static Linux executable needs every Haskell dependency compiled against a different C library (musl), and the shared Haskell package set rejects any package scope whose compiler or dependencies differ from its pinned ones (see Context and Orientation). The file names and cask layout below leave room for Linux later.
  Date: 2026-12-17

- Decision: Make the executable self-contained by relinking only the final executable against static archives of its C libraries, instead of building a fully static Haskell package set with `pkgsStatic`.
  Rationale: On macOS a Haskell executable already contains its Haskell libraries; only five C libraries are loaded at run time. Replacing those five at the last link step leaves the validated compiler and dependency builds untouched and rebuilds one package. A `pkgsStatic` package set was tried by evaluation and is rejected by the shared toolchain with `mkRuntimePackageSet: nixpkgs does not match the retained runtime toolchain`. The relinking approach was then built as a throwaway experiment against hanmoto revision `3261984` and produced an executable that loads only system libraries (evidence in Context and Orientation).
  Date: 2026-12-17

- Decision: Release tooling lives in this repository and consumes each tool's flake as an input. A tool's own repository changes by one line: it exports its overridable Haskell package.
  Rationale: The tool's existing `packages.hanmoto` output is only the `bin` output of a derivation and has no `.override`, so it cannot be relinked from outside. The tool's `flake.nix` is generated by a template manager and cannot gain new inputs by hand, so the helper cannot be pulled into the tool. Keeping the tooling here puts every release concern in one place, and this repository's `flake.lock` then records exactly which source revision produced each release.
  Date: 2026-12-17

- Decision: Release archives are GitHub release assets of this repository, one release per tool version, tagged `<token>-v<version>`. A published release is never replaced.
  Rationale: The tools' source repositories can stay private while the archives are public. Homebrew caches downloads by version, so changing an archive under an existing version would leave users with a checksum mismatch.
  Date: 2026-12-17

- Decision: Rename the GitHub repository from `shinzui-homebrew-tap` to `homebrew-tap`.
  Rationale: Owner's decision on 2026-12-17. Homebrew resolves the short name `shinzui/tap` only to a GitHub repository named `shinzui/homebrew-tap`. With any other name users must first run `brew tap` with a full URL.
  Date: 2026-12-17

- Decision: Release unsigned first, with a cask step that removes the quarantine attribute; replace it with Developer ID signing and notarization in Milestone 5.
  Rationale: Owner's decision on 2026-12-17. The owner has no Apple signing identity yet, and the workaround lets the whole pipeline be proven now. The workaround is a bypass that Homebrew and Apple may stop honoring, so it is temporary.
  Date: 2026-12-17

- Decision: Ship shell completions as files generated at build time, not with the cask's `generate_completions_from_executable`.
  Rationale: The executable's completion flags differ per shell (`--bash-completion-script`, `--zsh-completion-script`, `--fish-completion-script`), which the cask helper handles awkwardly, and pre-generated files need no code to run at install time.
  Date: 2026-12-17


## Outcomes & Retrospective

(To be filled during and after implementation.)


## Context and Orientation

### This repository today

The repository holds only scaffolding: `.seihou/` (state of the owner's template manager, do not edit by hand), `agents/skills/` (the plan tooling this document was created with), `.gitignore`, and an empty `docs/`. There is no `flake.nix`, no `Casks/` directory and no release. Its GitHub name is `shinzui/shinzui-homebrew-tap` and it is private. `docs/adr/` does not exist, so there are no local Architecture Decision Records to consult.

Files in other repositories are named below by the owning project's canonical Mori URI (Mori is the owner's project registry) plus a project-relative path, because artifact-level URIs for individual files are pending. To find a local checkout, run `mori path mori://shinzui/hanmoto`.

### Vocabulary

Homebrew is the macOS package manager whose command is `brew`. A tap is a Git repository of package definitions that Homebrew can add as a source. A cask is one package definition for prebuilt software, a Ruby file under `Casks/`; its name is called the token. The Caskroom is the directory where Homebrew unpacks casks, and a cask's staged path is `$(brew --caskroom)/<token>/<version>`.

The quarantine attribute (`com.apple.quarantine`) is a marker macOS puts on downloaded files. Gatekeeper is the macOS check that refuses to run a quarantined executable unless it is signed with a Developer ID (a certificate Apple issues to paying developers) and notarized (uploaded to Apple for an automated scan).

Nix is the build system the tools use. A flake is a Nix project with a `flake.nix` declaring inputs (other flakes, pinned in `flake.lock`) and outputs (things `nix build` can produce). A derivation is one build recipe. The Nix store, `/nix/store`, is where all build results live. `pkgsStatic` is the variant of the Nix package collection whose libraries are built as static archives.

A dylib is a macOS shared library, loaded when a program starts. A static archive (a `.a` file) is a library whose code the linker copies into the executable, so nothing is loaded later. `otool -L <file>` lists the dylibs an executable loads. In this plan, self-contained means that list contains only paths under `/usr/lib/` and `/System/Library/`, which exist on every Mac.

### How hanmoto is built

The project is `mori://shinzui/hanmoto`, a private repository. Its command-line tool is the executable `hanmoto` of the Haskell package `mori://shinzui/hanmoto/packages/hanmoto-client`, version `0.1.0.0`. Running it with `--version` prints a line such as `hanmoto v0.1.0.0 (3261984)`, where the suffix is the source revision.

Its `flake.nix` is generated and must not be edited. Project-specific wiring lives in `flake.module.nix`, which is hand-maintained. There, `config.haskellProject.applicationScope` is the project's Haskell package set, and `packages.hanmoto` is defined as the `bin` output of `applicationScope.hanmoto-client`. That output has `overrideAttrs` but no `override`, so the usual Haskell helper `overrideCabal` cannot be applied to it from another flake. The package itself, `applicationScope.hanmoto-client`, is overridable but is not exported.

An executable built this way loads the following, as shown by `otool -L` on a development build:

```text
/usr/lib/libSystem.B.dylib
/System/Library/Frameworks/CoreFoundation.framework/Versions/A/CoreFoundation
/System/Library/Frameworks/Security.framework/Versions/A/Security
/nix/store/...-libpq-18.6/lib/libpq.5.dylib
/nix/store/...-zlib-1.3.2/lib/libz.dylib
/nix/store/...-libiconv-115.100.1/lib/libiconv.2.dylib
/nix/store/...-gmp-with-cxx-6.3.0/lib/libgmp.10.dylib
/nix/store/...-libffi-40/lib/libffi.7.dylib
```

The last five are the problem. `libgmp`, `libffi` and `libiconv` come from the Haskell compiler's own base libraries, `libz` from the Haskell `zlib` package, and `libpq` (the PostgreSQL client library) from a database dependency.

The executable uses the `optparse-applicative` library, which gives every such program three hidden flags that print a completion script: `--bash-completion-script NAME`, `--zsh-completion-script NAME` and `--fish-completion-script NAME`. Passing the bare name `hanmoto` yields scripts that work wherever `hanmoto` is on the `PATH`.

### Why not a fully static package set

The project's package set comes from `mori://shinzui/haskell-nix`, which calls it a retained runtime: a pinned compiler and pinned builds of every shared dependency, so that all the owner's projects share one set of build results. Its `lib/mkRuntimePackageSet.nix` enforces this. The `check` function throws unless the package collection's compiler and standard environment match the pinned ones, and `validateApplicationScope` throws if a package scope changes the compiler or any runtime-owned package. Building hanmoto's scope from `pkgsStatic` was tried by evaluation on 2026-12-17 and fails with:

```text
error: mkRuntimePackageSet: nixpkgs does not match the retained runtime toolchain
```

The reasoning behind the guard is recorded in that project's `docs/adr/7-compose-applications-on-retained-keiro-runtime-baselines.md` and `docs/adr/4-consumer-overlays-define-only-their-own-packages.md`. Those records are not registered with Mori as a bundle, so they have no `ADR-N` handle; the artifact-level URI is pending. The part that matters here: a project may freely change its own packages, but never the compiler or a shared dependency. This plan stays inside that rule by changing only how hanmoto's own executable is linked.

### What was verified while writing this plan

The linking approach of Milestone 1 was built once, on 2026-12-17, as a throwaway Nix expression outside any repository, against hanmoto revision `3261984`. It reconstructed hanmoto's package scope and applied the override described in Milestone 1 to `applicationScope.hanmoto-client`. Nothing from that experiment is checked in; Milestone 1 recreates it properly. Its results:

The static archives are cheap. In the nixpkgs revision hanmoto pins, `pkgsStatic.gmp`, `pkgsStatic.libiconv`, `pkgsStatic.zlib` and `pkgsStatic.openssl` for `aarch64-darwin` are downloaded prebuilt, and `pkgsStatic.libffi` and `pkgsStatic.libpq` are small local builds. Together they provide `libgmp.a`, `libgmpxx.a`, `libffi.a`, `libiconv.a`, `libcharset.a`, `libz.a`, `libpq.a`, `libpgcommon.a`, `libpgport.a`, `libssl.a` and `libcrypto.a`.

One library needs a workaround. `pkgsStatic.libpq` depends on `pkgsStatic.tzdata`, whose build fails on `aarch64-darwin` in this revision with `make: *** [Makefile:1006: now.ck] Error 1`. Time-zone data is plain data, so `pkgsStatic.libpq.override { tzdata = pkgs.tzdata; }` avoids it.

A static `libpq` needs its own dependencies on the link line. `pkg-config --static --libs-only-l libpq` reports them as `-lpq -lpgcommon -lpgport -lssl -lm -lssl -lcrypto`.

The relinked executable is self-contained and runs. The build log of the experiment ends with:

```text
== otool -L ==
.../bin/hanmoto:
        /usr/lib/libSystem.B.dylib (compatibility version 1.0.0, current version 1345.100.2)
        /System/Library/Frameworks/CoreFoundation.framework/Versions/A/CoreFoundation (compatibility version 150.0.0, current version 2420.0.0)
        /System/Library/Frameworks/Security.framework/Versions/A/Security (compatibility version 1.0.0, current version 61123.100.169)
== version ==
hanmoto v0.1.0.0 (3261984)
```

Run with `DYLD_PRINT_LIBRARIES=1`, the only `/nix/store` path among the loaded images is the executable's own, and `codesign --verify` accepts the final, stripped file. The build output is about 120 MiB, so expect a release archive in the tens of megabytes.

Two things in that build log look alarming and are not. Lines beginning `<built-in>:1:10: error:` are compiler warnings about the letter case of an include path. A `-Wmissed-extra-shared-lib` warning mentioning `dlopen(libHShanmoto-client-...dylib)` is a consequence of turning shared libraries off for this one package. Neither fails the build.

What the experiment did not cover is the wiring: the export from hanmoto's flake, this repository's flake consuming it as an input, and everything from Milestone 2 onward.

### Homebrew facts this plan relies on

These were read from Homebrew's documentation in December 2026, when the current release was 7.0. The pages are <https://docs.brew.sh/Cask-Cookbook>, <https://docs.brew.sh/Taps>, <https://docs.brew.sh/Tap-Trust> and <https://docs.brew.sh/Homebrew-Package-Policies>.

Homebrew resolves `brew tap shinzui/tap` to the GitHub repository `shinzui/homebrew-tap`, and casks live in a top-level `Casks/` directory. Third-party taps need explicit trust; installing by fully qualified name, `brew install --cask shinzui/tap/hanmoto`, trusts just that cask. Cask tokens are global across taps, so a token must not clash with an official cask or formula.

Homebrew sets the quarantine attribute on everything a cask downloads, and the old `--no-quarantine` flag no longer exists. An archive is unpacked into the staged path without removing any top-level directory, and `binary "bin/hanmoto"` links that file into `$(brew --prefix)/bin`. The stanzas `bash_completion`, `zsh_completion` and `fish_completion` link completion files the same way.

Code that runs after install is written as a `postflight_steps` block. Such a block may contain only a fixed set of step calls with literal arguments; the `run` step executes a program, `on_macos do ... end` guards steps, and the staged path is written as the token `{{staged_path}}` (Ruby interpolation such as `#{staged_path}` is rejected). The older free-form `postflight do ... end` block is deprecated.

Installing a cask from a file path is disabled, so a cask can only be tested through a tap. `brew tap-new <user>/<name>` creates a local tap for that purpose.

### Environment this plan assumes

An Apple Silicon Mac with Nix (flakes enabled), Homebrew 7.0 or later, the GitHub CLI `gh` authenticated as the repository owner, `bun` (for the plan scripts under `agents/skills/`), and `just` (a command runner). Because `mori://shinzui/hanmoto` is private, Nix needs a GitHub token to fetch it: `nix config show access-tokens` must list `github.com`. On the owner's machine Homebrew is installed through nix-homebrew with mutable taps, so `brew tap` and `brew tap-new` work normally.


## Plan of Work

### Milestone 1: a self-contained executable

This milestone turns the verified experiment into checked-in code and adds the wiring between the two repositories. At its end, `nix build .#hanmoto` in this repository yields `result/bin/hanmoto`, and that file loads nothing from `/nix/store`.

Start in `mori://shinzui/hanmoto`. In `flake.module.nix`, add one entry to the `packages` attribute set that exports the whole Haskell package, next to the existing `hanmoto` entry:

```nix
# The whole overridable Haskell package, for release tooling that relinks the
# executable. `hanmoto` above is only its `bin` output and cannot be overridden.
hanmoto-cli-package = config.haskellProject.applicationScope.hanmoto-client;
```

Other work may be in progress in that repository, so stage only that file by name when committing. This export is the entire contract a tool must meet to be distributed from this tap.

Then, in this repository, create three files. `flake.nix` declares one input per distributed tool and no `follows`, so each tool is built with exactly the toolchain it pins for itself:

```nix
{
  description = "Homebrew tap and release tooling for shinzui's command-line tools";

  inputs = {
    hanmoto.url = "github:shinzui/hanmoto";
    # Tooling for this repository's own dev shell reuses a nixpkgs already in the graph.
    nixpkgs.follows = "hanmoto/nixpkgs";
  };

  outputs = inputs: import ./nix/outputs.nix { inherit inputs; };
}
```

`nix/tools.nix` is the registry, one entry per tool. Everything specific to hanmoto's build is here:

```nix
{ inputs, system }:
{
  hanmoto = rec {
    source = inputs.hanmoto;
    # The same package collection the tool builds itself with.
    pkgs = import source.inputs.nixpkgs { inherit system; };
    package = source.packages.${system}.hanmoto-cli-package;
    executable = "hanmoto";
    # Static archives to link instead of the store dylibs; `s` is `pkgs.pkgsStatic`.
    staticLibraries = s: [
      s.gmp
      s.libffi
      s.libiconv
      s.zlib
      s.openssl
      (s.libpq.override { tzdata = pkgs.tzdata; })
    ];
    # pkg-config modules whose private dependencies must be added to the link.
    pkgConfigModules = [ "libpq" ];
    license = source + "/LICENSE";
  };
}
```

`nix/static-executable.nix` is the reusable function `mkStaticDarwinExecutable`. It returns the package rebuilt so that its executable is self-contained. The following is the experiment's override, tidied; treat it as the starting point:

```nix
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
```

It works in four steps. It gathers every static archive and pkg-config file from all outputs of the listed libraries into one directory. It puts that directory first among the package's library directories and turns shared libraries off for this one package. It asks pkg-config which further libraries a static link of each listed module needs and passes each to the linker, because a static `libpq` does not carry its own dependencies. Finally it fails the build if the installed executable still loads anything outside `/usr/lib/` and `/System/Library/`.

The first-position library directory is what makes this work. The Haskell compiler passes a package's own library directories to the linker before the directories of its dependencies, and the macOS linker takes the first directory that contains a library in either form. A directory holding only `libgmp.a` therefore wins over the store directory holding `libgmp.dylib`.

`nix/outputs.nix` turns the registry into flake outputs for `aarch64-darwin`: `packages.<tool>` from `mkStaticDarwinExecutable`, and `checks.<tool>-self-contained` pointing at the same derivation so `nix flake check` enforces the property.

A later revision of hanmoto, or another tool, may bring a C library that has no usable static archive. In that case keep the approach for the others, leave that one library dynamic, extend the allowed list in the check for exactly that library, record which and why in Surprises & Discoveries, and ship its dylib in the archive under `lib/` with the executable's reference rewritten to `@executable_path/../lib/<name>` using `install_name_tool`. Record the change of archive layout in the Decision Log, because the cask and the signing step in Milestone 5 must then cover the extra file.

### Milestone 2: a reproducible release archive

At the end of this milestone, `nix build .#hanmoto-tarball` yields `result/hanmoto-0.1.0.0-darwin-arm64.tar.gz`, and building it twice gives the same bytes.

Add `nix/dist.nix` with two functions and wire both into `nix/outputs.nix`. The first builds the release tree `packages.<tool>-dist`: a directory with `bin/<executable>` copied from the Milestone 1 result, `completions/<executable>.bash`, `completions/_<executable>` and `completions/<executable>.fish` generated by running the executable with the three completion flags and its own bare name, and `LICENSE` copied from the registry's `license` path. The second builds `packages.<tool>-tarball` from that tree with GNU tar and gzip using fixed metadata, so the archive is reproducible:

```nix
pkgs.runCommand "${name}-tarball-${version}" { nativeBuildInputs = [ pkgs.gnutar pkgs.gzip ]; } ''
  mkdir -p $out
  tar --sort=name --mtime='@0' --owner=0 --group=0 --numeric-owner --mode='u+w,go-w' \
    -C ${dist} -cf - . | gzip -n -9 > $out/${name}-${version}-darwin-arm64.tar.gz
''
```

The `--mode` option matters: files in the Nix store are read-only, and the cask later needs to change an attribute on the unpacked executable. The version comes from the Haskell package's `version` attribute, which is the version in the tool's `.cabal` file.

Also add a `justfile` with the recipes `build`, `tarball`, `rehearse` and `release`, each taking a tool name, and a `check` recipe that runs `nix flake check` and, once casks exist, `brew style Casks`. Add `result`, `result-*`, `dist/` and `release.env` to `.gitignore`. Add a `devShells.aarch64-darwin.default` providing `just`, `gh`, `jq` and `shellcheck`.

### Milestone 3: the cask and a local rehearsal

At the end of this milestone the cask exists and has been installed by a real `brew` from a real download, without publishing anything.

Create `Casks/hanmoto.rb`:

```ruby
cask "hanmoto" do
  version "0.1.0.0"
  sha256 "<sha256 of the Milestone 2 tarball>"

  url "https://github.com/shinzui/homebrew-tap/releases/download/hanmoto-v#{version}/hanmoto-#{version}-darwin-arm64.tar.gz"
  name "Hanmoto"
  desc "Versioned publication of agent- and human-authored HTML"
  homepage "https://github.com/shinzui/homebrew-tap"

  depends_on :macos
  depends_on arch: :arm64

  binary "bin/hanmoto"
  bash_completion "completions/hanmoto.bash"
  zsh_completion "completions/_hanmoto"
  fish_completion "completions/hanmoto.fish"

  # Temporary: releases are not yet signed and notarized. Remove in Milestone 5.
  postflight_steps do
    on_macos do
      run "/usr/bin/xattr", args: ["-dr", "com.apple.quarantine", "{{staged_path}}"]
    end
  end
end
```

The homepage points at this repository because the tool's own repository is private. Before settling on the token, confirm nothing official uses it with `brew search hanmoto`; if something does, use the token `shinzui-hanmoto` and the file `Casks/shinzui-hanmoto.rb`, and keep the release tag prefix `hanmoto-v`.

Because the archive is reproducible, the checksum computed now is the checksum of the archive that Milestone 4 will upload, as long as `flake.lock` does not change in between. The cask committed here is therefore the final one.

Write `scripts/rehearse`, a Bash script taking a tool name. It builds the tarball, serves its directory on `http://127.0.0.1:8765` with `python3 -m http.server` (recording the server's process ID and stopping exactly that process on exit), creates a throwaway local tap with `brew tap-new --no-git shinzui/rehearsal`, copies the real cask into it with only the `url` line replaced by the local address, installs it with `brew install --cask shinzui/rehearsal/<token>`, runs the assertions listed under Validation and Acceptance, prints the output of `brew audit --cask --strict shinzui/rehearsal/<token>` without failing on it, then uninstalls the cask and removes the throwaway tap. It must clean up on failure as well as success. If Homebrew refuses a plain-HTTP download from the local address, use a `file://` URL to the tarball instead and record which form worked in Surprises & Discoveries.

The rehearsal is the early integration check for this plan: it exercises the whole path from Nix build to Homebrew install, including the quarantine handling, before the repository is public.

### Milestone 4: publish

This milestone changes what the public can see: it renames a repository, makes it public, and publishes a binary. Do not start it without the owner's explicit confirmation in the current session, even if earlier milestones were authorized.

Before anything is made public, review what will be exposed: this plan, `flake.lock` (which names the private source repository and its revision), the cask and the scripts. Confirm nothing in the tree is secret.

Then rename the GitHub repository to `homebrew-tap`, point the local `origin` remote at the new URL, and change `git.repoName` in `.seihou/config.dhall` to `homebrew-tap` so the template manager's record matches. Make the repository public. Write `scripts/release`, which takes a tool name and refuses to run if the working tree is dirty or if the tag `<token>-v<version>` already exists. It builds the tarball, checks that the cask's `version` and `sha256` match it (rewriting those two lines and stopping for a commit if they do not), creates the GitHub release with the tarball attached, and finally downloads the published asset and compares its checksum with the cask's. Push the branch, then install from GitHub as a user would.

Write `README.md` covering how to install a tool, how a release is made, and how to add another tool (export `<tool>-cli-package` from its flake, add a flake input and a `nix/tools.nix` entry, add a cask, rehearse, release).

### Milestone 5: Developer ID signing and notarization

This milestone cannot start until the owner has enrolled in the Apple Developer Program, created a "Developer ID Application" certificate in the login keychain, and stored notarization credentials with `xcrun notarytool store-credentials`. Until then it stays unchecked in Progress and the plan stays open.

Extend `scripts/release` and `scripts/rehearse` so that when `release.env` (untracked) defines `CODESIGN_IDENTITY` and `NOTARY_PROFILE`, they take the `<tool>-dist` tree instead of the Nix-built tarball, copy it to a writable work directory, sign the executable with the hardened runtime (`codesign --force --options runtime --timestamp --sign "$CODESIGN_IDENTITY"`), submit a zip of it with `xcrun notarytool submit --keychain-profile "$NOTARY_PROFILE" --wait`, and only then create the archive with `/usr/bin/tar`. A signed archive is not reproducible, because a signature embeds a timestamp, so its checksum is taken from the file that was actually uploaded.

Remove the `postflight_steps` block from the cask. Because a published release is never replaced, the first signed release must be a tool version that has not been released before; bump the version in `mori://shinzui/hanmoto` if needed. A bare executable cannot carry a stapled notarization ticket, so macOS verifies it online the first time it runs.


## Concrete Steps

In the commands below, `$TAP` is the root of this repository and `$HANMOTO` is a local checkout of `mori://shinzui/hanmoto`. Nix flakes see only files that Git tracks, so run `git add` on new files before `nix build`.

Every commit made for this plan in this repository uses Conventional Commits and ends with the trailer `ExecPlan: docs/plans/1-distribute-self-contained-cli-binaries-through-a-homebrew-tap.md`. Commits in the tool's repository use the cross-repository form `ExecPlan: mori://shinzui/homebrew-tap/plans/1-distribute-self-contained-cli-binaries-through-a-homebrew-tap`; this repository is not yet registered with Mori, so that URI is the intended one and does not resolve yet.

### Milestone 1

In `$HANMOTO`, after adding the export:

```bash
nix eval .#packages.aarch64-darwin.hanmoto-cli-package --apply 'p: p ? override'
```

```text
true
```

```bash
git add flake.module.nix
git commit -m "feat(nix): export the overridable CLI package for release tooling" \
  -m "ExecPlan: mori://shinzui/homebrew-tap/plans/1-distribute-self-contained-cli-binaries-through-a-homebrew-tap"
```

In `$TAP`, after creating `flake.nix` and the files under `nix/`. Until the export commit is pushed, build against the local checkout:

```bash
git add flake.nix nix
nix build .#hanmoto -L --override-input hanmoto "git+file://$HANMOTO"
otool -L result/bin/hanmoto
./result/bin/hanmoto --version
```

```text
result/bin/hanmoto:
	/usr/lib/libSystem.B.dylib (compatibility version 1.0.0, current version ...)
	/System/Library/Frameworks/CoreFoundation.framework/Versions/A/CoreFoundation (...)
	/System/Library/Frameworks/Security.framework/Versions/A/Security (...)
hanmoto v0.1.0.0 (<seven hex digits>)
```

Once the export commit is pushed to GitHub, write the lock file and rebuild without the override:

```bash
nix flake lock
git add flake.lock
nix build .#hanmoto
nix flake check
```

### Milestone 2

In `$TAP`:

```bash
nix build .#hanmoto-tarball
tar -tzf result/hanmoto-0.1.0.0-darwin-arm64.tar.gz
shasum -a 256 result/hanmoto-0.1.0.0-darwin-arm64.tar.gz
nix build .#hanmoto-tarball --rebuild
```

```text
./
./LICENSE
./bin/
./bin/hanmoto
./completions/
./completions/_hanmoto
./completions/hanmoto.bash
./completions/hanmoto.fish
<64 hex digits>  result/hanmoto-0.1.0.0-darwin-arm64.tar.gz
```

`--rebuild` builds the archive again and fails if the bytes differ; it must succeed silently. Then prove the archive stands alone by unpacking it somewhere temporary and running the executable from there. The count must be taken from an unpacked copy: run from inside the Nix store, the executable's own path would be counted. `grep -c` exits with status 1 when it prints `0`, which is the passing case here.

```bash
work=$(mktemp -d)
tar -xzf result/hanmoto-0.1.0.0-darwin-arm64.tar.gz -C "$work"
codesign --verify --verbose=2 "$work/bin/hanmoto"
DYLD_PRINT_LIBRARIES=1 "$work/bin/hanmoto" --version 2>&1 | grep -c /nix/store
head -1 "$work/completions/_hanmoto"
```

```text
<path>/bin/hanmoto: valid on disk
<path>/bin/hanmoto: satisfies its Designated Requirement
0
#compdef hanmoto
```

### Milestone 3

In `$TAP`:

```bash
brew search hanmoto
brew style Casks/hanmoto.rb
just rehearse hanmoto
```

`brew search` should show no official cask or formula with that name, and `brew style` should report no offenses. A successful rehearsal ends with lines equivalent to:

```text
==> Installing Cask hanmoto
==> Linking Binary 'hanmoto' to '/opt/homebrew/bin/hanmoto'
hanmoto v0.1.0.0 (<seven hex digits>)
quarantine attribute: absent
completions linked: bash zsh fish
==> Uninstalling Cask hanmoto
rehearsal passed
```

### Milestone 4

Only after the owner's go-ahead. In `$TAP`:

```bash
gh repo rename homebrew-tap --repo shinzui/shinzui-homebrew-tap --yes
git remote set-url origin https://github.com/shinzui/homebrew-tap.git
gh repo edit shinzui/homebrew-tap --visibility public --accept-visibility-change-consequences
just release hanmoto
git push origin HEAD
```

Then, as a user would:

```bash
brew install --cask shinzui/tap/hanmoto
"$(brew --prefix)/bin/hanmoto" --version
brew uninstall --cask shinzui/tap/hanmoto
```

Use the full path in the second command: on a machine that also has Nix, a different `hanmoto` may come first on the `PATH`.

### Milestone 5

With the certificate and credentials in place and `release.env` written:

```bash
security find-identity -v -p codesigning
just rehearse hanmoto
just release hanmoto
```

The first command must list a "Developer ID Application" identity. During the rehearsal, `xcrun notarytool` must report `status: Accepted`.


## Validation and Acceptance

Milestone 1 is accepted when `otool -L result/bin/hanmoto` lists no path outside `/usr/lib/` and `/System/Library/`, `./result/bin/hanmoto --version` prints a `hanmoto v...` line and exits 0, and `nix flake check` passes. To see that the check has teeth, temporarily remove one library from `staticLibraries` in `nix/tools.nix`: the build must then fail in `postInstall` naming the store dylib that came back.

Milestone 2 is accepted when the archive lists exactly the eight entries shown above, `nix build .#hanmoto-tarball --rebuild` succeeds, the unpacked executable passes `codesign --verify`, loads no library from `/nix/store` when run, and each of the three completion files is non-empty. On Apple Silicon an executable with a broken signature is killed at launch, which is why the signature check is part of acceptance even before real signing.

Milestone 3 is accepted when `just rehearse hanmoto` exits 0 having checked all of the following against a real Homebrew install: the cask installs from a download; `$(brew --prefix)/bin/hanmoto --version` prints the version; `xattr` on the staged executable shows no `com.apple.quarantine`; the three completion links exist under `$(brew --prefix)`; and after uninstall, `$(brew --prefix)/bin/hanmoto` is gone. `brew style Casks/hanmoto.rb` must report no offenses. Every finding in the `brew audit` output that the rehearsal prints must be resolved, except findings about code signing, which Milestone 5 resolves, and findings about the temporary local download address.

Milestone 4 is accepted when `brew install --cask shinzui/tap/hanmoto` succeeds on a Mac with no prior tap configuration and the installed executable prints its version. The strongest form of this check is a Mac without Nix; use one if available and say in Progress which kind of machine was used. The checksum of the downloaded release asset must equal the `sha256` in the cask.

Milestone 5 is accepted when, with the `postflight_steps` block removed, a rehearsal install leaves the quarantine attribute present on the staged executable (`xattr -p com.apple.quarantine` prints a value) and the executable still runs and exits 0. `codesign -dv --verbose=2` on it must show an `Authority=Developer ID Application: ...` line and the `runtime` flag. If the signed executable crashes at start under the hardened runtime, add an entitlements file and record the cause in Surprises & Discoveries.

The plan's purpose is met when Milestones 1 through 4 are accepted. The plan is complete only when Milestone 5 is accepted too, or the owner decides to drop it and that is recorded in the Decision Log.

Not required by this plan, and not to be added without a scope decision: Linux builds, Intel Macs, onboarding other tools, and automated releases from CI.


## Idempotence and Recovery

Every Nix build can be repeated freely; identical inputs give identical outputs. `scripts/rehearse` must be safe to run repeatedly and after a failed run: it removes any leftover `shinzui/rehearsal` tap and cask at start as well as at exit, and stops only the server process whose ID it recorded.

`scripts/release` refuses to run when the release tag already exists, so a second run cannot overwrite a published archive. If it fails after creating the GitHub release but before the checksum comparison, inspect the release; if the asset is wrong, delete that release and its tag with `gh release delete <tag> --cleanup-tag` and run again. This is acceptable only before the cask pointing at it has been pushed. Once users can install a version, fix problems by releasing a new version.

The repository rename and the visibility change in Milestone 4 are reversible in GitHub's settings, but a public repository may have been cloned or indexed in the meantime, so treat publication as permanent. GitHub redirects the old repository URL after a rename, so existing clones keep working.

If a new revision of a tool breaks the static link, the last good revision is still recorded in this repository's Git history of `flake.lock`; restore it with `git checkout <commit> -- flake.lock`.


## Interfaces and Dependencies

A tool's flake must export `packages.aarch64-darwin.<tool>-cli-package`: an overridable Haskell package derivation, with a `version` attribute, that builds the executable. Its `inputs.nixpkgs` must be the nixpkgs it builds with.

`nix/static-executable.nix` in this repository defines:

```nix
mkStaticDarwinExecutable :: {
  pkgs,               # the tool's package collection for aarch64-darwin
  package,            # overridable Haskell package derivation
  executable,         # file name under bin/
  staticLibraries,    # pkgsStatic -> list of derivations providing lib/*.a
  pkgConfigModules,   # list of pkg-config module names, may be empty
} -> derivation       # has bin/<executable>; build fails unless self-contained
```

`nix/tools.nix` maps a tool name to those arguments plus `license`. The flake exposes, for each tool, `packages.aarch64-darwin.<tool>`, `<tool>-dist` and `<tool>-tarball`, and `checks.aarch64-darwin.<tool>-self-contained`.

A release archive is named `<tool>-<version>-darwin-arm64.tar.gz` and contains `bin/<executable>`, `completions/<executable>.bash`, `completions/_<executable>`, `completions/<executable>.fish` and `LICENSE` at its top level, with no enclosing directory. It is published as an asset of the GitHub release tagged `<tool>-v<version>` in `shinzui/homebrew-tap`. The cask `Casks/<token>.rb` refers to exactly that URL.

External dependencies whose behavior matters: Nix with flakes; the nixpkgs revision pinned by each tool, for `pkgsStatic` and `haskell.lib.compose.overrideCabal`; Homebrew 7.0 or later, for `postflight_steps` and tap trust; the GitHub CLI for releases; and, in Milestone 5, Apple's `codesign` and `notarytool`.
