cask "claude-desktop" do
  arch arm: "arm64", intel: "amd64"

  version "19.39161.1"
  sha256 arm64_linux:  "44502ea206a4413e3e0c6d0ebeb39ef965d5c13b424e39b287615bded08ef956",
         x86_64_linux: "fc80a4bbbdc1ad98290f1969619321b54faf19d309dbd1ec4996f17d528f464c"

  url "https://downloads.claude.ai/claude-desktop/apt/stable/pool/main/c/claude-desktop/claude-desktop_#{version}_#{arch}.deb"
  name "Claude"
  desc "Anthropic's official Claude desktop app, repackaged from its Debian package"
  homepage "https://code.claude.com/docs/en/desktop-linux"

  livecheck do
    url "https://downloads.claude.ai/claude-desktop/apt/stable/dists/stable/main/binary-amd64/Packages"
    regex(/^Version:\s*v?(\d+(?:\.\d+)+)$/i)
  end

  depends_on :linux
  # `tar` needs these to unpack the `.deb`'s `data.tar.xz` or `data.tar.zst`; many systems lack them.
  depends_on formula: ["xz", "zstd"]
  # Keep the `.deb` as downloaded; `preflight_steps` unpack it without `unar`.
  container type: :naked

  binary "claude-desktop.sh", target: "claude-desktop"
  artifact "usr/share/applications/com.anthropic.Claude.desktop",
           target: "~/.local/share/applications/com.anthropic.Claude.desktop"

  preflight_steps do
    # A `.deb` is an `ar` archive holding `data.tar.*`. Homebrew can only open it with `unar`,
    # which pulls in about 25 formulae, so cut `data.tar.*` out with `dd`, `tail` and `tar`.
    run "sh",
        args:           ["-c", <<~SH],
          set -eu
          f=$(ls ./*.deb)
          off=8
          while :; do
            name=$(dd if="$f" bs=1 skip="$off" count=16 2>/dev/null | tr -d " /")
            size=$(dd if="$f" bs=1 skip=$((off + 48)) count=10 2>/dev/null | tr -d " ")
            [ -n "$size" ] || { echo "no data.tar in $f" >&2; exit 1; }
            case "$name" in
              data.tar.xz) z=-J ;;
              data.tar.zst) z=--zstd ;;
              data.tar.gz) z=-z ;;
              data.tar) z= ;;
              *) z=skip ;;
            esac
            if [ "$z" != skip ]; then
              tail -c +$((off + 61)) "$f" | head -c "$size" | tar -x $z -f -
              rm -f "$f"
              exit 0
            fi
            off=$((off + 60 + size + size % 2))
          done
        SH
        env:            { "PATH" => "{{HOMEBREW_PREFIX}}/bin:/usr/bin:/bin" },
        chdir:          ".",
        writable_paths: ["."]

    # Launch through Homebrew's `bin` instead of `/usr/bin`.
    inreplace "usr/share/applications/com.anthropic.Claude.desktop",
              /^(Exec|TryExec)=\S*claude-desktop/,
              "\\1={{HOMEBREW_PREFIX}}/bin/claude-desktop"

    # Chromium only uses the Secret Service (GNOME Keyring, KWallet 6, oo7, KeePassXC) on desktops
    # it recognises; elsewhere (niri, Sway, Hyprland) it falls back to plain text and Claude
    # cannot save sign-ins. Ask for libsecret unless the caller picks a store.
    write_file "claude-desktop.sh", <<~EOS
      #!/bin/sh
      case " $* " in
        *" --password-store="*) ;;
        *) set -- --password-store=gnome-libsecret "$@" ;;
      esac
      exec "{{staged_path}}/usr/lib/claude-desktop/claude-desktop" "$@"
    EOS
    set_permissions "claude-desktop.sh", "0755"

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

    Cowork runs tasks in a QEMU/KVM virtual machine and needs QEMU, OVMF and virtiofsd
    from your system's packages: it only looks in /usr, so Homebrew's qemu is not found.
      https://code.claude.com/docs/en/desktop-linux#cowork-requirements
  EOS
end
