cask "mori-lite" do
  version "9.0.0.0"
  sha256 "f9925ded156120023b97a0cf2589cc55ff30f1f65a303d7b5deb0b23ff7ea05c"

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
