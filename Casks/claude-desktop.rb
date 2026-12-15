cask "claude-desktop" do
  arch arm: "arm64", intel: "amd64"

  version "19.9903.1"
  sha256 arm64_linux:  "7bf6ae490c122f41d1ee5a7af7d4c035e87c44eebe346baab8e19bc2153194c0",
         x86_64_linux: "8b615bee7356063648abccaf8e8213bfd0bea095f57fb25415d0ab207a333ae3"

  url "https://downloads.claude.ai/claude-desktop/apt/stable/pool/main/c/claude-desktop/claude-desktop_#{version}_#{arch}.deb"
  name "Claude"
  desc "Anthropic's official Claude desktop app, repackaged from its Debian package"
  homepage "https://code.claude.com/docs/en/desktop-linux"

  livecheck do
    url "https://downloads.claude.ai/claude-desktop/apt/stable/dists/stable/main/binary-amd64/Packages"
    regex(/^Version:\s*v?(\d+(?:\.\d+)+)$/i)
  end

  depends_on :linux
  # A `.deb` is an `ar` archive, which `unar` can open; the app is in its `data.tar.xz`.
  # `:generic_unar` fails in Homebrew's sandboxed extractor ("Unknown unpack strategy") and
  # `:sit` is deprecated, so use `:self_extracting_executable`: a registered, non-deprecated
  # subclass of `GenericUnar` that unpacks with `unar` the same way.
  container type: :self_extracting_executable, nested: "data.tar.xz"

  binary "usr/lib/claude-desktop/claude-desktop"
  artifact "usr/share/applications/com.anthropic.Claude.desktop",
           target: "~/.local/share/applications/com.anthropic.Claude.desktop"

  preflight_steps do
    # Launch through Homebrew's `bin` instead of `/usr/bin`.
    inreplace "usr/share/applications/com.anthropic.Claude.desktop",
              /^(Exec|TryExec)=\S*claude-desktop/,
              "\\1={{HOMEBREW_PREFIX}}/bin/claude-desktop"

    # Ubuntu 23.10 and later stop unconfined apps from creating user namespaces,
    # which Electron's sandbox needs. The `.deb` installs an AppArmor profile for this;
    # this one matches any Caskroom version so it survives upgrades.
    write_file "claude-desktop.apparmor", <<~EOS
      abi <abi/4.0>,
      include <tunables/global>

      profile claude-desktop {{caskroom_path}}/*/usr/lib/claude-desktop/claude-desktop flags=(unconfined) {
        userns,

        include if exists <local/claude-desktop>
      }
    EOS
  end

  postflight_steps do
    # The desktop entry uses `Icon=claude-desktop`, so put the icons in the user's icon theme.
    # Casks can't use `symlink_tree`, so link each size the package ships.
    symlink "usr/share/icons/hicolor/16x16/apps/claude-desktop.png",
            ".local/share/icons/hicolor/16x16/apps/claude-desktop.png",
            target_base: :home, remove_on_uninstall: true
    symlink "usr/share/icons/hicolor/32x32/apps/claude-desktop.png",
            ".local/share/icons/hicolor/32x32/apps/claude-desktop.png",
            target_base: :home, remove_on_uninstall: true
    symlink "usr/share/icons/hicolor/48x48/apps/claude-desktop.png",
            ".local/share/icons/hicolor/48x48/apps/claude-desktop.png",
            target_base: :home, remove_on_uninstall: true
    symlink "usr/share/icons/hicolor/128x128/apps/claude-desktop.png",
            ".local/share/icons/hicolor/128x128/apps/claude-desktop.png",
            target_base: :home, remove_on_uninstall: true
    symlink "usr/share/icons/hicolor/256x256/apps/claude-desktop.png",
            ".local/share/icons/hicolor/256x256/apps/claude-desktop.png",
            target_base: :home, remove_on_uninstall: true

    # Refresh the URL handler cache (sign-in opens a `claude://` link), if the desktop keeps one.
    # Steps run in a sandbox with a temporary `$HOME` and there is no home-directory token,
    # so look the real home up in the user database.
    if_path_exists ".local/share/applications/mimeinfo.cache", base: :home do
      run "sh",
          args:           [
            "-c",
            'update-desktop-database "$(getent passwd "$(id -un)" | cut -d: -f6)/.local/share/applications"',
          ],
          writable_paths: [".local/share/applications"],
          writable_base:  :home,
          must_succeed:   false
    end
  end

  zap trash: [
    "~/.cache/Claude",
    "~/.config/Claude",
  ]

  caveats <<~EOS
    Claude Desktop is unpacked from Anthropic's Debian package without running its
    install scripts, so it does not add Anthropic's apt repository.
    Update it with `brew upgrade --cask claude-desktop`.

    If the app exits with a sandbox error on Ubuntu 23.10 or later, install the
    AppArmor profile that lets it create user namespaces:
      sudo cp #{staged_path}/claude-desktop.apparmor /etc/apparmor.d/claude-desktop
      sudo apparmor_parser -r /etc/apparmor.d/claude-desktop

    Cowork runs tasks in a QEMU/KVM virtual machine and needs QEMU, OVMF and virtiofsd:
      https://code.claude.com/docs/en/desktop-linux#cowork-requirements
  EOS
end
