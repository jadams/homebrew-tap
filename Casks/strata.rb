cask "strata" do
  arch arm: "aarch64", intel: "x86_64"

  # The release's version, then the version of the command-line package inside it ("Control").
  version "0.2.49,0.1.101"
  sha256 arm64_linux:  "d1536a553641d346fb718560c25b19aa162a0c146ecbfe8832af9ee06a05bfa9",
         x86_64_linux: "ba99dde241a35c15811ad0430889b488367976e42431940007914588264fd9c6"

  url "https://github.com/Niko1221/Strata/releases/download/v#{version.csv.first}/strata-control-#{version.csv.second}-linux-#{arch}.tar.gz"
  name "Strata"
  desc "Command-line tool for running large language models locally"
  homepage "https://github.com/Niko1221/Strata"

  livecheck do
    url :url
    regex(/^strata-control[._-]v?(\d+(?:\.\d+)+)-linux-x86_64\.t/i)
    strategy :github_latest do |json, regex|
      release = json["tag_name"]&.delete_prefix("v")
      control = json["assets"]&.filter_map { |asset| asset["name"]&.[](regex, 1) }&.first
      next if release.blank? || control.blank?

      "#{release},#{control}"
    end
  end

  depends_on :linux

  binary "bin/strata"
  # No zsh: Strata's script lacks the `#compdef` line zsh needs to load it from Homebrew's folder.
  generate_completions_from_executable "bin/strata", "complete", shell_parameter_format: "--shell=",
                                                                 shells:                 [:bash, :fish]

  zap trash: [
    "~/.config/strata",
    "~/.local/share/strata",
    "~/.local/state/strata",
  ]

  caveats <<~EOS
    This is Strata's command-line tool only, without the desktop app.

    `strata launch` downloads the engine for your graphics card and the model you pick
    to ~/.local/share/strata. Models can take tens of gigabytes; use --data-dir to
    keep them on another drive.

    `strata update` updates the engine. It can also install a newer command-line tool there,
    which `strata` then uses until Homebrew's copy catches up.
  EOS
end
