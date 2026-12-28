class PangolinCli < Formula
  desc "Pangolin client for connecting to Pangolin sites and resources"
  homepage "https://pangolin.net/"
  url "https://github.com/fosrl/cli/archive/refs/tags/0.25.0.tar.gz"
  sha256 "57c2afbd826f662459930e0a1659c68def01070d5dfa1e66945f5247f589f08c"
  license "AGPL-3.0-only"
  head "https://github.com/fosrl/cli.git", branch: "main"

  bottle do
    root_url "https://github.com/jadams/homebrew-tap/releases/download/pangolin-cli-0.24.3"
    rebuild 1
    sha256 cellar: :any, x86_64_linux: "bc5ab27b3ab896e91ee5fc732a81f7cd4cab1eaf518778f79d0a0e4c5172b5f1"
  end

  depends_on "go" => :build

  def install
    # Same ldflags as upstream's Makefile, which reads the newt and olm versions from go.mod.
    gomod = (buildpath/"go.mod").read
    ldflags = %W[
      -s -w
      -X github.com/fosrl/cli/internal/version.Version=#{version}
      -X github.com/fosrl/cli/internal/version.NewtVersionOverride=#{gomod[%r{fosrl/newt v(\S+)}, 1]}
      -X github.com/fosrl/cli/internal/version.OlmVersionOverride=#{gomod[%r{fosrl/olm v(\S+)}, 1]}
    ]
    system "go", "build", *std_go_args(ldflags:, output: bin/"pangolin")

    generate_completions_from_executable(bin/"pangolin", "completion")
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/pangolin version")
  end
end
