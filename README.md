# jadams/homebrew-tap

Custom Homebrew formulae and casks.

## Usage

```sh
brew tap jadams/tap
brew install openrgb
brew install pangolin-cli
brew install tailremote
brew install --cask claude-desktop
brew install --cask strata
```

## Formulae

| Formula | Description | Platforms |
| --- | --- | --- |
| `openrgb` | [OpenRGB](https://openrgb.org/) RGB lighting control | Linux |
| `pangolin-cli` | [Pangolin](https://pangolin.net/) client (`pangolin`) for connecting to Pangolin sites | Linux, macOS |
| `tailremote` | [TailRemote](https://tailremote.com/) remote desktop host for Wayland, viewed in a browser over Tailscale or LAN | Linux |

## Casks

| Cask | Description | Platforms |
| --- | --- | --- |
| `claude-desktop` | [Claude Desktop](https://code.claude.com/docs/en/desktop-linux), repackaged from Anthropic's Linux `.deb` | Linux (x86_64, arm64) |
| `strata` | [Strata](https://github.com/Niko1221/Strata) command-line tool for running language models locally, without the desktop app | Linux (x86_64, arm64) |

## Bottles

Formulae install from prebuilt bottles on x86_64 Linux and build from source elsewhere. When the
tests pass on a pull request, the [`brew test-bot`](.github/workflows/tests.yml) workflow uploads the
bottles it built to this repository's releases and commits their checksums to the pull request.

## Automatic updates

The [`brew bump`](.github/workflows/bump.yml) workflow runs daily (and on demand from the Actions tab).
It uses each package's `livecheck` block to find new upstream versions and opens a pull request per
outdated formula or cask, which the `brew test-bot` workflow then builds and tests.
When the tests pass, the [`Merge bump PRs`](.github/workflows/automerge.yml) workflow squash-merges
the pull request. It leaves alone any bump pull request with commits that `brew bump` didn't make, so
a bump that needed a manual fix waits for you.

For those pull requests to trigger the tests, add a fine-grained personal access token for this
repository (Contents, Pull requests and Workflows: read and write) as the `BUMP_TOKEN` secret.
Without it the workflow uses `GITHUB_TOKEN`, which needs "Allow GitHub Actions to create and approve
pull requests" enabled under Settings > Actions > General, and its pull requests won't run the tests.
