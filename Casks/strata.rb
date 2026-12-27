cask "strata" do
  arch arm: "aarch64", intel: "x86_64"

  # The release's version, then the version of the command-line package inside it ("Control").
  version "0.2.44,0.1.96"
  sha256 arm64_linux:  "8b68fb772b28cc09d6b9d27fff38dcd00cccc2aa649ba954bad13281faadc976",
         x86_64_linux: "44ed657d2937d18c30d934616429eb80455b0022ce7f9cb01dc7719a65bfdc88"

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
