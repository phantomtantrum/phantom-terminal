# phäntom tërminal

A purple, minimal and slightly haunted zsh setup for macOS — with a typewriter greeting,
passive OSINT, personal finance, exact OKX PnL and scalping tools. Plain zsh, no frameworks,
no installs: everything runs on what macOS already has (`zsh`, `curl`, `python3`, Keychain).

```
Good evening, phantom · Saturday, 5 December
"Security is a process, not a product."
  — Bruce Schneier

phantom projects main %                                    18:42
```

## Install

```sh
git clone https://github.com/phantomtantrum/phantom-terminal ~/.phantom-terminal
~/.phantom-terminal/install.sh
```

The installer backs up `~/.zshrc` and adds a single line that loads `phantom.zsh`.
Open a new Terminal window and you're in.

Type `phantom` for every command, `phantom update` to get the latest version
and `phantom doctor` to check your setup.

Skip modules you don't need by adding this **above** the source line in `~/.zshrc`:

```zsh
PHANTOM_SKIP=(scalp okx)
```

## Modules

| Module | Commands | What it does |
|---|---|---|
| `00-prompt` | — | `phantom folder branch %` in purple, clock on the right |
| `10-greeting` | — | Greeting typed letter by letter + random quote (`PHANTOM_GREETING=off` to disable) |
| `20-recon` | `here` · `scanhome` · `recon` | Open folder in Finder · devices on your home network (nmap) · passive domain report: WHOIS, DNS, hosting, SSL, headers, subdomains |
| `30-vibe` | `matrix` · `real` / `rëal` | Purple digital rain · play your own song with a glitch visualizer · whispered welcome (`WHISPER=off`) |
| `40-swag` | `ghostmode` · `flex` · `spin` · `aura` | History-free window · terminal stats · spinner for long commands · daily aura. `bells`: sound + notification when a command runs 10s+ |
| `50-osint` | `osint` · `note` · `ev` · `tl` · `report` · `exifcheck` | Case files for investigations: scope first, timestamped notes, hashed evidence, timeline, Markdown report, photo metadata |
| `60-finance` | `fx` · `crypto` · `compound` · `wealth` | Currency converter · crypto prices · compound interest · net worth tracker with history and private mode |
| `70-okx` | `okx` | Exact realized PnL for any period, equity, greetings and macOS notifications |
| `80-scalp` | `pairs` · `book` · `tape` · `pos` · `guard` | Best pairs to scalp now · live order book · live tape with delta · fee-aware position size · daily loss / trade limits |
| `99-phantom` | `phantom` · `phantom update` · `phantom doctor` | All commands in one list · update from GitHub · setup check |

Run any command without arguments (`osint`, `okx`, `wealth`) to see its help.

## Examples

```zsh
recon example.com                 # passive OSINT report
osint new acme-audit              # open a case (asks for scope and authorization)
fx 100 chf eur                    # convert currency
crypto btc eth sol                # prices + 24h change
compound 5000 200 5% 10y          # growth year by year
wealth add crypto ledger 0.15 btc # track what you own
wealth in ubs 500                 # salary came in
okx pnl week --notify             # exact PnL since Monday + notification
pos btc 81200 80950 10 20         # size for 10 USDT risk at 20x, fees included
book sol                          # live order book, any key to exit
guard on                          # alert when the daily loss limit is hit
```

## Configuration

Set these in `~/.zshrc` **before** the source line:

| Variable | Default | Used by |
|---|---|---|
| `PHANTOM_GREETING` | `on` | greeting |
| `WHISPER` | `on` | whispered welcome |
| `REAL_SONG` | — | path to your audio file for `real` |
| `BELLS_AFTER` | `10` | seconds before `bells` notifies |
| `OSINT_HOME` | `~/osint/cases` | where cases are stored |
| `WEALTH_CUR` | `CHF` | base currency for `wealth`, `crypto`, `compound` |
| `SCALP_TAKER` / `SCALP_MAKER` | `0.05` / `0.02` | your OKX fees in %, set to your real tier |
| `SCALP_RISK` / `SCALP_LEV` | `10` / `10` | defaults for `pos` |
| `SCALP_MAX_LOSS` / `SCALP_MAX_TRADES` | `50` / `30` | daily limits for `guard` |
| `OKX_DOMAIN` | `www.okx.com` | OKX API domain if your region uses another one |

## Security

- **OKX keys live in macOS Keychain**, never in files or shell history. Create a key with
  **Read** permission only — these tools never place orders. `okx setup` saves it, `okx forget` removes it.
- Signed OKX headers are passed to `curl` through stdin, so they don't show up in the process list.
- `wealth` sends only currency codes and coin names to price APIs — your amounts never leave your Mac.
  Data is stored in `~/.config/phantom/` with `600` permissions.
- `recon` and `osint` are **passive**: they read public records and never scan or log into anything.
  `scanhome` only touches your own local network. People can only be the subject of a case via
  `osint new <name> --self` — your own footprint.
- Network services used: OKX, frankfurter.dev, CoinGecko (keyless), ipinfo.io, crt.sh, haveibeenpwned (opened in your browser only).

## Requirements

macOS with zsh (default since Catalina), `python3` and `git` from Xcode Command Line Tools.
Optional: `nmap` for `scanhome`.

## Update

```zsh
phantom update     # pulls the latest version from GitHub
phantom doctor     # checks dependencies, keys and leftovers in ~/.zshrc
```

See [CHANGELOG.md](CHANGELOG.md) for what changed.

## Uninstall

Remove the `source …/phantom.zsh` line from `~/.zshrc` and delete `~/.phantom-terminal`.
Your data stays in `~/osint` and `~/.config/phantom` until you delete them.

---

Not financial advice. Trade your plan.
