# SalahiAltinci's Homebrew tap

| Formula | |
|---|---|
| `salvator` | [Salvator](https://github.com/SalahiAltinci/salvator), a small torrent client for macOS |
| `terminaltor` | [Terminaltor](https://github.com/SalahiAltinci/terminaltor), a drop-down terminal for macOS |

```sh
brew install SalahiAltinci/tap/salvator
brew install SalahiAltinci/tap/terminaltor
```

Homebrew asks you to trust taps that are not its own. If it does, run this first:

```sh
brew trust --formula salahialtinci/tap/salvator
brew trust --formula salahialtinci/tap/terminaltor
```

`brew upgrade` brings new versions.

## Building on your own Mac

GitHub sometimes has no free Mac for a long time. `scripts/mac-runner.sh` lets the Mac of the repository owner build the next pull request in a virtual machine, and deletes the machine afterwards. `scripts/mac-runner.sh --download` only prepares the next build, for example while you have fast internet: it downloads the big packages and updates Homebrew in the saved virtual machine.
