
# ── okx: exact PnL and equity from your OKX account ───────────────
# Uses a READ-ONLY API key stored in macOS Keychain (never in files).
# Network: only www.okx.com (or OKX_DOMAIN). Headers go to curl via stdin.

(( $+functions[_fin_err] )) || _fin_err() { print -P "%F{167}✗%f ${1//\%/%%}" >&2; return 1 }
_OKX_SVC=phantom-okx

okx() {
  local svc=$_OKX_SVC demo=0 a
  for a in "$@"; do [[ $a == --demo ]] && { svc=$_OKX_SVC-demo; demo=1 }; done
  case $1 in
    setup)      _okx_setup $svc ;;
    forget)     for a in key secret pass; do security delete-generic-password -s $svc -a $a &>/dev/null; done
                print -P "%F{114}✓%f OKX keys removed from Keychain" ;;
    pnl|equity) _okx_run $svc $demo "$@" ;;
    *)          _okx_help ;;
  esac
}

_okx_help() {
  print -P "%F{141}okx%f %F{242}· PnL from your OKX account (read-only key)%f"
  print -P "  %F{183}okx setup%f                 save API key to Keychain"
  print -P "  %F{183}okx pnl%f [period]          today · yesterday · week · month · 7d · 30d"
  print -P "  %F{183}okx pnl%f 2026-11-01 2026-11-30   exact dates"
  print -P "  %F{183}okx equity%f                account value and change"
  print -P "  %F{242}add --notify for a macOS notification · --demo for demo trading%f"
  print -P "  %F{183}okx forget%f                remove keys from Keychain"
}

_okx_setup() {
  local svc=$1 k s p
  print -P "%F{141}OKX setup%f %F{242}· keys go to macOS Keychain, never into files%f"
  print -P "%F{242}okx.com → profile → API → create key · permission: Read only%f"
  read -r "k?API key: "
  read -rs "s?Secret key (hidden): "; print
  read -rs "p?Passphrase (hidden): "; print
  [[ -n $k && -n $s && -n $p ]] || { _fin_err "all three are needed"; return 1 }
  security add-generic-password -U -s $svc -a key    -w "$k" &&
  security add-generic-password -U -s $svc -a secret -w "$s" &&
  security add-generic-password -U -s $svc -a pass   -w "$p" || { _fin_err "couldn't save to Keychain"; return 1 }
  print -P "%F{114}✓%f saved to Keychain · try: okx pnl 7d"
}

_okx_run() {
  local svc=$1 demo=$2; shift 2
  local k s p
  k=$(security find-generic-password -s $svc -a key -w 2>/dev/null) || { _fin_err "no OKX keys yet · run: okx setup"; return 1 }
  s=$(security find-generic-password -s $svc -a secret -w 2>/dev/null)
  p=$(security find-generic-password -s $svc -a pass -w 2>/dev/null)
  mkdir -p ~/.config/phantom
  OKX_KEY=$k OKX_SECRET=$s OKX_PASS=$p OKX_DEMO=$demo OKX_HIST=~/.config/phantom/okx-equity.tsv \
    python3 -c "$_OKX_PY" "$@"
}

_OKX_PY='
import os, sys, json, time, hmac, hashlib, base64, subprocess, datetime, random
args = sys.argv[1:]
mode = args[0] if args else "pnl"
notify = "--notify" in args
rest = [a for a in args[1:] if not a.startswith("--")]
demo = os.environ.get("OKX_DEMO") == "1"
KEY, SEC, PAS = os.environ["OKX_KEY"], os.environ["OKX_SECRET"], os.environ["OKX_PASS"]
BASE = "https://" + os.environ.get("OKX_DOMAIN", "www.okx.com")
ME = os.environ.get("USER", "phantom")

def C(n): return "\033[38;5;" + str(n) + "m"
E = "\033[0m"
def die(msg):
    print(C(167) + "✗ " + E + msg)
    sys.exit(1)
def fmt(x): return ("+" if x > 0 else "") + "{:,.2f}".format(x)
def col(x): return C(114) if x > 0 else (C(167) if x < 0 else C(250))

def api(path):
    now = datetime.datetime.now(datetime.timezone.utc)
    ts = now.strftime("%Y-%m-%dT%H:%M:%S.") + "{:03d}Z".format(now.microsecond // 1000)
    sig = base64.b64encode(hmac.new(SEC.encode(), (ts + "GET" + path).encode(), hashlib.sha256).digest()).decode()
    hdr = ["OK-ACCESS-KEY: " + KEY, "OK-ACCESS-SIGN: " + sig, "OK-ACCESS-TIMESTAMP: " + ts, "OK-ACCESS-PASSPHRASE: " + PAS]
    if demo:
        hdr.append("x-simulated-trading: 1")
    r = subprocess.run(["curl", "-s", "--max-time", "15", "-H", "@-", BASE + path],
                       input="\n".join(hdr) + "\n", capture_output=True, text=True)
    try:
        d = json.loads(r.stdout)
    except Exception:
        die("no answer from OKX (network?)")
    if str(d.get("code")) != "0":
        die("OKX error " + str(d.get("code")) + ": " + str(d.get("msg")))
    return d.get("data") or []

def notify_mac(title, text, sound):
    script = "display notification \"" + text.replace("\"", "") + "\" with title \"" + title.replace("\"", "") + "\""
    if sound:
        script += " sound name \"Glass\""
    subprocess.run(["osascript", "-e", script], capture_output=True)

def period(rest):
    now = datetime.datetime.now()
    midnight = now.replace(hour=0, minute=0, second=0, microsecond=0)
    p = rest[0] if rest else "today"
    if p == "today":     return midnight, now, "today"
    if p == "yesterday": return midnight - datetime.timedelta(days=1), midnight, "yesterday"
    if p == "week":      return midnight - datetime.timedelta(days=midnight.weekday()), now, "this week"
    if p == "month":     return midnight.replace(day=1), now, "this month"
    if p.endswith("d") and p[:-1].isdigit():
        return now - datetime.timedelta(days=int(p[:-1])), now, "last " + p[:-1] + " days"
    try:
        s = datetime.datetime.strptime(p, "%Y-%m-%d")
        if len(rest) > 1:
            e = datetime.datetime.strptime(rest[1], "%Y-%m-%d") + datetime.timedelta(days=1)
            return s, e, p + " → " + rest[1]
        return s, now, p + " → now"
    except ValueError:
        die("period: today, yesterday, week, month, 7d, 30d, or 2026-11-01 2026-11-30")

def ms(dt): return int(dt.timestamp() * 1000)
def f(p, k):
    try: return float(p.get(k) or 0)
    except ValueError: return 0.0
def ccy(p):
    if p.get("ccy"): return p["ccy"]
    parts = (p.get("instId") or "?").split("-")
    return parts[1] if len(parts) > 1 and parts[1] in ("USDT", "USDC") else parts[0]

if mode == "pnl":
    s, e, label = period(rest)
    s_ms, e_ms = ms(s), ms(e)
    rows, after = [], str(e_ms)
    for _ in range(30):
        data = api("/api/v5/account/positions-history?limit=100&after=" + after)
        if not data:
            break
        rows += [p for p in data if s_ms <= int(p.get("uTime") or 0) <= e_ms]
        last = int(data[-1].get("uTime") or 0)
        if len(data) < 100 or last <= s_ms:
            break
        after = str(last)
        time.sleep(0.3)

    print()
    print(C(141) + "✦ OKX PnL" + E + C(242) + " · " + label + (" · demo" if demo else "") + E)
    if not rows:
        print(C(242) + "no closed positions in this period" + E)
        if notify:
            notify_mac("OKX · " + label, "No closed positions", False)
        sys.exit(0)

    wins = sum(1 for p in rows if f(p, "realizedPnl") > 0)
    print(C(183) + "closed " + E + str(len(rows)) + C(242) + "   wins " + E + str(wins)
          + C(242) + " · losses " + E + str(len(rows) - wins)
          + C(242) + " · win rate " + E + "{:.0f}%".format(wins * 100.0 / len(rows)))

    totals = {}
    for p in rows:
        t = totals.setdefault(ccy(p), [0.0, 0.0, 0.0, 0.0])
        t[0] += f(p, "realizedPnl"); t[1] += f(p, "pnl"); t[2] += f(p, "fee"); t[3] += f(p, "fundingFee")
    print()
    for c, t in totals.items():
        print(C(183) + "realized PnL  " + E + col(t[0]) + fmt(t[0]) + " " + c + E)
        print(C(242) + "  trading " + fmt(t[1]) + " · fees " + fmt(t[2]) + " · funding " + fmt(t[3]) + E)

    best = max(rows, key=lambda p: f(p, "realizedPnl"))
    worst = min(rows, key=lambda p: f(p, "realizedPnl"))
    print()
    print(C(183) + "best   " + E + "{:<18}".format(best.get("instId", "?")) + col(f(best, "realizedPnl")) + fmt(f(best, "realizedPnl")) + E)
    print(C(183) + "worst  " + E + "{:<18}".format(worst.get("instId", "?")) + col(f(worst, "realizedPnl")) + fmt(f(worst, "realizedPnl")) + E)

    by = {}
    for p in rows:
        k = p.get("instId", "?")
        by[k] = by.get(k, 0.0) + f(p, "realizedPnl")
    top = sorted(by.items(), key=lambda kv: -abs(kv[1]))[:5]
    peak = max(abs(v) for _, v in top) or 1.0
    print()
    for inst, v in top:
        print("  {:<18} ".format(inst) + col(v) + "{:<14}".format("█" * max(1, int(abs(v) / peak * 14))) + " " + fmt(v) + E)

    main_c, main = max(totals.items(), key=lambda kv: abs(kv[1][0]))
    total = main[0]
    good = ["Bag secured, " + ME + ".", "Green candles bow to you.", "The market paid you today.",
            "Quiet profits hit different.", "Another W in the books."]
    bad = ["Red day. Zoom out.", "Losses are tuition. Class dismissed.",
           "The market is closed for feelings.", "Reset, refocus, come back sharper."]
    msg = random.choice(good) if total > 0 else (random.choice(bad) if total < 0 else "Flat. Patience is a position too.")
    print()
    print(col(total) + "  " + msg + E)
    if notify:
        notify_mac("OKX · " + label, fmt(total) + " " + main_c + " · " + msg, total > 0)

elif mode == "equity":
    data = api("/api/v5/account/balance")
    eq = f(data[0] if data else {}, "totalEq")
    hfile = os.environ.get("OKX_HIST", "")
    today = datetime.date.today().isoformat()
    hist = []
    if hfile and os.path.exists(hfile):
        for line in open(hfile):
            parts = line.strip().split("\t")
            if len(parts) == 2:
                hist.append((parts[0], float(parts[1])))
    prev = next(((d, v) for d, v in reversed(hist) if d != today), None)
    print()
    print(C(141) + "✦ OKX equity" + E + C(242) + (" · demo" if demo else "") + E)
    line = C(183) + "total  " + E + "USD {:,.2f}".format(eq)
    if prev:
        line += "   " + col(eq - prev[1]) + fmt(eq - prev[1]) + E + C(242) + " since " + prev[0] + E
    print(line)
    print(C(242) + "includes open positions, spot balances, deposits and withdrawals" + E)
    if hfile and not demo:
        keep = [r for r in hist if r[0] != today] + [(today, eq)]
        with open(hfile, "w") as fh:
            for d, v in keep:
                fh.write(d + "\t" + "{:.2f}".format(v) + "\n")
        os.chmod(hfile, 0o600)
    if notify:
        diff = (eq - prev[1]) if prev else 0.0
        notify_mac("OKX equity", "USD {:,.2f}".format(eq) + ("   " + fmt(diff) + " since " + prev[0] if prev else ""), diff > 0)
'
