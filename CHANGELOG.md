# Changelog

## 1.1.0 — 2026-12-14

- New `phantom` command:
  - `phantom` lists every command of the modules you have loaded
  - `phantom update` pulls the latest version from GitHub
  - `phantom doctor` checks python3, git, curl, nmap, the Whisper voice, your OKX key in Keychain,
    `REAL_SONG`, and whether updates are available
  - `phantom version`
- `phantom doctor` spots old copy-pasted blocks left in `~/.zshrc` that make the greeting,
  hooks and functions run twice next to `phantom.zsh`
- The loader keeps a list of loaded modules in `PHANTOM_MODULES`

## 1.0.0 — 2026-12-08

- First release: prompt, typewriter greeting and quotes, recon, vibe, swag, OSINT cases,
  finance, OKX PnL and scalping tools
