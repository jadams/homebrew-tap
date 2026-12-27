class PangolinCli < Formula
  desc "Pangolin client for connecting to Pangolin sites and resources"
  homepage "https://pangolin.net/"
  url "https://github.com/fosrl/cli/archive/refs/tags/0.24.3.tar.gz"
  sha256 "6da76ce7cbb74819e9a87305fa93f127e09b615c8f3fbd5364f3cbf2038d8ec1"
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
