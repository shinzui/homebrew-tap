# Get started with mori-lite

`mori-lite` lets you search and read your team's shared Mori registry from the command line. It keeps a copy of the projects you can access on your Mac, so most commands work offline. It never changes the registry.

## Before you start

You need:

- a Mac with Apple silicon and [Homebrew](https://brew.sh)
- `git`, and access to any repository you want to clone
- four values from your registry's operator: the registry URL, the issuer URL, the client ID and the redirect URL

## Install

```bash
brew install --cask shinzui/tap/mori-lite
mori-lite --version
```

## Sign in

Replace the four example values with yours. Your browser opens, and you have three minutes to finish signing in.

```bash
mori-lite login \
  --url https://registry.example \
  --issuer https://identity.example \
  --client-id oauthclient_example \
  --redirect-uri http://127.0.0.1:18090/callback
```

Then check your account and download your projects:

```bash
mori-lite whoami
mori-lite sync
```

`sync` prints how many projects you can see. Run it again whenever you want newer data. If you need to sign in again later, `mori-lite login` remembers these values.

## Find a project

```bash
mori-lite search <word>
mori-lite show <namespace>/<name>
mori-lite deps <namespace>/<name>
```

`deps` lists what a project depends on. Add `--reverse` to list the projects that depend on it.

## Open a mori:// link

Commit messages and documents refer to other projects with links such as `mori://acme/widgets/docs/getting-started`. To turn one into a file on your Mac, connect the project to a checkout first.

If you already have the repository:

```bash
mori-lite bind acme/widgets ~/code/widgets
```

If you don't, this clones it into `~/src/mori/acme/widgets`:

```bash
mori-lite clone acme/widgets
```

Now the link opens as a local file:

```bash
mori-lite path mori://acme/widgets/docs/getting-started
```

`mori-lite path` finds files in your checkout as it is now, so pull first if a file is missing.

## Give an AI agent context

```bash
mori-lite agent context acme/widgets
```

This prints a summary of the project that you can give to a coding agent.

## Tab completion

Homebrew installs completions for zsh, bash and fish. In zsh, they work if your `~/.zshrc` loads Homebrew before it starts completion:

```zsh
eval "$(/opt/homebrew/bin/brew shellenv)"
autoload -Uz compinit && compinit
```

Open a new terminal, then type `mori-lite ` and press Tab.

## If something goes wrong

| What you see | What to do |
| --- | --- |
| `sync` finds 0 projects, or one you expect is missing | Ask the operator to give you access to it, then run `mori-lite sync` again. |
| Sign-in fails because the port is in use | Close the program using the port in your redirect URL, then try again. |
| `no checkout bound for …` | Run `mori-lite clone` or `mori-lite bind` for that project. |
| `clone` says the project declares no repository | The registry doesn't know where it is hosted. Tell the operator. |
| `clone` is refused by the Git host | Registry access and repository access are separate. Ask the repository's owner. |

## Update, sign out or remove

```bash
brew upgrade --cask mori-lite
mori-lite logout
brew uninstall --cask mori-lite
```

`logout` deletes your saved sign-in and the downloaded projects. It keeps your cloned repositories. Run it before uninstalling.

Releases are not yet signed with an Apple Developer ID. The [README](../README.md#install-a-tool) explains what that means.

For the full command list, run `mori-lite --help` or `mori-lite help`.
