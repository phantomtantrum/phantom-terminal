
# ── scalp: tools for scalping on OKX perpetual swaps ──────────────
#   pairs                       best pairs to scalp right now
#   book btc                    live order book · imbalance · walls
#   tape btc                    live trades · buy/sell delta · big prints
#   pos btc 81200 80950 [risk] [lev] [--maker]    fee-aware position size
#   guard · guard on · guard off   daily loss / trades limit (your OKX read-only key)
# Market data: public OKX API, no key. guard: your key from Keychain (okx setup).

SCALP_TAKER=${SCALP_TAKER:-0.05}      # taker fee, %  — set to your real OKX fees
SCALP_MAKER=${SCALP_MAKER:-0.02}      # maker fee, %
SCALP_RISK=${SCALP_RISK:-10}          # default risk per trade, USDT
SCALP_LEV=${SCALP_LEV:-10}            # default leverage
SCALP_MAX_LOSS=${SCALP_MAX_LOSS:-50}  # daily loss limit, USDT
SCALP_MAX_TRADES=${SCALP_MAX_TRADES:-30}

_scalp() { python3 -c "$_SCALP_PY" "$@" }
pairs() { _scalp pairs "$@" }
book()  { _scalp book "$@" }
tape()  { _scalp tape "$@" }
pos()   { _scalp size "$@" }

guard() {
  local pidf=~/.config/phantom/guard.pid
  mkdir -p ~/.config/phantom
  case $1 in
    on)
      [[ -f $pidf ]] && kill -0 $(<$pidf) 2>/dev/null && { print -P "%F{242}guard already running%f"; return 0 }
      ( while true; do _guard_run --quiet; sleep 60; done ) &!
      print $! > $pidf
      print -P "%F{114}✓%f guard on · checks every minute · loss limit $SCALP_MAX_LOSS USDT · max $SCALP_MAX_TRADES trades"
      print -P "%F{242}  works while this Mac is awake and a Terminal window is open%f" ;;
    off)
      [[ -f $pidf ]] && kill $(<$pidf) 2>/dev/null; rm -f $pidf
      print -P "%F{114}✓%f guard off" ;;
    *)
      _guard_run ;;
  esac
}
_guard_run() {
  local svc=${_OKX_SVC:-phantom-okx} k s p
  k=$(security find-generic-password -s $svc -a key -w 2>/dev/null) || { print "no OKX keys yet · run: okx setup"; return 1 }
  s=$(security find-generic-password -s $svc -a secret -w 2>/dev/null)
  p=$(security find-generic-password -s $svc -a pass -w 2>/dev/null)
  OKX_KEY=$k OKX_SECRET=$s OKX_PASS=$p GUARD_STATE=~/.config/phantom/guard.state _scalp guard "$@"
}

_SCALP_PY='
import os, sys, json, time, subprocess, datetime, hmac, hashlib, base64
BASE = "https://" + os.environ.get("OKX_DOMAIN", "www.okx.com")
args = sys.argv[1:]
mode = args[0] if args else ""
rest = [a for a in args[1:] if not a.startswith("--")]
flags = [a for a in args[1:] if a.startswith("--")]
TAKER = float(os.environ.get("SCALP_TAKER", "0.05")) / 100
MAKER = float(os.environ.get("SCALP_MAKER", "0.02")) / 100

def C(n): return "\033[38;5;" + str(n) + "m"
E = "\033[0m"
G, R, L, V, D, Y = C(114), C(167), C(141), C(183), C(242), C(179)
def die(msg):
    print(R + "✗ " + E + msg)
    sys.exit(1)
def usd(x):
    a, sg = abs(x), ("-" if x < 0 else "")
    if a >= 1e9: return sg + "${:.2f}B".format(a / 1e9)
    if a >= 1e6: return sg + "${:.2f}M".format(a / 1e6)
    if a >= 1e3: return sg + "${:.0f}k".format(a / 1e3)
    return sg + "${:.0f}".format(a)
def px(x):
    return "{:,.2f}".format(x) if x >= 100 else ("{:,.4f}".format(x) if x >= 1 else "{:.6f}".format(x))
def inst_of(s):
    s = s.upper()
    return s if "-" in s else s + "-USDT-SWAP"

def get(path):
    r = subprocess.run(["curl", "-s", "--max-time", "8", BASE + path], capture_output=True, text=True)
    try:
        d = json.loads(r.stdout)
    except Exception:
        return None
    return d.get("data") if str(d.get("code")) == "0" else None

def instrument(inst):
    d = get("/api/v5/public/instruments?instType=SWAP&instId=" + inst)
    if not d:
        die("unknown instrument " + inst + " (try: btc, eth, sol or BTC-USDT-SWAP)")
    i = d[0]
    return float(i["ctVal"]), float(i["lotSz"]), float(i["minSz"]), float(i["tickSz"])

def live(render, interval):
    import termios, tty, select
    fd = sys.stdin.fileno()
    old = termios.tcgetattr(fd)
    sys.stdout.write("\033[?1049h\033[?25l")
    try:
        tty.setcbreak(fd)
        while True:
            frame = render()
            sys.stdout.write("\033[H" + frame + "\n" + D + "any key to exit" + E + "\033[J")
            sys.stdout.flush()
            r, _, _ = select.select([sys.stdin], [], [], interval)
            if r:
                sys.stdin.read(1)
                break
    except KeyboardInterrupt:
        pass
    finally:
        termios.tcsetattr(fd, termios.TCSADRAIN, old)
        sys.stdout.write("\033[?25h\033[?1049l")
        sys.stdout.flush()

# ── pairs: what to scalp now ──────────────────────────────────────
if mode == "pairs":
    t = get("/api/v5/market/tickers?instType=SWAP")
    if not t:
        die("no answer from OKX")
    rows = []
    for x in t:
        if not x["instId"].endswith("-USDT-SWAP"):
            continue
        try:
            last, bid, ask, op = float(x["last"]), float(x["bidPx"]), float(x["askPx"]), float(x["open24h"])
            turnover = float(x["volCcy24h"]) * last
        except (ValueError, KeyError):
            continue
        if last <= 0 or bid <= 0 or ask <= 0:
            continue
        rows.append({"inst": x["instId"], "last": last, "turn": turnover,
                     "spread": (ask - bid) / ((ask + bid) / 2) * 1e4, "ch": (last / op - 1) * 100 if op else 0})
    rows = sorted(rows, key=lambda r: -r["turn"])[:15]
    print(D + "measuring 1m volatility …" + E, end="\r")
    for r in rows:
        k = get("/api/v5/market/candles?instId=" + r["inst"] + "&bar=1m&limit=30") or []
        ranges = [(float(c[2]) - float(c[3])) / float(c[4]) * 1e4 for c in k if float(c[4]) > 0]
        r["atr"] = sum(ranges) / len(ranges) if ranges else 0
        r["score"] = r["atr"] / max(r["spread"], 0.5)
        time.sleep(0.06)
    rows.sort(key=lambda r: -r["score"])
    top = max(r["score"] for r in rows) or 1
    print("\033[K")
    print(L + "✦ scalp pairs" + E + D + " · top 15 by volume · ranked by 1m range ÷ spread" + E)
    print(D + "{:<10} {:>9} {:>8} {:>9} {:>8}  {}".format("pair", "24h vol", "spread", "1m range", "24h", "score") + E)
    for r in rows[:10]:
        name = r["inst"].replace("-USDT-SWAP", "")
        chc = G if r["ch"] >= 0 else R
        bar = L + "█" * max(1, int(r["score"] / top * 12)) + E
        print("{:<10} {:>9} {:>6.1f}bp {:>7.1f}bp {}{:>+7.1f}%{}  {}".format(name, usd(r["turn"]), r["spread"], r["atr"], chc, r["ch"], E, bar))
    print(D + "1m range = average size of a 1-minute candle · higher score = more movement per unit of spread" + E)

# ── book: live order book ─────────────────────────────────────────
elif mode == "book":
    inst = inst_of(rest[0] if rest else "btc")
    ct, _, _, _ = instrument(inst)
    def render():
        d = get("/api/v5/market/books?instId=" + inst + "&sz=20")
        if not d:
            return R + "no data from OKX, retrying …" + E
        asks = [(float(a[0]), float(a[1]) * ct * float(a[0])) for a in d[0]["asks"]]
        bids = [(float(b[0]), float(b[1]) * ct * float(b[0])) for b in d[0]["bids"]]
        if not asks or not bids:
            return D + "empty book" + E
        peak = max(v for _, v in asks[:10] + bids[:10]) or 1
        wall = max(asks + bids, key=lambda x: x[1])
        lines = [L + "✦ book " + E + V + inst + E + D + " · " + datetime.datetime.now().strftime("%H:%M:%S") + E, ""]
        for p, v in reversed(asks[:10]):
            mark = Y + " ◀ wall" + E if (p, v) == wall else ""
            lines.append(R + "{:>12}  {:<22}".format(px(p), "█" * max(1, int(v / peak * 22))) + E + " {:>7}".format(usd(v)) + mark)
        sp = asks[0][0] - bids[0][0]
        mid = (asks[0][0] + bids[0][0]) / 2
        lines.append(D + "   ── spread {:g} · {:.2f} bp ──".format(round(sp, 10), sp / mid * 1e4) + E)
        for p, v in bids[:10]:
            mark = Y + " ◀ wall" + E if (p, v) == wall else ""
            lines.append(G + "{:>12}  {:<22}".format(px(p), "█" * max(1, int(v / peak * 22))) + E + " {:>7}".format(usd(v)) + mark)
        bsum, asum = sum(v for _, v in bids), sum(v for _, v in asks)
        imb = bsum / (bsum + asum) * 100
        n = int(imb / 5)
        verdict = "buyers stronger" if imb > 55 else ("sellers stronger" if imb < 45 else "balanced")
        lines += ["", "imbalance (20 levels)  " + G + "█" * n + R + "█" * (20 - n) + E + "  bids {:.0f}% · {}".format(imb, verdict)]
        return "\n".join(lines)
    live(render, 1.0)

# ── tape: live trades and delta ───────────────────────────────────
elif mode == "tape":
    inst = inst_of(rest[0] if rest else "btc")
    ct, _, _, _ = instrument(inst)
    seen, trades, cvd = set(), [], [0.0]
    big = float(os.environ.get("SCALP_BIG", "0") or 0)
    def render():
        d = get("/api/v5/market/trades?instId=" + inst + "&limit=100") or []
        for t in reversed(d):
            if t["tradeId"] in seen:
                continue
            seen.add(t["tradeId"])
            v = float(t["sz"]) * ct * float(t["px"])
            trades.append((int(t["ts"]), t["side"], float(t["px"]), v))
            cvd[0] += v if t["side"] == "buy" else -v
        now = time.time() * 1000
        del trades[:max(0, len(trades) - 3000)]
        last60 = [t for t in trades if now - t[0] <= 60000]
        buy = sum(t[3] for t in last60 if t[1] == "buy")
        sell = sum(t[3] for t in last60 if t[1] == "sell")
        sizes = sorted(t[3] for t in trades[-500:]) or [0]
        thr = big or sizes[int(len(sizes) * 0.95)]
        lines = [L + "✦ tape " + E + V + inst + E + D + " · " + datetime.datetime.now().strftime("%H:%M:%S") + E, ""]
        for ts, side, p, v in sorted(trades[-300:])[-14:][::-1]:
            t_s = datetime.datetime.fromtimestamp(ts / 1000).strftime("%H:%M:%S")
            col = G if side == "buy" else R
            flag = Y + "  ◆ big" + E if v >= thr and v > 0 else ""
            lines.append(D + t_s + E + "  " + col + "{:<4}".format(side.upper()) + E + "  {:>12}  {:>8}".format(px(p), usd(v)) + flag)
        tot = buy + sell or 1
        n = int(buy / tot * 20)
        lines += ["", "last 60s   " + G + "█" * n + R + "█" * (20 - n) + E + "  buy " + usd(buy) + " · sell " + usd(sell),
                  "delta 60s  " + (G if buy >= sell else R) + usd(buy - sell) + E + "     cvd since start  " + (G if cvd[0] >= 0 else R) + usd(cvd[0]) + E,
                  D + "big print ≥ " + usd(thr) + (" (SCALP_BIG)" if big else " (top 5% of recent trades)") + E]
        return "\n".join(lines)
    live(render, 1.0)

# ── size: fee-aware position size ─────────────────────────────────
elif mode == "size":
    if len(rest) < 3:
        die("usage: pos btc <entry> <stop> [risk USDT] [leverage] [--maker]")
    inst = inst_of(rest[0])
    try:
        entry, stop = float(rest[1]), float(rest[2])
        risk = float(rest[3]) if len(rest) > 3 else float(os.environ.get("SCALP_RISK", "10"))
        lev = float(rest[4]) if len(rest) > 4 else float(os.environ.get("SCALP_LEV", "10"))
    except ValueError:
        die("numbers only: pos btc 81200 80950 10 20")
    if entry == stop:
        die("stop must differ from entry")
    ct, lot, mins, tick = instrument(inst)
    long = stop < entry
    fin = MAKER if "--maker" in flags else TAKER
    fout = TAKER
    dist = abs(entry - stop)
    qty_ideal = risk / (dist + entry * fin + stop * fout)
    contracts = int(qty_ideal / ct / lot) * lot
    if contracts < mins:
        die("too small: needs {} contracts, minimum is {} · raise risk or widen stop".format(round(qty_ideal / ct, 4), mins))
    qty = contracts * ct
    notional = qty * entry
    fee_in = notional * fin
    loss = qty * dist + fee_in + qty * stop * fout
    def target(k):
        want = k * loss
        if long:
            return (want + qty * entry * (1 + fin)) / (qty * (1 - fout))
        return (qty * entry * (1 - fin) - want) / (qty * (1 + fout))
    be = target(0)
    mmr = 0.005
    liq = entry * (1 - 1 / lev + mmr) if long else entry * (1 + 1 / lev - mmr)
    side = G + "LONG" + E if long else R + "SHORT" + E
    print()
    print(L + "✦ size " + E + V + inst + E + "  " + side + D + "  fees in {:.3f}% / out {:.3f}%".format(fin * 100, fout * 100) + E)
    print(V + "entry     " + E + px(entry) + "    " + V + "stop " + E + px(stop) + D + "  ({:.2f}%)".format(dist / entry * 100) + E)
    print(V + "size      " + E + L + "{:g} contracts".format(contracts) + E + "  = {:g} {}  ≈ {:,.0f} USDT".format(round(qty, 8), inst.split("-")[0], notional))
    print(V + "margin    " + E + "{:,.2f} USDT at {:g}x".format(notional / lev, lev))
    print(V + "risk      " + E + R + "−{:.2f} USDT".format(loss) + E + D + " at stop, fees included (target {:.2f})".format(risk) + E)
    print(V + "fees      " + E + "{:.2f} USDT round trip".format(fee_in + qty * stop * fout) + D + " · breakeven " + px(be) + E)
    print()
    for k in (1, 2, 3):
        print(V + "target {}R ".format(k) + E + px(target(k)) + "  " + G + "+{:.2f} USDT".format(k * loss) + E + D + " net" + E)
    warn = (long and liq >= stop) or ((not long) and liq <= stop)
    print()
    print(V + "liq ≈     " + E + px(liq) + ("  " + R + "⚠ before your stop — lower leverage" + E if warn else "  " + G + "beyond stop ✓" + E))
    print(D + "liquidation is an estimate (isolated, ~0.5% maintenance) · not financial advice" + E)

# ── guard: daily limits from your account ─────────────────────────
elif mode == "guard":
    quiet = "--quiet" in flags
    KEY, SEC, PAS = os.environ["OKX_KEY"], os.environ["OKX_SECRET"], os.environ["OKX_PASS"]
    def api(path):
        now = datetime.datetime.now(datetime.timezone.utc)
        ts = now.strftime("%Y-%m-%dT%H:%M:%S.") + "{:03d}Z".format(now.microsecond // 1000)
        sig = base64.b64encode(hmac.new(SEC.encode(), (ts + "GET" + path).encode(), hashlib.sha256).digest()).decode()
        hdr = ["OK-ACCESS-KEY: " + KEY, "OK-ACCESS-SIGN: " + sig, "OK-ACCESS-TIMESTAMP: " + ts, "OK-ACCESS-PASSPHRASE: " + PAS]
        r = subprocess.run(["curl", "-s", "--max-time", "15", "-H", "@-", BASE + path], input="\n".join(hdr) + "\n", capture_output=True, text=True)
        try:
            d = json.loads(r.stdout)
        except Exception:
            return None
        return d.get("data") if str(d.get("code")) == "0" else None
    max_loss = float(os.environ.get("SCALP_MAX_LOSS", "50"))
    max_trades = int(float(os.environ.get("SCALP_MAX_TRADES", "30")))
    midnight = datetime.datetime.now().replace(hour=0, minute=0, second=0, microsecond=0)
    start = int(midnight.timestamp() * 1000)
    rows, after = [], str(int(time.time() * 1000))
    for _ in range(10):
        data = api("/api/v5/account/positions-history?limit=100&after=" + after)
        if data is None:
            if not quiet: die("no answer from OKX")
            sys.exit(1)
        if not data:
            break
        rows += [p for p in data if int(p.get("uTime") or 0) >= start]
        last = int(data[-1].get("uTime") or 0)
        if len(data) < 100 or last < start:
            break
        after = str(last)
    open_pos = api("/api/v5/account/positions") or []
    realized = sum(float(p.get("realizedPnl") or 0) for p in rows)
    upl = sum(float(p.get("upl") or 0) for p in open_pos)
    n = len(rows)
    recent = sorted(rows, key=lambda p: -int(p.get("uTime") or 0))[:3]
    tilt = len(recent) == 3 and all(float(p.get("realizedPnl") or 0) < 0 for p in recent)
    hit_loss = realized + min(upl, 0) <= -max_loss
    hit_trades = n >= max_trades
    alerts = []
    if hit_loss: alerts.append("Daily loss limit hit: {:.2f} USDT. Stop trading for today.".format(realized + min(upl, 0)))
    if hit_trades: alerts.append("{} trades today — limit reached. Step away.".format(n))
    if tilt: alerts.append("3 losses in a row. Take a 15 minute break.")
    keys = {}
    if hit_loss: keys["loss"] = alerts[0]
    if hit_trades: keys["trades"] = [a for a in alerts if "trades today" in a][0]
    if tilt: keys["tilt-" + str(recent[0].get("uTime"))] = alerts[-1]
    state_f = os.environ.get("GUARD_STATE", "")
    today = datetime.date.today().isoformat()
    sent = set()
    if state_f and os.path.exists(state_f):
        saved = open(state_f).read().split("\n")
        if saved and saved[0] == today:
            sent = set(saved[1:])
    for k, a in keys.items():
        if k not in sent:
            subprocess.run(["osascript", "-e", "display notification \"" + a + "\" with title \"guard\" sound name \"Basso\""], capture_output=True)
    if state_f:
        with open(state_f, "w") as fh:
            fh.write("\n".join([today] + sorted(sent | set(keys))))
    if quiet:
        sys.exit(0)
    print()
    print(L + "✦ guard" + E + D + " · today" + E)
    used = max(0.0, -(realized + min(upl, 0)))
    nb = min(20, int(used / max_loss * 20)) if max_loss else 0
    print(V + "realized   " + E + (G if realized >= 0 else R) + "{:+.2f} USDT".format(realized) + E + D + "   open {:+.2f}".format(upl) + E)
    print(V + "loss limit " + E + (R if nb >= 16 else Y if nb >= 10 else G) + "█" * nb + E + D + "░" * (20 - nb) + E + " {:.0f} / {:.0f} USDT".format(used, max_loss))
    tb = min(20, int(n / max_trades * 20)) if max_trades else 0
    print(V + "trades     " + E + (R if tb >= 16 else L) + "█" * tb + E + D + "░" * (20 - tb) + E + " {} / {}".format(n, max_trades))
    print()
    if alerts:
        for a in alerts:
            print(R + "■ " + E + a)
    else:
        print(G + "■ " + E + "within limits. Trade your plan.")
else:
    print(L + "scalp tools" + E)
    print("  pairs · book btc · tape btc · pos btc <entry> <stop> [risk] [lev] [--maker] · guard [on|off]")
'
