# ── here · scanhome · recon ───────────────────────────────────────

# here — open the current (or given) folder in Finder
here() { open "${1:-.}" }

# scanhome — list devices on your own home network (nmap required)
#   scanhome        quick, no password
#   scanhome full   more accurate, shows vendors (asks for your Mac password)
scanhome() {
  (( $+commands[nmap] )) || { print "nmap not found"; return 1 }
  local iface=$(route -n get default 2>/dev/null | awk '/interface:/{print $2}')
  local ip=$(ipconfig getifaddr "$iface" 2>/dev/null)
  [[ -n $ip ]] || { print "Couldn't detect your network — are you on Wi-Fi?"; return 1 }
  local net="${ip%.*}.0/24"
  print -P "%F{183}Scanning your network only: %F{141}$net%f"
  if [[ $1 == full ]]; then
    sudo nmap -sn "$net"
  else
    nmap -sn "$net"
  fi
}

# recon — passive OSINT report for a domain
#   whois · DNS · hosting (ipinfo.io) · SSL certificate · web server · subdomains (crt.sh)
_recon_h()  { print -P "\n%F{141}── $1 ──%f" }
_recon_kv() { print -nP "%F{183}${(r:10:)1}%f "; print -r -- "$2" }

recon() {
  local d=${1:l}; d=${d#*://}; d=${d%%/*}
  if [[ -z $d || ! $d =~ '^[a-z0-9.-]+\.[a-z]{2,}$' ]]; then
    print "Usage: recon example.com"; return 1
  fi
  print -P "%F{141}recon%f %F{183}$d%f %F{242}· passive OSINT · %D{%d %b %Y %H:%M}%f"

  _recon_h "WHOIS"
  local w=$(whois "$d" 2>/dev/null | grep -iE '^[[:space:]]*(registrar:|creation date|created|registry expiry date|expir|registrant (organization|country)|domain status)' | sed 's/^[[:space:]]*//' | awk '!seen[$0]++' | head -12)
  [[ -n $w ]] && print -r -- "$w" || print -P "%F{242}no public data%f"

  _recon_h "DNS"
  local t r
  for t in A AAAA MX NS TXT; do
    r=$(dig +short +time=3 +tries=1 "$d" "$t" 2>/dev/null)
    [[ -n $r ]] && { print -P "%F{183}$t%f"; print -r -- "$r" | sed 's/^/  /' }
  done

  local ip=$(dig +short "$d" A 2>/dev/null | grep -E '^[0-9.]+$' | head -1)
  if [[ -n $ip ]]; then
    _recon_h "Hosting · $ip"
    local info=$(curl -s --max-time 8 "https://ipinfo.io/$ip/json" | python3 -c '
import sys, json
try: d = json.load(sys.stdin)
except Exception: sys.exit(0)
for k in ("hostname", "org", "city", "region", "country"):
    if d.get(k): print(f"{k}\t{d[k]}")' 2>/dev/null)
    local k v
    while IFS=$'\t' read -r k v; do [[ -n $k ]] && _recon_kv "$k" "$v"; done <<< "$info"
  fi

  _recon_h "SSL certificate"
  local c=$(curl -svI --max-time 8 "https://$d" 2>&1 >/dev/null | grep -E '^\*[[:space:]]+(subject|issuer|start date|expire date):' | sed 's/^\*[[:space:]]*//')
  [[ -n $c ]] && print -r -- "$c" || print -P "%F{242}no HTTPS certificate found%f"

  _recon_h "Web server"
  curl -sIL --max-time 10 "https://$d" 2>/dev/null | tr -d '\r' | grep -iE '^(HTTP/|server:|x-powered-by:|via:|x-generator:|cf-ray:|strict-transport-security:|content-security-policy:)' | awk '!seen[tolower($0)]++' | cut -c1-100

  _recon_h "Subdomains · crt.sh"
  local s=$(curl -s --max-time 25 "https://crt.sh/?q=%25.$d&output=json" | python3 -c '
import sys, json
try: rows = json.load(sys.stdin)
except Exception: sys.exit(0)
names = set()
for r in rows:
    for n in r.get("name_value", "").split("\n"):
        n = n.strip().lower()
        if n and not n.startswith("*"): names.add(n)
print("\n".join(sorted(names)))' 2>/dev/null)
  if [[ -n $s ]]; then
    print -r -- "$s" | head -40 | sed 's/^/  /'
    local n=$(print -r -- "$s" | wc -l | tr -d ' ')
    (( n > 40 )) && print -P "%F{242}  …and $((n - 40)) more%f"
  else
    print -P "%F{242}no data (crt.sh is sometimes slow — try again later)%f"
  fi
  print
}
