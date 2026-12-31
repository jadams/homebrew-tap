class Tailremote < Formula
  desc "Remote desktop host for Wayland, viewed in a browser over Tailscale or LAN"
  homepage "https://tailremote.com/"
  url "https://github.com/LewisOrton/tailremote/archive/refs/tags/v2.6.1.tar.gz"
  sha256 "8d630163fe8e95437c0faca1af1fde88282b75233153b10692e48786f7300d89"
  license "AGPL-3.0-only"

  livecheck do
    url :stable
    strategy :github_latest
  end

  bottle do
    root_url "https://github.com/jadams/homebrew-tap/releases/download/tailremote-2.5.1"
    rebuild 2
    sha256 x86_64_linux: "b016128fd1d27a5d74fcc5954c9895167cb2ad5a570f95cd36b7f255bf9569f2"
  end

  depends_on "cmake" => :build
  depends_on "libdrm" => :build
  depends_on "ninja" => :build
  depends_on "pkgconf" => :build
  depends_on "wayland-protocols" => :build
  # cairo, curl, libxkbcommon, pango and x264 are loaded with `dlopen`.
  depends_on "cairo"
  depends_on "curl"
  depends_on "libxkbcommon"
  depends_on :linux
  depends_on "openssl@4"
  depends_on "pango"
  depends_on "pipewire"
  depends_on "systemd"
  depends_on "wayland"
  depends_on "wl-clipboard"
  depends_on "x264"

  # Only the PAM headers are needed. TailRemote loads libpam at runtime to unlock the session, and
  # that has to be the system's: Homebrew's can't check the system's passwords. Depending on
  # `linux-pam` would put Homebrew's first in the search path.
  resource "linux-pam" do
    url "https://github.com/linux-pam/linux-pam/releases/download/v1.7.4/Linux-PAM-1.7.4.tar.xz"
    sha256 "c343f85891c6fbdd039599612a63144a4c6ebc1b74cad7cfd1e49315d67c0ab2"
  end

  def install
    resource("linux-pam").stage do
      (buildpath/"pam/security").install Dir["libpam/include/security/*.h"]
    end
    ENV.append_to_cflags "-I#{buildpath}/pam"

    inreplace "linux/src/main.c", "/usr/share/tailremote/web", opt_pkgshare/"web"
    inreplace "linux/src/panel/tr_panel_state.c", "/usr/bin/tailremote", opt_bin/"tailremote"
    inreplace "linux/packaging/tailremote.desktop", "/usr/bin/tailremote", opt_bin/"tailremote"
    # User services often don't have Homebrew in `PATH`, which clipboard sync needs to find `wl-copy`.
    inreplace "linux/packaging/tailremote-host.service",
              "ExecStart=/usr/bin/tailremote up",
              "ExecStart=/bin/sh -c 'PATH=\"$$PATH:#{HOMEBREW_PREFIX}/bin\" exec #{opt_bin}/tailremote up'"
    inreplace "linux/packaging/waybar-tailremote.sh", "/usr/share/tailremote", opt_pkgshare

    # TailRemote only runs a root-owned `tailscale`, so also let it use Homebrew's. That trusts nothing
    # new: whoever can replace Homebrew's `tailscale` can replace this `tailremote` too.
    inreplace "linux/src/tr_tailscale.c",
              "    return false;\n}\n\nbool tr_tailscale_is_installed(void) {",
              <<~C.chomp
                    const char *brewed = "#{HOMEBREW_PREFIX}/opt/tailscale/bin/tailscale";
                    int len = snprintf(out, cap, "%s", brewed);
                    return len > 0 && (size_t)len < cap && access(brewed, X_OK) == 0;
                }

                bool tr_tailscale_is_installed(void) {
              C

    # The built-in updater would install the distribution's package next to this one.
    inreplace "linux/src/host/tr_update.c", "return tr_update_platform_key_at(NULL);", "return NULL;"
    inreplace "linux/src/cli/tr_cli_service.c",
              "Use the release link to download the update.",
              "Run `brew upgrade tailremote`."
    inreplace %w[
      linux/src/host/tr_host.c
      linux/src/host/tr_host_status.c
    ], "Download the latest release from GitHub.", "Run `brew upgrade tailremote`."

    system "cmake", "-S", "linux", "-B", "build", "-G", "Ninja",
                    "-DBUILD_TESTING=OFF",
                    "-DTAILREMOTE_VERSION=#{version}",
                    *std_cmake_args
    system "cmake", "--build", "build"

    bin.install "build/tailremote"
    pkgshare.install "web", "linux/packaging/waybar-tailremote.sh"
    prefix.install "linux/packaging/tailremote-host.service"
    (share/"applications").install "linux/packaging/tailremote.desktop"
    (share/"icons/hicolor/scalable/apps").install_symlink pkgshare/"web/icon.svg" => "tailremote.svg"
  end

  # Uses the unit installed above. TailRemote's own commands expect this name.
  service do
    name linux: "tailremote-host"
  end

  def caveats
    <<~EOS
      Run `brew services start tailremote` from your Wayland session (X11 is not supported),
      then `tailremote status` for the address to open in a browser.

      Tailscale mode works with Homebrew's Tailscale or your system's. `tailscaled` has to run
      as root, and your user needs permission to change its settings:
        sudo "$(command -v tailscale)" set --operator="$USER"

      To use a LAN or another VPN instead, run `tailremote direct on`.

      Virtual displays on GNOME and KDE are not available in this build because they need
      libei, which Homebrew doesn't have.

      NVIDIA's encoder (NVENC) needs your system's driver libraries, which Homebrew's loader
      doesn't search. Point the service at the directory holding libcuda.so.1:
        mkdir -p ~/.config/systemd/user/tailremote-host.service.d
        printf '[Service]\\nEnvironment=LD_LIBRARY_PATH=%s\\n' \\
          "$(dirname "$(ldconfig -p | awk '/libcuda.so.1 /{print $NF; exit}')")" \\
          > ~/.config/systemd/user/tailremote-host.service.d/nvidia.conf
        systemctl --user daemon-reload && brew services restart tailremote
    EOS
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/tailremote --version")

    # Draws the control panel, which loads cairo and pango.
    system bin/"tailremote", "panel", "--render-preview", testpath/"panel.png"
    assert_equal "\x89PNG".b, (testpath/"panel.png").binread(4)

    # `status` names the encoder it found; without a GPU that is x264.
    assert_match "x264", shell_output("#{bin}/tailremote status 2>&1", 1)

    port = free_port
    pid = spawn bin/"tailremote", "up", "--no-serve", "--port", port.to_s
    begin
      sleep 3
      # Only requests with the local key may read the web app.
      key = (testpath/".config/tailremote/local.key").read.strip
      output = shell_output("curl -fsS -H 'X-TailRemote-Local: #{key}' http://127.0.0.1:#{port}/")
      assert_match "<title>TailRemote", output
    ensure
      Process.kill "TERM", pid
      Process.wait pid
    end
  end
end
