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
  revisions:
    - model: "claude-opus-5-6"
      harness: "claude-code"
      at: 2026-12-30T19:40:58Z
      mode: "update"
      note: "mori-lite first, hanmoto second; facts re-verified, failing steps corrected, GMP license question raised"
    - model: "claude-opus-5-6"
      harness: "claude-code"
      at: 2026-12-30T19:48:40Z
      mode: "implement"
      note: "Milestones 1 to 3 implemented and accepted for mori-lite"
---

# Distribute self-contained CLI binaries through a Homebrew tap

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.
If durable project context changes, update or create ADRs in docs/adr/ in the same change.
Record friction met while implementing in the friction-log bundle as it occurs (see FRICTION.md).


## Purpose / Big Picture

After this plan, someone with an Apple Silicon Mac and Homebrew, and without Nix, can install the `mori-lite` command-line tool with one command and run it:

```bash
brew install --cask shinzui/tap/mori-lite
mori-lite --version
```

The same then works for a second tool, `hanmoto`.

Today that is impossible. Both tools are built with Nix, and the resulting executables load libraries from `/nix/store`, a directory that exists only on machines with Nix installed. On any other Mac they fail at launch. There is also no Homebrew tap.

This plan delivers two things in this repository. The first is a build that produces a self-contained executable, meaning one that loads only libraries shipped with macOS. The second is the Homebrew tap itself: a cask (Homebrew's package definition for prebuilt software) for each tool, the tooling that builds a release archive and publishes it as a GitHub release of this repository, and a rehearsal that proves an install works before anything is published.

`mori-lite` goes first because work in its own project waits on an install without Nix: `mori://shinzui/mori/plans/289-install-mori-lite-and-onboard-the-team-on-the-shared-registry` (its Milestone 1) and `mori://shinzui/mori/plans/302-migrate-the-shared-registry-from-legacy-tokens-to-shomei-and-en-with-a-team-pilot` (its M2). `hanmoto` follows and proves that adding a tool needs no new machinery: everything specific to one tool lives in three small places (one flake input, one registry entry, one cask file).

The scope is macOS on Apple Silicon. Linux is out of scope. Code signing is staged: releases start unsigned with a workaround in the cask, and a final milestone replaces the workaround with proper signing once the owner has an Apple developer account.


## Progress

- [x] Milestone 1 (2026-12-30): `nix build .#mori-lite` in this repository produces a `mori-lite` executable whose `otool -L` output lists only paths under `/usr/lib/` and `/System/Library/`, and which prints its version. Evidence: `otool -L` lists five system libraries, `--version` prints `mori-lite 9.0.0.0`, and `nix flake check` passes. With `s.zlib` removed in a scratch copy the build fails and names the store's `libz.dylib`.
- [x] Milestone 2 (2026-12-30): `nix build .#mori-lite-tarball` produces a reproducible `mori-lite-<version>-darwin-arm64.tar.gz` holding the executable, three shell-completion scripts, the license and the third-party licenses, and the unpacked executable runs with all access to `/nix` denied. Evidence, repeated after the license notices were added: the archive has the nine expected entries, `--rebuild` succeeds, and `codesign --verify` and the run without `/nix` pass. Its SHA-256 is `2ee009ddeffba198077275391c476fe1fec206c86b75432830a589e8a17df99e`. The executable inside is the one accepted before the notices were added, SHA-256 `da76ad4294f52e140bde7130706af66d63fbb6bebc36420366ff250545881c63`.
- [x] Milestone 3 (2026-12-30): `Casks/mori-lite.rb` installs, runs and uninstalls through an isolated Homebrew (`just rehearse mori-lite`), and `brew style` and `brew audit` report nothing. Evidence: `just rehearse mori-lite` ends with `rehearsal passed`, and `just check` passes. The installed Homebrew's taps and developer mode were unchanged. A rehearsal with a deliberately wrong checksum fails and leaves no tap, cask or server behind.
- [x] Milestone 4 (2026-12-30): the GitHub repository is renamed `homebrew-tap` and public, release `mori-lite-v<version>` carries the tarball, and `brew install --cask shinzui/tap/mori-lite` works from GitHub. Evidence: the owner confirmed publication in the session. Release <https://github.com/shinzui/homebrew-tap/releases/tag/mori-lite-v9.0.0.0> names commit `a0110ec`, and the downloaded asset has the checksum in the cask. `brew install --cask shinzui/tap/mori-lite` worked on the owner's Mac with no prior `shinzui/tap`; that Mac has Nix, but the installed executable also ran with `/nix` denied. A Mac without Nix has not been tried.
- [ ] Milestone 5 (publishing needs the owner's go-ahead): `hanmoto` is distributed the same way, and `brew install --cask shinzui/tap/hanmoto` works from GitHub.
- [ ] Milestone 6 (blocked until the owner enrolls in the Apple Developer Program): releases are signed with a Developer ID and notarized, and the casks no longer remove the quarantine attribute.

Next is Milestone 5, `hanmoto`, which the owner has not yet asked to start.

Before publication on 2026-12-30, gitleaks found nothing in the Git history, and a search found no local paths or internal host names. `scripts/release` was first tested against a local Git remote with stand-ins for `gh` and `curl`.

The session working on the mori-lite release tested the executable on 2026-12-30 on the owner's Mac, which has Nix. Browser login worked and saved credentials in the Keychain. With `/nix` denied, `whoami`, `sync`, `search`, `show`, `bind` and resolving a `mori://` link worked. Session refresh, logout and a Mac without Nix are untested.

Open question for the owner, before hanmoto is published in Milestone 5: does the choice of static GMP made for `mori-lite` apply to `hanmoto` too? Recommended: yes, because hanmoto's source is public.


## Surprises & Discoveries

- `brew style` cannot run in the Homebrew installed on the owner's machine. That Homebrew is managed by Nix and read-only, and the command fails with `Permission denied` when it tries to install its style-checking gems. `brew tap-new` also switches on Homebrew's developer mode and leaves it on. Both led to the isolated Homebrew used in Milestone 3. (2026-12-30)
- The cask as first written failed `brew style` with two `Cask/StanzaOrder` offenses: `depends_on arch:` must come before `depends_on :macos`. (2026-12-30)
- Port 8765, which the rehearsal was going to use, was already taken by an unrelated program on the owner's machine, and Homebrew downloaded that program's reply instead of the archive. The rehearsal now asks the system for a free port. (2026-12-30)
- `brew audit` refuses to load a cask from an untrusted tap. Installing the cask by its fully qualified name trusts it, so the audit must run after the install. (2026-12-30)
- `mori-types`, a library compiled into `mori-lite`, has changed on mori's `master` since tag `v9.0.0.0`, although `mori-lite` itself has not. A build from `master` would therefore not be version 9.0.0.0. (2026-12-30)


## Decision Log

- Decision: Ship macOS on Apple Silicon (`aarch64-darwin`) only. Linux is a separate future plan.
  Rationale: Owner's decision on 2026-12-17. A static Linux executable needs every Haskell dependency compiled against a different C library (musl), and the shared Haskell package set rejects any package scope whose compiler or dependencies differ from its pinned ones (see Context and Orientation). The file names and cask layout below leave room for Linux later.
  Date: 2026-12-17

- Decision: Make the executable self-contained by relinking only the final executable against static archives of its C libraries, instead of building a fully static Haskell package set with `pkgsStatic`.
  Rationale: On macOS a Haskell executable already contains its Haskell libraries; only five C libraries are loaded at run time. Replacing those five at the last link step leaves the validated compiler and dependency builds untouched and rebuilds one package. A `pkgsStatic` package set was tried by evaluation and is rejected by the shared toolchain with `mkRuntimePackageSet: nixpkgs does not match the retained runtime toolchain`. The relinking approach was then built as a throwaway experiment against hanmoto revision `3261984` and produced an executable that loads only system libraries (evidence in Context and Orientation).
  Date: 2026-12-17

- Decision: Release tooling lives in this repository and consumes each tool's flake as an input. A tool's own repository changes by one line: it exports its overridable Haskell package.
  Amended 2026-12-30: a tool that already exports an overridable package needs no change at all. `mori-lite` is one; `hanmoto` still needs the export.
  Rationale: hanmoto's existing `packages.hanmoto` output is only the `bin` output of a derivation and has no `.override`, so it cannot be relinked from outside. The tool's `flake.nix` is generated by a template manager and cannot gain new inputs by hand, so the helper cannot be pulled into the tool. Keeping the tooling here puts every release concern in one place, and this repository's `flake.lock` then records exactly which source revision produced each release.
  Date: 2026-12-17

- Decision: Release archives are GitHub release assets of this repository, one release per tool version, tagged `<token>-v<version>`. A published release is never replaced.
  Rationale: A tool's source repository can stay private while its archives are public, as is the case for `mori-lite`. hanmoto's repository has since become public, but one release location for every tool keeps the tooling uniform. Homebrew caches downloads by version, so changing an archive under an existing version would leave users with a checksum mismatch.
  Date: 2026-12-17

- Decision: Rename the GitHub repository from `shinzui-homebrew-tap` to `homebrew-tap`.
  Rationale: Owner's decision on 2026-12-17. Homebrew resolves the short name `shinzui/tap` only to a GitHub repository named `shinzui/homebrew-tap`. With any other name users must first run `brew tap` with a full URL.
  Date: 2026-12-17

- Decision: Release unsigned first, with a cask step that removes the quarantine attribute; replace it with Developer ID signing and notarization in the last milestone (now Milestone 6).
  Rationale: Owner's decision on 2026-12-17. The owner has no Apple signing identity yet, and the workaround lets the whole pipeline be proven now. The workaround is a bypass that Homebrew and Apple may stop honoring, so it is temporary.
  Date: 2026-12-17

- Decision: Ship shell completions as files generated at build time, not with the cask's `generate_completions_from_executable`.
  Rationale: The executable's completion flags differ per shell (`--bash-completion-script`, `--zsh-completion-script`, `--fish-completion-script`), which the cask helper handles awkwardly, and pre-generated files need no code to run at install time.
  Date: 2026-12-17

- Decision: Distribute `mori-lite` first and `hanmoto` second, each as its own milestone.
  Rationale: Owner's request on 2026-12-30, relayed by the session working on the mori-lite release. Two mori plans wait on an install without Nix. `mori-lite` is also the simpler case: four static libraries, no `libpq`, and no change in its own repository.
  Date: 2026-12-30

- Decision: Each tool's flake input names a release tag, or a commit whose shipped source is identical to that tag.
  Rationale: An input that follows the default branch would put unreleased code in an archive labelled with a released version. This has already become possible for `mori-lite` (see Surprises & Discoveries).
  Date: 2026-12-30

- Decision: Rehearse, style-check and audit casks in a private Homebrew clone under the user's cache directory, not in the Homebrew installed on the machine.
  Rationale: The installed one cannot run `brew style`, and a rehearsal there would change the owner's developer mode, taps and trust list. The clone is the real Homebrew at a pinned version. Its only relevant difference is its prefix; the standard prefix is covered by the install from GitHub in Milestone 4.
  Date: 2026-12-30

- Decision: `scripts/release` pushes the release tag before it creates the GitHub release, and the branch is pushed last.
  Rationale: `gh release create` puts a missing tag on the latest commit of the remote default branch, which would not yet contain the cask and lock file of the release. Pushing the tag first makes it name the right commit, and pushing the branch last means users never see a cask whose archive does not exist.
  Date: 2026-12-30

- Decision: Link GMP statically into `mori-lite` and ship a single executable, not a separate `libgmp` dylib.
  Rationale: Owner's decision on 2026-12-30, relayed by the session working on the mori-lite release. The owner prefers a single file and accepts a small licensing risk: the mori source is private, so users cannot relink the program with their own GMP. The decision does not cover `hanmoto`.
  Date: 2026-12-30

- Decision: Ship the licenses of everything linked into a tool in one file, `THIRD-PARTY-LICENSES`, generated from the sources the tool was built from.
  Rationale: Owner's decision on 2026-12-30, relayed by the session working on the mori-lite release. Generating the file keeps it correct when dependencies change, and the build fails if a component has no license text. For `mori-lite` it covers four C libraries, the compiler's libraries and 137 Haskell packages. The list can include a package that ended up unused, which is harmless.
  Date: 2026-12-30


## Outcomes & Retrospective

(To be filled during and after implementation.)


## Context and Orientation

### This repository today

Before this plan's first milestone, the repository held only scaffolding: `.seihou/` (state of the owner's template manager, do not edit by hand), `agents/skills/` (the plan tooling this document was created with), `.gitignore`, and this plan under `docs/plans/`. Its GitHub name was `shinzui/shinzui-homebrew-tap` and it was private; since Milestone 4 it is the public repository `shinzui/homebrew-tap`. `docs/adr/` does not exist, so there are no local Architecture Decision Records to consult.

Files in other repositories are named below by the owning project's canonical Mori URI (Mori is the owner's project registry) plus a project-relative path, because artifact-level URIs for individual files are pending. To find a local checkout, run `mori path mori://shinzui/mori` or `mori path mori://shinzui/hanmoto`.

### Vocabulary

Homebrew is the macOS package manager whose command is `brew`. A tap is a Git repository of package definitions that Homebrew can add as a source. A cask is one package definition for prebuilt software, a Ruby file under `Casks/`; its name is called the token. The Caskroom is the directory where Homebrew unpacks casks, and a cask's staged path is `$(brew --caskroom)/<token>/<version>`.

The quarantine attribute (`com.apple.quarantine`) is a marker macOS puts on downloaded files. Gatekeeper is the macOS check that refuses to run a quarantined executable unless it is signed with a Developer ID (a certificate Apple issues to paying developers) and notarized (uploaded to Apple for an automated scan).

Nix is the build system the tools use. A flake is a Nix project with a `flake.nix` declaring inputs (other flakes, pinned in `flake.lock`) and outputs (things `nix build` can produce). A derivation is one build recipe. The Nix store, `/nix/store`, is where all build results live. `pkgsStatic` is the variant of the Nix package collection whose libraries are built as static archives.

A dylib is a macOS shared library, loaded when a program starts. A static archive (a `.a` file) is a library whose code the linker copies into the executable, so nothing is loaded later. `otool -L <file>` lists the dylibs an executable loads. In this plan, self-contained means that list contains only paths under `/usr/lib/` and `/System/Library/`, which exist on every Mac.

### How mori-lite is built

`mori-lite` is an executable of the project `mori://shinzui/mori`, whose GitHub repository `shinzui/mori` is private. It is a read-only client for a shared registry of projects. Its latest release is `9.0.0.0`, tag `v9.0.0.0` (commit `6baa77bc`), licensed under Apache-2.0 with the `LICENSE` file at the repository root. `mori-lite --version` prints `mori-lite 9.0.0.0`.

The project's `flake.module.nix` defines `packages.mori-lite` as the Haskell package passed through `justStaticExecutables`, plus a `postInstall` step that removes a store reference. Despite its name, `justStaticExecutables` links only Haskell libraries statically. The output still has `.override`, so the Haskell helper `overrideCabal` can be applied to it from another flake. No change in the mori repository is needed. The helper in Milestone 1 must add to the existing `postInstall`, not replace it.

An ordinary build loads `libgmp`, `libffi`, `libiconv` and `libz` from `/nix/store`. The first three come from the Haskell compiler's own base libraries and `libz` from the Haskell `zlib` package. At run time the tool calls `git` to clone and `open` to start a browser; both are found through the `PATH`.

The release `v9.0.0.0` in the mori repository already carries an archive named `mori-lite-9.0.0.0-aarch64-darwin.tar.gz`, built by that repository's `just release-lite`. Its executable runs only where Nix is installed. It is not the archive this plan produces.

### How hanmoto is built

The project is `mori://shinzui/hanmoto`, whose GitHub repository is public. Its command-line tool is the executable `hanmoto` of the Haskell package `mori://shinzui/hanmoto/packages/hanmoto-client`. Version `0.1.0.0` was released on 2026-12-28 with tag `v0.1.0.0` (commit `5beb121`), under BSD-3-Clause. Running it with `--version` prints a line such as `hanmoto v0.1.0.0 (3261984)`, where the suffix is the source revision.

Its `flake.nix` is generated and must not be edited. Project-specific wiring lives in `flake.module.nix`, which is hand-maintained. There, `config.haskellProject.applicationScope` is the project's Haskell package set, and `packages.hanmoto` is defined as the `bin` output of `applicationScope.hanmoto-client`. That output has `overrideAttrs` but no `override`, so `overrideCabal` cannot be applied to it from another flake. The package itself, `applicationScope.hanmoto-client`, is overridable but is not exported.

An ordinary build loads the same four store libraries as `mori-lite` plus `libpq` (the PostgreSQL client library), which comes from a database dependency.

Both executables use the `optparse-applicative` library, which gives every such program three hidden flags that print a completion script: `--bash-completion-script NAME`, `--zsh-completion-script NAME` and `--fish-completion-script NAME`. Passing the bare name of the tool yields scripts that work wherever the tool is on the `PATH`.

### Why not a fully static package set

The tools' Haskell package sets come from `mori://shinzui/haskell-nix`, which calls it a retained runtime: a pinned compiler and pinned builds of every shared dependency, so that all the owner's projects share one set of build results. Its `lib/mkRuntimePackageSet.nix` enforces this. The `check` function throws unless the package collection's compiler and standard environment match the pinned ones, and `validateApplicationScope` throws if a package scope changes the compiler or any runtime-owned package. Building hanmoto's scope from `pkgsStatic` was tried by evaluation on 2026-12-17 and fails with:

```text
error: mkRuntimePackageSet: nixpkgs does not match the retained runtime toolchain
```

The reasoning behind the guard is recorded in that project's `docs/adr/7-compose-applications-on-retained-keiro-runtime-baselines.md` and `docs/adr/4-consumer-overlays-define-only-their-own-packages.md`. Those records are not registered with Mori as a bundle, so they have no `ADR-N` handle; the artifact-level URI is pending. The part that matters here: a project may freely change its own packages, but never the compiler or a shared dependency. This plan stays inside that rule by changing only how each tool's own executable is linked.

### What was verified while writing this plan

On 2026-12-30 the code shown in this plan for Milestones 1 to 3 was run in a scratch directory. `mori-lite` was built from tag `v9.0.0.0`, and `hanmoto` from commit `bbff67b` plus the export described in Milestone 5. hanmoto was read from a local checkout through `--override-input`; mori-lite was built both that way and from GitHub, with the same archive checksum. The results for both tools:

The executable loads only system libraries. For `mori-lite`, `otool -L` lists `libSystem`, `libobjc`, `CoreFoundation`, `LocalAuthentication` and `Security`. `codesign --verify` accepts the file.

The unpacked executable prints its version while a macOS sandbox denies every read under `/nix`. An ordinary build of `mori-lite` fails under the same rule because it cannot load `libz`, so the check detects the problem it is meant to detect.

The archive, at that time without third-party licenses, held eight entries and rebuilt to identical bytes. It is about 19 MB for `mori-lite` and 29 MB for `hanmoto`.

The cask installs, links its executable and completions, and uninstalls in an isolated Homebrew 7.0.24. With the `postflight_steps` block the installed executable has no quarantine attribute; with the block removed, the attribute is present. The block is therefore both necessary and effective.

The static archives are cheap. In the nixpkgs revision hanmoto pins, `pkgsStatic.gmp`, `pkgsStatic.libiconv`, `pkgsStatic.zlib` and `pkgsStatic.openssl` for `aarch64-darwin` are downloaded prebuilt, and `pkgsStatic.libffi` and `pkgsStatic.libpq` are small local builds.

Only hanmoto needs `libpq`, and it needs two workarounds. `pkgsStatic.libpq` depends on `pkgsStatic.tzdata`, whose build fails on `aarch64-darwin` with `make: *** [Makefile:1006: now.ck] Error 1`. Time-zone data is plain data, so `pkgsStatic.libpq.override { tzdata = pkgs.tzdata; }` avoids it. A static `libpq` also needs its own dependencies on the link line; `pkg-config --static --libs-only-l libpq` reports them as `-lpq -lpgcommon -lpgport -lssl -lm -lssl -lcrypto`.

Three things look alarming and are not. Lines beginning `<built-in>:1:10: error:` in the hanmoto build log are compiler warnings about the letter case of an include path. A `-Wmissed-extra-shared-lib` warning mentioning `dlopen(libHS...dylib)` is a consequence of turning shared libraries off for one package. Searching the executable for the text `/nix/store` finds matches, because libraries embed the paths they were built with; those are strings, not loaded libraries, so judge by `otool -L` and the sandbox check.

Not covered: publishing, a real Mac without Nix, and signing in or syncing with the relinked `mori-lite`. The session that asked for `mori-lite` reports that its own relinked build, made from mori's `master`, completed an HTTPS request under the same sandbox.

### The GMP license question

GMP, the big-number library that the Haskell compiler uses, is licensed under the LGPL version 3 or the GPL version 2. Linking it statically into a distributed executable obliges the distributor to let recipients relink the program with a modified GMP. For `hanmoto` the public source largely answers that. For `mori-lite` it does not, because the source is private. This is a reading of the license, not legal advice, and the owner decides.

The owner decided on 2026-12-30 to link GMP statically into `mori-lite` and ship a single executable, knowing of this risk. The code in this plan already does that. The decision covers `mori-lite` only; ask the owner before publishing `hanmoto`.

The alternative that was not chosen is recorded in case the decision is revisited: leave only GMP dynamic and ship `libgmp.10.dylib` in the archive under `lib/`, where a user can replace it. This was tried on 2026-12-30 with `mori-lite`: the reference was rewritten to `@executable_path/../lib/libgmp.10.dylib`, both files were signed again, and the executable ran through a symbolic link, as Homebrew installs it, with `/nix` denied. The end of Milestone 1 in Plan of Work describes the general procedure.

The other linked libraries and the Haskell dependencies have permissive licenses that ask for their notices to accompany binaries, and the GMP licenses ask for their text to be included. The archive therefore carries `THIRD-PARTY-LICENSES` beside `LICENSE`; Milestone 2 describes how it is made.

### Homebrew facts this plan relies on

These were read from Homebrew's documentation in December 2026, when the current release was 7.0. The pages are <https://docs.brew.sh/Cask-Cookbook>, <https://docs.brew.sh/Taps>, <https://docs.brew.sh/Tap-Trust> and <https://docs.brew.sh/Homebrew-Package-Policies>.

Homebrew resolves `brew tap shinzui/tap` to the GitHub repository `shinzui/homebrew-tap`, and casks live in a top-level `Casks/` directory. Third-party taps need explicit trust; installing by fully qualified name, `brew install --cask shinzui/tap/mori-lite`, trusts just that cask. Cask tokens are global across taps, so a token must not clash with an official cask or formula.

Homebrew sets the quarantine attribute on everything a cask downloads, and the old `--no-quarantine` flag no longer exists. An archive is unpacked into the staged path without removing any top-level directory, and `binary "bin/mori-lite"` links that file into `$(brew --prefix)/bin`. The stanzas `bash_completion`, `zsh_completion` and `fish_completion` link completion files the same way.

Code that runs after install is written as a `postflight_steps` block. Such a block may contain only a fixed set of step calls with literal arguments; the `run` step executes a program, `on_macos do ... end` guards steps, and the staged path is written as the token `{{staged_path}}` (Ruby interpolation such as `#{staged_path}` is rejected). The older free-form `postflight do ... end` block is deprecated. The steps run in a sandbox that may write to the Caskroom, which is all this plan needs.

Installing a cask from a file path is disabled, so a cask can only be tested through a tap. `brew tap-new <user>/<name>` creates a local tap for that purpose.

### Environment this plan assumes

An Apple Silicon Mac with Nix (flakes enabled), Homebrew 7.0 or later, `python3`, the GitHub CLI `gh` authenticated as the repository owner, `bun` (for the plan scripts under `agents/skills/`), and `just` (a command runner). Because `shinzui/mori` is private, Nix needs a GitHub token to fetch it: `nix config show access-tokens` must list `github.com`.

On the owner's machine Homebrew is installed through nix-homebrew. It reports its version as `>=4.3.0 (shallow or no git repository)`, but it is 7.0.4 and supports `postflight_steps`. Its own files are read-only, while its taps are mutable, so `brew tap` and `brew install --cask` work normally and `brew style` does not.


## Plan of Work

### Milestone 1: a self-contained executable

At the end of this milestone, `nix build .#mori-lite` in this repository yields `result/bin/mori-lite`, and that file loads nothing from `/nix/store`. All the work is in this repository.

Create four files. `flake.nix` declares one input per distributed tool. Tool inputs do not follow one another, so each tool is built with exactly the toolchain it pins for itself:

```nix
{
  description = "Homebrew tap and release tooling for shinzui's command-line tools";

  inputs = {
    mori.url = "github:shinzui/mori/v9.0.0.0";
    # Tooling for this repository's own dev shell reuses a nixpkgs already in the graph.
    nixpkgs.follows = "mori/nixpkgs";
  };

  outputs = inputs: import ./nix/outputs.nix { inherit inputs; };
}
```

`nix/tools.nix` is the registry, one entry per tool. Everything specific to a tool's build is here:

```nix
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
```

`nix/static-executable.nix` is the reusable function `mkStaticDarwinExecutable`. It returns the package rebuilt so that its executable is self-contained. This version was built for both tools:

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

`nix/outputs.nix` turns the registry into flake outputs for `aarch64-darwin`. `checks.<tool>-self-contained` points at the same derivation as `packages.<tool>`, so `nix flake check` enforces the property. The file also wires in `nix/dist.nix` from Milestone 2; write both before building:

```nix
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
```

A later revision of a tool, or another tool, may bring a C library that has no usable static archive or whose license argues against static linking. In that case keep the approach for the others, leave that one library dynamic, extend the allowed list in the check for exactly that library, record which and why in Surprises & Discoveries, and ship its dylib in the archive under `lib/`. Rewrite the executable's reference to `@executable_path/../lib/<name>` with `install_name_tool`, then sign both files again with `codesign --force --sign -`, because the rewrite invalidates their signatures. Record the change of archive layout in the Decision Log, because the cask and the signing step in Milestone 6 must then cover the extra file.

### Milestone 2: a reproducible release archive

At the end of this milestone, `nix build .#mori-lite-tarball` yields `result/mori-lite-9.0.0.0-darwin-arm64.tar.gz`, and building it twice gives the same bytes.

`nix/dist.nix` builds the release tree, exposed as `packages.<tool>-dist`, and from it the archive, exposed as `packages.<tool>-tarball`. The archive uses fixed metadata so that it is reproducible:

```nix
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
```

`nix/notices.nix` and `nix/notices.py` build `THIRD-PARTY-LICENSES`. The first lists the components: the tool's `staticLibraries`, the compiler, and every Haskell package the tool depends on, directly or not, except packages from the tool's own repository, which its `LICENSE` covers. The second reads each component's source and prints its license files, or, for a component that has none (Apple's libiconv), the copyright comments in its C sources. It skips tests, documentation and other files that are never linked, and fails if a component has no license text.

The `--mode` option matters: files in the Nix store are read-only, and the cask later needs to change an attribute on the unpacked executable. The version comes from the Haskell package's `version` attribute, which is the version in the tool's `.cabal` file.

Also add a `justfile` with the recipes `build`, `tarball` and `rehearse`, each taking a tool name (Milestone 4 adds `release`), and a `check` recipe that runs `nix flake check`, `shellcheck` on the scripts and, once casks exist, `scripts/rehearsal-brew style Casks` (Milestone 3). Add `result`, `result-*`, `dist/` and `release.env` to `.gitignore`.

### Milestone 3: the cask and an isolated rehearsal

At the end of this milestone the cask exists and has been installed by a real `brew` from a real download, without publishing anything and without touching the Homebrew installed on the machine.

Create `Casks/mori-lite.rb`:

```ruby
cask "mori-lite" do
  version "9.0.0.0"
  sha256 "<sha256 of the Milestone 2 tarball>"

  url "https://github.com/shinzui/homebrew-tap/releases/download/mori-lite-v#{version}/mori-lite-#{version}-darwin-arm64.tar.gz"
  name "Mori Lite"
  desc "Read-only client for a shared Mori registry"
  homepage "https://github.com/shinzui/homebrew-tap"

  depends_on arch: :arm64
  depends_on :macos

  binary "bin/mori-lite"
  bash_completion "completions/mori-lite.bash"
  zsh_completion "completions/_mori-lite"
  fish_completion "completions/mori-lite.fish"

  # Temporary: releases are not yet signed and notarized. Remove in Milestone 6.
  postflight_steps do
    on_macos do
      run "/usr/bin/xattr", args: ["-dr", "com.apple.quarantine", "{{staged_path}}"]
    end
  end
end
```

The homepage points at this repository because mori's own repository is private. `brew search mori-lite` showed no clash on 2026-12-30. If an official cask or formula takes the name before publication, use the token `shinzui-mori-lite` and the file `Casks/shinzui-mori-lite.rb`, and keep the release tag prefix `mori-lite-v`.

Because the archive is reproducible, the checksum computed now is the checksum of the archive that Milestone 4 will upload, as long as `flake.lock` and the files under `nix/` do not change in between. Compute it from a build without `--override-input`.

Write `scripts/rehearsal-brew`, which runs a private Homebrew that shares nothing with the installed one. Its first run downloads Homebrew and its style-checking gems, which took under a minute:

```bash
#!/usr/bin/env bash
# Run a private Homebrew that shares nothing with the one installed on this Mac.
set -euo pipefail
version=7.0.24
root=${XDG_CACHE_HOME:-$HOME/.cache}/homebrew-tap-rehearsal
clone=$root/brew-$version
if [ ! -x "$clone/bin/brew" ]; then
  git clone --quiet --depth 1 --branch "$version" https://github.com/Homebrew/brew "$clone"
fi
mkdir -p "$root"/{config,cache,logs,tmp}
export XDG_CONFIG_HOME=$root/config HOMEBREW_CACHE=$root/cache
export HOMEBREW_LOGS=$root/logs HOMEBREW_TEMP=$root/tmp
export HOMEBREW_NO_ANALYTICS=1 HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_ENV_HINTS=1
exec "$clone/bin/brew" "$@"
```

Write `scripts/rehearse`, a Bash script taking a tool name, which uses only `scripts/rehearsal-brew` as its `brew`. It builds the tarball and serves its directory with Python's `http.server` on `127.0.0.1`, binding to port 0 so that the system picks a free port, and reads the chosen port from the server's output. It records the server's process ID and stops exactly that process on exit. It creates a throwaway tap with `tap-new --no-git shinzui/rehearsal`, copies the real cask into it with only the address in the `url` line replaced by the local one (the file name must keep its `#{version}`, or the audit reports the URL as unversioned), and installs it with `install --cask shinzui/rehearsal/<token>`. It then runs the assertions listed under Validation and Acceptance, runs `audit --cask --strict shinzui/rehearsal/<token>` (after the install, which is what makes the cask trusted), uninstalls the cask and removes the throwaway tap. It must clean up on failure as well as success. Homebrew accepts a plain-HTTP download from the local address.

The rehearsal is the early integration check for this plan: it exercises the whole path from Nix build to Homebrew install, including the quarantine handling, before the repository is public.

### Milestone 4: publish mori-lite

This milestone changes what the public can see: it renames a repository, makes it public, and publishes a binary built from a private repository. Do not start it without the owner's explicit confirmation in the current session, even if earlier milestones were authorized.

Before anything is made public, review what will be exposed: the whole Git history, this plan, `flake.lock` (which names the private mori repository and its revision), the cask, the scripts, and the text embedded in the executable. Confirm nothing in them is secret or internal.

Then rename the GitHub repository to `homebrew-tap`, point the local `origin` remote at the new URL, and change `git.repoName` in `.seihou/config.dhall` to `homebrew-tap` so the template manager's record matches. Make the repository public.

Write `scripts/release` and a `release` recipe in the `justfile` that runs it. The script takes a tool name and refuses to run if the working tree is dirty or if the tag `<token>-v<version>` already exists locally or on GitHub. It builds the tarball and checks that the cask's `version` and `sha256` match it, rewriting those two lines and stopping for a commit if they do not. It then creates the tag on the current commit, pushes only that tag, and creates the GitHub release with `gh release create --verify-tag` and the tarball attached. Finally it downloads the published asset and compares its checksum with the cask's. Push the branch only after that, then install from GitHub as a user would.

Write `README.md` covering how to install a tool, how a release is made, and how to add another tool: make sure its flake exports an overridable package, add a flake input at a release tag and a `nix/tools.nix` entry, add a cask, rehearse, release.

When the install works, tell the owner that these follow-ups in `mori://shinzui/mori` are now possible. They belong to that repository and are not part of this plan's acceptance: retire or redirect `just release-lite`, whose archive runs only with Nix; add the `brew` command to `docs/user/lite.md`, which still names Nix as the only supported install; and use the install evidence in the two waiting plans named in Purpose.

### Milestone 5: add hanmoto

At the end of this milestone the second tool is installable, and only an input, a registry entry and a cask were added here.

Start in `mori://shinzui/hanmoto`. In `flake.module.nix`, add one entry to the `packages` attribute set that exports the whole Haskell package, next to the existing `hanmoto` entry:

```nix
# The whole overridable Haskell package, for release tooling that relinks the
# executable. `hanmoto` above is only its `bin` output and cannot be overridden.
hanmoto-cli-package = config.haskellProject.applicationScope.hanmoto-client;
```

Other work may be in progress in that repository, so stage only that file by name when committing. Pushing the commit needs the owner's approval; until then, build with `--override-input`.

Tag `v0.1.0.0` does not contain the export. Version `0.1.0.0` may still be shipped from the export commit if the source that goes into the executable is unchanged since the tag; Concrete Steps shows the check. If it has changed, a new hanmoto release that contains the export is needed first, and the input then names that tag.

In this repository, add the input `hanmoto.url = "github:shinzui/hanmoto/<full commit or tag>";` and this entry in `nix/tools.nix`:

```nix
hanmoto = rec {
  source = inputs.hanmoto;
  pkgs = import source.inputs.nixpkgs { inherit system; };
  package = source.packages.${system}.hanmoto-cli-package;
  executable = "hanmoto";
  staticLibraries = s: [
    s.gmp
    s.libffi
    s.libiconv
    s.zlib
    s.openssl
    # The static tzdata build fails on aarch64-darwin; the data is the same.
    (s.libpq.override { tzdata = pkgs.tzdata; })
  ];
  pkgConfigModules = [ "libpq" ];
  license = source + "/LICENSE";
};
```

Create `Casks/hanmoto.rb` from the mori-lite cask, replacing the tool name throughout, with version `0.1.0.0`, name `Hanmoto`, description `Versioned publication of agent- and human-authored HTML`, and homepage `https://github.com/shinzui/hanmoto`. Rehearse it. Then, once the owner has confirmed how `hanmoto` links GMP and has given the go-ahead to publish, release it as in Milestone 4.

### Milestone 6: Developer ID signing and notarization

This milestone cannot start until the owner has enrolled in the Apple Developer Program, created a "Developer ID Application" certificate in the login keychain, and stored notarization credentials with `xcrun notarytool store-credentials`. On 2026-12-30 the machine had no signing identity. Until then the milestone stays unchecked in Progress and the plan stays open.

Extend `scripts/release` and `scripts/rehearse` so that when `release.env` (untracked) defines `CODESIGN_IDENTITY` and `NOTARY_PROFILE`, they take the `<tool>-dist` tree instead of the Nix-built tarball, copy it to a writable work directory, sign the executable with the hardened runtime (`codesign --force --options runtime --timestamp --sign "$CODESIGN_IDENTITY"`), submit a zip of it with `xcrun notarytool submit --keychain-profile "$NOTARY_PROFILE" --wait`, and only then create the archive with `COPYFILE_DISABLE=1 /usr/bin/tar`, which keeps macOS metadata files out of it. If the archive carries a dylib, sign it before the executable. A signed archive is not reproducible, because a signature embeds a timestamp, so its checksum is taken from the file that was actually uploaded.

Remove the `postflight_steps` block from every cask as its tool gets a signed release. Because a published release is never replaced, the first signed release of a tool must be a version that this tap has not released before. A bare executable cannot carry a stapled notarization ticket, so macOS verifies it online the first time it runs.


## Concrete Steps

In the commands below, `$TAP` is the root of this repository and `$HANMOTO` is a local checkout of `mori://shinzui/hanmoto`. Nix flakes see only files that Git tracks, so run `git add` on new files before `nix build`.

Every commit made for this plan in this repository uses Conventional Commits and ends with the trailer `ExecPlan: docs/plans/1-distribute-self-contained-cli-binaries-through-a-homebrew-tap.md`. Commits in a tool's repository use the cross-repository form `ExecPlan: mori://shinzui/homebrew-tap/plans/1-distribute-self-contained-cli-binaries-through-a-homebrew-tap`; this repository is not yet registered with Mori, so that URI is the intended one and does not resolve yet.

### Milestone 1

In `$TAP`, after creating `flake.nix` and the files under `nix/`:

```bash
git add flake.nix nix
nix flake lock
git add flake.lock
nix build .#mori-lite -L
otool -L result/bin/mori-lite
./result/bin/mori-lite --version
nix flake check
```

```text
result/bin/mori-lite:
	/usr/lib/libSystem.B.dylib (...)
	/System/Library/Frameworks/CoreFoundation.framework/Versions/A/CoreFoundation (...)
	/System/Library/Frameworks/LocalAuthentication.framework/Versions/A/LocalAuthentication (...)
	/System/Library/Frameworks/Security.framework/Versions/A/Security (...)
	/usr/lib/libobjc.A.dylib (...)
mori-lite 9.0.0.0
```

### Milestone 2

In `$TAP`:

```bash
nix build .#mori-lite-tarball
tar -tzf result/mori-lite-9.0.0.0-darwin-arm64.tar.gz
shasum -a 256 result/mori-lite-9.0.0.0-darwin-arm64.tar.gz
nix build .#mori-lite-tarball --rebuild
```

```text
./
./LICENSE
./THIRD-PARTY-LICENSES
./bin/
./bin/mori-lite
./completions/
./completions/_mori-lite
./completions/mori-lite.bash
./completions/mori-lite.fish
<64 hex digits>  result/mori-lite-9.0.0.0-darwin-arm64.tar.gz
```

`--rebuild` builds the archive again and fails if the bytes differ. Then prove the archive stands alone by unpacking it somewhere temporary and running the executable while macOS denies every read under `/nix`:

```bash
work=$(mktemp -d)
tar -xzf result/mori-lite-9.0.0.0-darwin-arm64.tar.gz -C "$work"
codesign --verify --verbose=2 "$work/bin/mori-lite"
sandbox-exec -p '(version 1)(allow default)(deny file-read* process-exec (subpath "/nix"))' \
  env -i HOME="$work" PATH=/usr/bin:/bin "$work/bin/mori-lite" --version
```

```text
<path>/bin/mori-lite: valid on disk
<path>/bin/mori-lite: satisfies its Designated Requirement
mori-lite 9.0.0.0
```

### Milestone 3

In `$TAP`:

```bash
brew search mori-lite
scripts/rehearsal-brew style Casks
just rehearse mori-lite
```

`brew search` should show no official cask or formula with that exact name (it lists the unrelated `moribito`), and `style` should report no offenses. A successful rehearsal ends with lines equivalent to:

```text
==> Installing Cask mori-lite
==> Linking Binary 'mori-lite' to '<isolated prefix>/bin/mori-lite'
mori-lite 9.0.0.0
quarantine attribute: absent
completions linked: bash zsh fish
audit: no findings
==> Uninstalling Cask mori-lite
rehearsal passed
```

### Milestone 4

Only after the owner's go-ahead, with the final cask committed. In `$TAP`:

```bash
gh repo rename homebrew-tap --repo shinzui/shinzui-homebrew-tap --yes
git remote set-url origin https://github.com/shinzui/homebrew-tap.git
gh repo edit shinzui/homebrew-tap --visibility public --accept-visibility-change-consequences
just release mori-lite
git push origin HEAD
```

Then, as a user would, with the Homebrew installed on the machine:

```bash
brew install --cask shinzui/tap/mori-lite
"$(brew --prefix)/bin/mori-lite" --version
brew uninstall --cask shinzui/tap/mori-lite
```

Use the full path in the second command: on a machine that also has Nix, a different `mori-lite` may come first on the `PATH`.

### Milestone 5

In `$HANMOTO`, after adding the export:

```bash
nix eval .#packages.aarch64-darwin.hanmoto-cli-package --apply 'p: p ? override'
git add flake.module.nix
git commit -m "feat(nix): export the overridable CLI package for release tooling" \
  -m "ExecPlan: mori://shinzui/homebrew-tap/plans/1-distribute-self-contained-cli-binaries-through-a-homebrew-tap"
git diff --quiet v0.1.0.0 HEAD -- hanmoto-client hanmoto-core hanmoto-api flake.lock && echo "source unchanged since v0.1.0.0"
```

The first command prints `true`. Also read `git diff v0.1.0.0 HEAD -- flake.module.nix`, which should show only the export, because that file also pins some of the executable's dependencies. If it shows other changes to the package set, or if the last command prints nothing, do not ship this commit as `0.1.0.0`; see Milestone 5 in Plan of Work.

In `$TAP`, after adding the input, the registry entry and the cask, and before the export commit is on GitHub:

```bash
git add flake.nix nix Casks
nix build .#hanmoto -L --no-write-lock-file --override-input hanmoto "git+file://$HANMOTO"
```

Once the export commit is on GitHub, run `nix flake lock`, and repeat the commands of Milestones 2 and 3 with `hanmoto` in place of `mori-lite` and version `0.1.0.0`. `hanmoto --version` prints `hanmoto v0.1.0.0 (<seven hex digits>)`. With the owner's go-ahead:

```bash
just release hanmoto
git push origin HEAD
brew install --cask shinzui/tap/hanmoto
"$(brew --prefix)/bin/hanmoto" --version
```

### Milestone 6

With the certificate and credentials in place and `release.env` written, for each tool:

```bash
security find-identity -v -p codesigning
just rehearse mori-lite
just release mori-lite
```

The first command must list a "Developer ID Application" identity. During the rehearsal, `xcrun notarytool` must report `status: Accepted`.


## Validation and Acceptance

Milestone 1 is accepted when `otool -L result/bin/mori-lite` lists no path outside `/usr/lib/` and `/System/Library/`, `./result/bin/mori-lite --version` prints `mori-lite 9.0.0.0` and exits 0, and `nix flake check` passes. To see that the check has teeth, temporarily remove one library from `staticLibraries` in `nix/tools.nix`: the build must then fail in `postInstall` naming the store dylib that came back.

Milestone 2 is accepted when the archive lists exactly the nine entries shown above, `nix build .#mori-lite-tarball --rebuild` succeeds, the unpacked executable passes `codesign --verify` and prints its version while the sandbox denies `/nix`, and each of the three completion files is non-empty. On Apple Silicon an executable with a broken signature is killed at launch, which is why the signature check is part of acceptance even before real signing.

Milestone 3 is accepted when `just rehearse mori-lite` exits 0 having checked all of the following in the isolated Homebrew: the cask installs from a download; `<prefix>/bin/mori-lite --version` prints the version, where `<prefix>` is the output of `scripts/rehearsal-brew --prefix`; `xattr` on the staged executable shows no `com.apple.quarantine`; the three completion links exist under the prefix; `audit --cask --strict` exits 0; and after uninstall, `<prefix>/bin/mori-lite` is gone. `scripts/rehearsal-brew style Casks` must report no offenses. The installed Homebrew must be unchanged: `brew developer state` and `brew tap` print the same before and after.

Milestone 4 is accepted when `brew install --cask shinzui/tap/mori-lite` succeeds on a Mac with no prior tap configuration and the installed executable prints its version. The strongest form of this check is a Mac without Nix; use one if available and say in Progress which kind of machine was used, because the waiting mori plans need exactly that evidence. The checksum of the downloaded release asset must equal the `sha256` in the cask, and the tag `mori-lite-v9.0.0.0` must name a commit whose cask and `flake.lock` are the ones used for the release.

Milestone 5 is accepted when `hanmoto` meets the acceptance criteria of Milestones 1 to 4, with its own names and version, and the only files changed in this repository for it are `flake.nix`, `flake.lock`, `nix/tools.nix`, `Casks/hanmoto.rb` and documentation. If other files had to change, record why in Surprises & Discoveries.

Milestone 6 is accepted when, with the `postflight_steps` block removed, a rehearsal install of each tool leaves the quarantine attribute present on the staged executable (`xattr -p com.apple.quarantine` prints a value) and the executable still runs and exits 0. `codesign -dv --verbose=2` on it must show an `Authority=Developer ID Application: ...` line and the `runtime` flag. If a signed executable crashes at start under the hardened runtime, add an entitlements file and record the cause in Surprises & Discoveries.

The plan's purpose is met when Milestones 1 through 5 are accepted. The plan is complete only when Milestone 6 is accepted too, or the owner decides to drop it and that is recorded in the Decision Log.

Not required by this plan, and not to be added without a scope decision: Linux builds, Intel Macs, tools other than `mori-lite` and `hanmoto`, and automated releases from CI.


## Idempotence and Recovery

Every Nix build can be repeated freely; identical inputs give identical outputs. `scripts/rehearse` must be safe to run repeatedly and after a failed run: it removes any leftover `shinzui/rehearsal` tap and cask at start as well as at exit, and stops only the server process whose ID it recorded. The isolated Homebrew lives in `${XDG_CACHE_HOME:-$HOME/.cache}/homebrew-tap-rehearsal`; deleting that directory resets it.

`scripts/release` refuses to run when the release tag already exists, so a second run cannot overwrite a published archive. If it fails after pushing the tag but before creating the release, delete the tag with `git push origin --delete <tag>` and `git tag -d <tag>`, and run again. If it fails after creating the release, inspect it; if the asset is wrong, delete the release and its tag with `gh release delete <tag> --cleanup-tag`, delete the local tag, and run again. This is acceptable only before the cask pointing at it has been pushed. Once users can install a version, fix problems by releasing a new version.

The repository rename and the visibility change in Milestone 4 are reversible in GitHub's settings, but a public repository may have been cloned or indexed in the meantime, so treat publication as permanent. GitHub redirects the old repository URL after a rename, so existing clones keep working.

If a new revision of a tool breaks the static link, the last good revision is still recorded in this repository's Git history of `flake.lock`; restore it with `git checkout <commit> -- flake.lock`.


## Interfaces and Dependencies

A tool's flake must export, under `packages.aarch64-darwin`, an overridable Haskell package derivation (one with `.override`) that has a `version` attribute and builds the executable. For `mori-lite` that is the existing `mori-lite`; for `hanmoto` it is `hanmoto-cli-package`, added in Milestone 5. Its `inputs.nixpkgs` must be the nixpkgs it builds with.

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

A release archive is named `<tool>-<version>-darwin-arm64.tar.gz` and contains `bin/<executable>`, `completions/<executable>.bash`, `completions/_<executable>`, `completions/<executable>.fish` `LICENSE` and `THIRD-PARTY-LICENSES` at its top level, with no enclosing directory. It is published as an asset of the GitHub release tagged `<tool>-v<version>` in `shinzui/homebrew-tap`. The cask `Casks/<token>.rb` refers to exactly that URL.

External dependencies whose behavior matters: Nix with flakes; the nixpkgs revision pinned by each tool, for `pkgsStatic` and `haskell.lib.compose.overrideCabal`; Homebrew 7.0 or later, for `postflight_steps` and tap trust; the GitHub CLI for releases; and, in Milestone 6, Apple's `codesign` and `notarytool`.


## Revision Notes

- 2026-12-30: Made `mori-lite` the first tool and `hanmoto` the second, at the owner's request, which renumbered signing to Milestone 6. Refreshed the hanmoto facts (now public and released). Corrected steps that failed when tried: cask stanza order, the fixed port, running `brew style` in the installed Homebrew, and the tagging order of a release. Recorded the owner's decision to link GMP statically into `mori-lite` and to ship third-party licenses, and the open question about hanmoto's GMP.
