#!/usr/bin/env bash
# mcdns: point a Minecraft address at a server through Cloudflare DNS.
#
#   mcdns server.example.com -p 25566            # IP = this machine's public IP
#   mcdns server.example.com -p 25566 -i 1.2.3.4
#   mcdns server.example.com --delete
#
set -euo pipefail

usage() { echo "usage: mcdns NAME [-p PORT] [-i IP] [--delete]" >&2; exit 2; }

name="" port=25565 ip="" delete=0
while [ $# -gt 0 ]; do
  case "$1" in
    -p|--port) port="${2:?}"; shift 2 ;;
    -i|--ip) ip="${2:?}"; shift 2 ;;
    -d|--delete) delete=1; shift ;;
    -h|--help) usage ;;
    -*) usage ;;
    *) [ -z "$name" ] || usage; name="$1"; shift ;;
  esac
done
[ -n "$name" ] || usage
[[ "$port" =~ ^[0-9]+$ ]] && [ "$port" -ge 1 ] && [ "$port" -le 65535 ] || { echo "bad port: $port" >&2; exit 2; }
: "${CF_API_TOKEN:?set CF_API_TOKEN to a Cloudflare API token with Zone:DNS:Edit}"
for c in curl jq; do command -v "$c" >/dev/null || { echo "needs $c" >&2; exit 1; }; done

api() {  # api METHOD PATH [JSON]
  local out
  out=$(curl -sS -X "$1" "https://api.cloudflare.com/client/v4$2" \
    -H "Authorization: Bearer $CF_API_TOKEN" -H "Content-Type: application/json" ${3:+--data "$3"})
  if [ "$(jq -r .success <<<"$out")" != true ]; then
    echo "Cloudflare said: $(jq -c '.errors' <<<"$out")" >&2; exit 1
  fi
  printf '%s' "$out"
}

# The zone is the longest suffix of NAME that Cloudflare has (handles foo.bar.co.uk).
zone_id="" zone=""
rest="$name"
while [[ "$rest" == *.* ]]; do
  zid=$(api GET "/zones?name=$rest" | jq -r '.result[0].id // empty')
  if [ -n "$zid" ]; then zone_id=$zid zone=$rest; break; fi
  rest="${rest#*.}"
done
[ -n "$zone_id" ] || { echo "no Cloudflare zone found for $name" >&2; exit 1; }

srv="_minecraft._tcp.$name"
record_id() { api GET "/zones/$zone_id/dns_records?type=$1&name=$2" | jq -r '.result[0].id // empty'; }

upsert() {  # upsert TYPE NAME JSON
  local id; id=$(record_id "$1" "$2")
  if [ -n "$id" ]; then api PUT "/zones/$zone_id/dns_records/$id" "$3" >/dev/null; echo "updated $1 $2"
  else api POST "/zones/$zone_id/dns_records" "$3" >/dev/null; echo "created $1 $2"; fi
}
remove() {  # remove TYPE NAME
  local id; id=$(record_id "$1" "$2")
  if [ -n "$id" ]; then api DELETE "/zones/$zone_id/dns_records/$id" >/dev/null; echo "deleted $1 $2"; fi
}

if [ "$delete" = 1 ]; then
  remove SRV "$srv"; remove A "$name"; exit 0
fi

if [ -z "$ip" ]; then
  ip=$(curl -4 -sS https://api.ipify.org)
  echo "using this machine's public IP: $ip"
fi
[[ "$ip" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "bad IPv4 address: $ip" >&2; exit 2; }

upsert A "$name" "$(jq -nc --arg n "$name" --arg ip "$ip" '{type:"A",name:$n,content:$ip,ttl:1,proxied:false,comment:"minecraft (mcdns)"}')"
if [ "$port" = 25565 ]; then
  remove SRV "$srv"
else
  upsert SRV "$srv" "$(jq -nc --arg n "$srv" --arg t "$name" --argjson p "$port" \
    '{type:"SRV",name:$n,ttl:1,comment:"minecraft (mcdns)",data:{priority:0,weight:5,port:$p,target:$t}}')"
fi
echo "players connect to: $name (zone $zone, port $port)"
