
# ── finance: fx · crypto · compound · wealth ──────────────────────
# Network: api.frankfurter.dev (currency rates), api.coingecko.com (crypto prices).
# Only currency codes and coin names are sent — never your amounts.
# Your wealth data stays in ~/.config/phantom/wealth.tsv (readable only by you).

zmodload zsh/datetime
WEALTH_CUR=${WEALTH_CUR:-CHF}
WEALTH_FILE=${WEALTH_FILE:-$HOME/.config/phantom/wealth.tsv}

_fin_err() { print -P "%F{167}✗%f ${1//\%/%%}" >&2; return 1 }

# rate from one currency to another: _fx_rate EUR CHF
_fx_rate() {
  [[ ${1:u} == ${2:u} ]] && { print 1; return 0 }
  curl -s --max-time 8 "https://api.frankfurter.dev/v2/rate/${1:l}/${2:l}" |
    python3 -c 'import sys, json
try:
    print(float(json.load(sys.stdin)["rate"]))
except Exception:
    sys.exit(1)'
}

# fx — currency converter: fx 100 chf eur   ·   fx 100 chf  (→ EUR, USD, UAH)
fx() {
  local amt=${1/,/.} from=${2:u} rate t
  [[ $amt == <->(|.<->) && $from == [A-Z][A-Z][A-Z] ]] || { print "Usage: fx 100 chf eur   or   fx 100 chf"; return 1 }
  shift 2
  local -a targets=(${@:u})
  (( $#targets )) || targets=(EUR USD UAH)
  for t in $targets; do
    rate=$(_fx_rate $from $t) || { _fin_err "no rate for $from → $t"; continue }
    python3 -c 'import sys
a, r = float(sys.argv[1]), float(sys.argv[2])
print("\033[38;5;183m{:,.2f} {}\033[0m = \033[38;5;141m{:,.2f} {}\033[0m   \033[38;5;242mrate {:.4f}\033[0m".format(a, sys.argv[3], a * r, sys.argv[4], r))' $amt $rate $from $t
  done
  print -P "%F{242}frankfurter.dev · central bank rates%f"
}

# coin symbol → CoinGecko id (anything else is used as the id itself)
_cg_id() {
  case ${1:l} in
    btc) print bitcoin ;;   eth) print ethereum ;;  sol) print solana ;;   xrp) print ripple ;;
    ada) print cardano ;;   doge) print dogecoin ;; ton) print the-open-network ;;
    bnb) print binancecoin ;; usdt) print tether ;; usdc) print usd-coin ;; dot) print polkadot ;;
    ltc) print litecoin ;;  trx) print tron ;;      avax) print avalanche-2 ;; link) print chainlink ;;
    xmr) print monero ;;    *) print ${1:l} ;;
  esac
}
_cg_prices() {   # _cg_prices <currency> <id>...
  curl -s --max-time 10 "https://api.coingecko.com/api/v3/simple/price?ids=${(j:,:)@[2,-1]}&vs_currencies=${1:l}&include_24hr_change=true"
}

# crypto — prices and 24h change: crypto btc eth sol
crypto() {
  (( $# )) || set -- btc eth sol
  local cur=${CRYPTO_CUR:-$WEALTH_CUR} s
  local -a ids pairs
  for s in "$@"; do ids+=$(_cg_id $s); pairs+="${s:u}=$(_cg_id $s)"; done
  _cg_prices $cur $ids | python3 -c 'import sys, json
cur = sys.argv[1].lower()
try:
    d = json.load(sys.stdin)
except Exception:
    print("\033[38;5;167m✗\033[0m no answer from CoinGecko"); sys.exit(1)
if "status" in d:
    print("\033[38;5;167m✗\033[0m CoinGecko rate limit — wait a minute and try again"); sys.exit(1)
for p in sys.argv[2:]:
    sym, cid = p.split("=", 1)
    v = d.get(cid, {})
    if cur not in v:
        print("\033[38;5;183m{:<5}\033[0m \033[38;5;242mnot found (try the CoinGecko id)\033[0m".format(sym)); continue
    price, ch = v[cur], v.get(cur + "_24h_change") or 0
    fmt = "{:,.2f}" if price >= 1 else "{:.6f}"
    if ch >= 0: arrow = "\033[38;5;114m▲ {:.1f}%\033[0m".format(ch)
    else:       arrow = "\033[38;5;167m▼ {:.1f}%\033[0m".format(-ch)
    print("\033[38;5;183m{:<5}\033[0m {} {:>14}  {}".format(sym, cur.upper(), fmt.format(price), arrow))' $cur $pairs &&
  print -P "%F{242}CoinGecko · $(strftime '%H:%M' $EPOCHSECONDS)%f"
}

# compound — compound interest: compound 5000 200 5% 10y
compound() {
  local p=${1/,/.} m=${2/,/.} r=${${3%\%}/,/.} y=${4%y}
  [[ $p == <->(|.<->) && $m == <->(|.<->) && $r == <->(|.<->) && $y == <-> ]] && (( y > 0 )) ||
    { print "Usage: compound <start> <monthly> <rate%> <years>y   e.g. compound 5000 200 5% 10y"; return 1 }
  python3 -c 'import sys
p, m, r, y = float(sys.argv[1]), float(sys.argv[2]), float(sys.argv[3]) / 100, int(sys.argv[4])
cur = sys.argv[5]
bal, rows = p, []
for month in range(1, y * 12 + 1):
    bal = bal * (1 + r / 12) + m
    if month % 12 == 0:
        rows.append((month // 12, bal))
step = 1 if y <= 10 else 5
top = rows[-1][1]
print()
for yr, b in rows:
    if yr % step == 0 or yr in (1, y):
        bar = "█" * max(1, int(b / top * 24))
        print("\033[38;5;242m{:>4}\033[0m \033[38;5;141m{:<24}\033[0m {:>14,.0f}".format("y" + str(yr), bar, b))
invested = p + m * 12 * y
print()
print("\033[38;5;183minvested\033[0m {} {:,.0f} · \033[38;5;183mgrowth\033[0m \033[38;5;114m+{:,.0f}\033[0m · \033[38;5;183mtotal\033[0m {} {:,.0f}".format(cur, invested, top - invested, cur, top))
print("\033[38;5;242mmonthly compounding · before taxes and fees · not financial advice\033[0m")' $p $m $r $y $WEALTH_CUR
}

# wealth — my net worth
wealth() {
  mkdir -p ${WEALTH_FILE:h}
  [[ -f $WEALTH_FILE ]] || { touch $WEALTH_FILE; chmod 600 $WEALTH_FILE }
  case $1 in
    add)        shift; _w_add "$@" ;;
    in)         _w_change "$2" "$3" 1 ;;
    out)        _w_change "$2" "$3" -1 ;;
    rm)         shift; _w_rm "$@" ;;
    history)    _w_show history ;;
    private|-p) _w_show private ;;
    '')         _w_show normal ;;
    *)          _w_help ;;
  esac
}

# wealth in / out — add to or subtract from an existing item
_w_change() {
  local name=$1 amt=${2/,/.} sign=$3
  [[ -n $name && $amt == <->(|.<->) ]] || { print "Usage: wealth in ubs 500   ·   wealth out ubs 200"; return 1 }
  LC_ALL=C awk -F'\t' -v n="$name" '$1 == n {f=1} END {exit !f}' "$WEALTH_FILE" ||
    { _fin_err "no item '$name' · create it first: wealth add cash $name $amt chf"; return 1 }
  local tmp=$(mktemp)
  LC_ALL=C awk -F'\t' -v OFS='\t' -v CONVFMT='%.10g' -v n="$name" -v d="$amt" -v s="$sign" \
    '$1 == n { $3 = $3 + s * d } { print }' "$WEALTH_FILE" > "$tmp" && cat "$tmp" > "$WEALTH_FILE"
  rm -f "$tmp"
  local now=$(LC_ALL=C awk -F'\t' -v n="$name" '$1 == n {print $3 " " $4}' "$WEALTH_FILE")
  if (( sign > 0 )); then print -P "%F{114}✓%f ${name//\%/%%} %F{114}+$amt%f → $now"
  else print -P "%F{114}✓%f ${name//\%/%%} %F{167}−$amt%f → $now"; fi
}

_w_help() {
  print -P "%F{141}wealth%f %F{242}· my net worth in $WEALTH_CUR%f"
  print -P "  %F{183}wealth%f                              show everything"
  print -P "  %F{183}wealth add%f cash ubs 12000 chf       bank account or cash"
  print -P "  %F{183}wealth add%f crypto ledger 0.15 btc   crypto"
  print -P "  %F{183}wealth add%f asset car 8000 chf       anything else of value"
  print -P "  %F{183}wealth add%f debt loan 5000 chf       debts are subtracted"
  print -P "  %F{183}wealth in%f ubs 500 · %F{183}wealth out%f ubs 200   add / subtract"
  print -P "  %F{183}wealth rm%f ubs   ·   %F{183}wealth private%f   ·   %F{183}wealth history%f"
}

_w_add() {
  local kind=$1 name=$2 amt=${3/,/.} unit=${4:u}
  [[ $kind == (cash|crypto|asset|debt) && -n $name && $amt == <->(|.<->) && -n $unit ]] || { _w_help; return 1 }
  local tmp=$(mktemp)
  awk -F'\t' -v n="$name" '$1 != n' "$WEALTH_FILE" > "$tmp" && cat "$tmp" > "$WEALTH_FILE"
  rm -f "$tmp"
  print -r -- "$name"$'\t'"$kind"$'\t'"$amt"$'\t'"$unit" >> "$WEALTH_FILE"
  print -P "%F{114}✓%f ${name//\%/%%} · $kind · $amt $unit"
}

_w_rm() {
  [[ -n $1 ]] || { _w_help; return 1 }
  awk -F'\t' -v n="$1" '$1 == n {f=1} END {exit !f}' "$WEALTH_FILE" || { _fin_err "no item '$1'"; return 1 }
  local tmp=$(mktemp)
  awk -F'\t' -v n="$1" '$1 != n' "$WEALTH_FILE" > "$tmp" && cat "$tmp" > "$WEALTH_FILE"
  rm -f "$tmp"
  print -P "%F{114}✓%f removed ${1//\%/%%}"
}

_w_show() {
  local mode=$1 hist=${WEALTH_FILE:r}-history.tsv cj='{}'
  local -a args ids
  if [[ $mode != history ]]; then
    [[ -s $WEALTH_FILE ]] || { print -P "%F{242}nothing yet · wealth add cash ubs 12000 chf%f"; return 0 }
    local name kind amt unit r
    local -A seen
    while IFS=$'\t' read -r name kind amt unit; do
      [[ -n $name ]] || continue
      if [[ $kind == crypto ]]; then
        ids+=$(_cg_id $unit); args+="@${unit:u}=$(_cg_id $unit)"
      elif [[ $unit != ${WEALTH_CUR:u} && -z ${seen[$unit]} ]]; then
        seen[$unit]=1
        if r=$(_fx_rate $unit $WEALTH_CUR); then args+="$unit=$r"; else args+="$unit=NA"; fi
      fi
    done < "$WEALTH_FILE"
    (( $#ids )) && cj=$(_cg_prices $WEALTH_CUR ${(u)ids})
  fi
  [[ -n $cj ]] || cj='{}'
  print -r -- "$cj" | python3 -c "$_W_PY" "$mode" "${WEALTH_CUR:u}" "$WEALTH_FILE" "$hist" $args
}

_W_PY='
import sys, json, os, datetime
mode, base, wfile, hfile = sys.argv[1:5]
rates, cids = {base: 1.0}, {}
for a in sys.argv[5:]:
    k, v = a.split("=", 1)
    if k.startswith("@"):
        cids[k[1:]] = v
    else:
        rates[k] = None if v == "NA" else float(v)
try:
    cg = json.load(sys.stdin)
except Exception:
    cg = {}
if not isinstance(cg, dict) or "status" in cg:
    cg = {}

def C(n): return "\033[38;5;" + str(n) + "m"
E = "\033[0m"
def money(x): return "{:,.2f}".format(x)
today = datetime.date.today().isoformat()

def read_hist():
    rows = []
    if os.path.exists(hfile):
        for line in open(hfile):
            parts = line.strip().split("\t")
            if len(parts) == 2:
                rows.append((parts[0], float(parts[1])))
    return rows

if mode == "history":
    rows = read_hist()[-40:]
    if not rows:
        print(C(242) + "no history yet · run wealth to save the first snapshot" + E)
        sys.exit(0)
    vals = [v for _, v in rows]
    lo, hi = min(vals), max(vals)
    ticks = "▁▂▃▄▅▆▇█"
    spark = "".join(ticks[0 if hi == lo else int((v - lo) / (hi - lo) * 7)] for v in vals)
    print()
    print(C(141) + "✦ net worth history" + E + C(242) + " · " + str(len(rows)) + " snapshots" + E)
    print()
    print("  " + C(141) + spark + E)
    print()
    print(C(183) + "first " + E + rows[0][0] + "   " + base + " " + money(rows[0][1]))
    print(C(183) + "last  " + E + rows[-1][0] + "   " + base + " " + money(rows[-1][1]))
    print(C(183) + "low   " + E + base + " " + money(lo) + "   " + C(183) + "high " + E + base + " " + money(hi))
    sys.exit(0)

items = []
for line in open(wfile):
    parts = line.rstrip("\n").split("\t")
    if len(parts) != 4:
        continue
    name, kind, amt, unit = parts
    amt, unit, ch = float(amt), unit.upper(), None
    if kind == "crypto":
        coin = cg.get(cids.get(unit, unit.lower()), {})
        price = coin.get(base.lower())
        ch = coin.get(base.lower() + "_24h_change")
        val = None if price is None else amt * price
    else:
        r = rates.get(unit)
        val = None if r is None else amt * r
    if kind == "debt" and val is not None:
        val = -abs(val)
    items.append((name, kind, amt, unit, val, ch))

private = mode == "private"
mask = "•••••"
groups = [("cash", "cash"), ("crypto", "crypto"), ("asset", "assets"), ("debt", "debts")]
total = sum(it[4] for it in items if it[4] is not None)
positive = sum(it[4] for it in items if it[4] is not None and it[4] > 0) or 1.0

print()
print(C(141) + "✦ my wealth" + E + C(242) + " · " + base + " · " + datetime.datetime.now().strftime("%d %b %Y %H:%M") + E)
for kind, label in groups:
    rows = [it for it in items if it[1] == kind]
    if not rows:
        continue
    sub = sum(it[4] for it in rows if it[4] is not None)
    print()
    print(C(183) + label + E + C(242) + ("" if private else "   " + base + " " + money(sub)) + E)
    for name, k, amt, unit, val, ch in rows:
        amount_s = ("{:.8g}".format(amt) if k == "crypto" else money(amt)) + " " + unit
        if val is None:
            val_s = C(167) + "no price" + E
        else:
            val_s = mask if private else money(val)
        extra = ""
        if ch is not None:
            if ch >= 0: extra = "  " + C(114) + "▲ {:.1f}%".format(ch) + E
            else:       extra = "  " + C(167) + "▼ {:.1f}%".format(-ch) + E
        print("  {:<14} {:>22} {:>16}{}".format(name[:14], mask if private else amount_s, val_s, extra))

hist = read_hist()
prev = None
for d, v in reversed(hist):
    if d != today:
        prev = (d, v)
        break
change = ""
if prev and not private:
    diff = total - prev[1]
    sign = C(114) + "▲ +" if diff >= 0 else C(167) + "▼ -"
    change = "   " + sign + money(abs(diff)) + E + C(242) + " since " + prev[0] + E

print()
print(C(242) + "─" * 58 + E)
print(C(141) + "net worth" + E + "   " + base + " " + (mask if private else money(total)) + change)
print()
for kind, label in groups[:3]:
    s = sum(it[4] for it in items if it[1] == kind and it[4] is not None and it[4] > 0)
    if s <= 0:
        continue
    pct = s / positive * 100
    print("  {:<7} {}{:<20}{} {:>3.0f}%".format(label, C(141), "█" * max(1, int(pct / 5)), E, pct))

missing = [it[0] for it in items if it[4] is None]
if missing:
    print()
    print(C(179) + "⚠ no price for: " + ", ".join(missing) + " — not counted, snapshot not saved" + E)
else:
    rows = [r for r in hist if r[0] != today] + [(today, total)]
    with open(hfile, "w") as f:
        for d, v in rows:
            f.write(d + "\t" + "{:.2f}".format(v) + "\n")
    os.chmod(hfile, 0o600)
print(C(242) + "prices: frankfurter.dev · CoinGecko · your amounts never leave your Mac" + E)
'
