cask "claude-desktop" do
  arch arm: "arm64", intel: "amd64"

  version "19.9903.0"
  sha256 arm64_linux:  "9bcb6ad8c8b1b29314c18665cf85930ae09ff22c95c5d903248b872f6f3b1eab",
         x86_64_linux: "41a377c18e6e53ce02b7f7b7a2533f150c15613cb59b7a960bda9f839a8628ac"

  url "https://downloads.claude.ai/claude-desktop/apt/stable/pool/main/c/claude-desktop/claude-desktop_#{version}_#{arch}.deb"
  name "Claude"
  desc "Anthropic's official Claude desktop app, repackaged from its Debian package"
  homepage "https://code.claude.com/docs/en/desktop-linux"

  livecheck do
    url "https://downloads.claude.ai/claude-desktop/apt/stable/dists/stable/main/binary-amd64/Packages"
    regex(/^Version:\s*v?(\d+(?:\.\d+)+)$/i)
  end

  # A `.deb` is an `ar` archive, which `unar` can open; the app is in its `data.tar.xz`.
  container type: :generic_unar, nested: "data.tar.xz"

  depends_on :linux

  binary "usr/lib/claude-desktop/claude-desktop"
  artifact "usr/share/applications/com.anthropic.Claude.desktop",
           target: "~/.local/share/applications/com.anthropic.Claude.desktop"

  preflight_steps do
    # Launch through Homebrew's `bin` instead of `/usr/bin`.
    inreplace "usr/share/applications/com.anthropic.Claude.desktop",
              /^(Exec|TryExec)=\S*claude-desktop/,
              "\\1=#{HOMEBREW_PREFIX}/bin/claude-desktop"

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
    symlink_tree "usr/share/icons/hicolor", ".local/share/icons/hicolor", target_base: :home

    # Refresh the URL handler cache (sign-in opens a `claude://` link), if the desktop keeps one.
    if_path_exists ".local/share/applications/mimeinfo.cache", base: :home do
      run "update-desktop-database",
          base:           :search_path,
          args:           ["#{Dir.home}/.local/share/applications"],
          writable_paths: [".local/share/applications"],
          writable_base:  :home,
          must_succeed:   false
    end
  end

  uninstall_postflight_steps do
    remove ".local/share/icons/hicolor/*/apps/claude-desktop.png",
           base:                    :home,
           symlink_target_contains: "/Caskroom/claude-desktop/"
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
