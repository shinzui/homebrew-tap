cask "mori-lite" do
  version "9.0.0.0"
  sha256 "2ee009ddeffba198077275391c476fe1fec206c86b75432830a589e8a17df99e"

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
