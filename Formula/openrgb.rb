class Openrgb < Formula
  desc "Open source RGB lighting control that doesn't depend on manufacturer software"
  homepage "https://openrgb.org/"
  url "https://gitlab.com/CalcProgrammer1/OpenRGB/-/archive/release_1.1/OpenRGB-release_1.1.tar.gz"
  sha256 "5983cd8daf5fd0d56c83e3d0699bdb7429a69702d7147f8883a27c252dcc367d"
  license "GPL-2.0-or-later"
  head "https://gitlab.com/CalcProgrammer1/OpenRGB.git", branch: "master"

  livecheck do
    url :stable
    regex(/^release[._-]v?(\d+(?:\.\d+)+)$/i)
  end

  bottle do
    root_url "https://github.com/jadams/homebrew-tap/releases/download/openrgb-1.1"
    rebuild 1
    sha256 cellar: :any, x86_64_linux: "0933ff792e2a931288daa3ebe2f6f850ef6127a95453075009b23fcd5682667e"
  end

  depends_on "pkgconf" => :build
  depends_on "qttools" => :build
  depends_on "hidapi"
  depends_on "libusb"
  depends_on :linux
  depends_on "mbedtls@3"
  depends_on "qtbase"

  def install
    mbedtls = Formula["mbedtls@3"]

    # The service unit hardcodes /usr/bin/openrgb.
    inreplace "qt/openrgb.service", "/usr/bin/openrgb", opt_bin/"openrgb"

    system formula_opt_bin("qtbase")/"qmake", "OpenRGB.pro",
           "PREFIX=#{prefix}",
           # Look for plugins in the shared prefix so other formulae can provide them.
           "OPENRGB_SYSTEM_PLUGIN_DIRECTORY=#{HOMEBREW_PREFIX}/lib/openrgb/plugins",
           # OpenRGB needs mbedtls 3.x, which is keg-only in Homebrew.
           "INCLUDEPATH+=#{mbedtls.opt_include}",
           "LIBS+=-L#{mbedtls.opt_lib}",
           "QMAKE_RPATHDIR+=#{mbedtls.opt_lib}"
    system "make", "-j#{ENV.make_jobs}"
    system "make", "install"

    # OpenRGB generates its own udev rules; ship a copy users can install.
    ENV["QT_QPA_PLATFORM"] = "offscreen"
    (lib/"udev/rules.d").mkpath
    system bin/"openrgb", "--generate-udev-rules", lib/"udev/rules.d/60-openrgb.rules"
  end

  def caveats
    <<~EOS
      To let OpenRGB access USB and SMBus devices without root, install its udev rules:
        sudo cp #{opt_lib}/udev/rules.d/60-openrgb.rules /etc/udev/rules.d/
        sudo udevadm control --reload-rules && sudo udevadm trigger

      For RAM and motherboard lighting you may also need the i2c-dev kernel module:
        sudo modprobe i2c-dev

      A systemd unit for running OpenRGB as a root SDK server is at:
        #{opt_lib}/systemd/system/openrgb.service
    EOS
  end

  test do
    ENV["QT_QPA_PLATFORM"] = "offscreen"
    assert_match version.to_s, shell_output("#{bin}/openrgb --version")
    assert_match "SUBSYSTEM", shell_output("#{bin}/openrgb --print-udev-rules")
  end
end
