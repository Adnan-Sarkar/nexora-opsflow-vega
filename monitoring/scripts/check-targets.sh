#!/usr/bin/env bash
# Evidence for D4-04.2: every Prometheus target is up and every series carries team + env.
# Run INSIDE the DEV VM:  bash /opsflow/monitoring/scripts/check-targets.sh
# Writes /opsflow/d4-04-targets-<time>.log  (*.log is ignored by Git - attach it to Redmine)
set -uo pipefail
PROM="${PROM:-http://127.0.0.1:30090}"
LOG="${LOG:-/opsflow/d4-04-targets-$(date +%Y%m%d-%H%M).log}"
python3 - "$PROM" <<'PY' | tee "$LOG"
import json, sys, urllib.request, urllib.parse, datetime
prom = sys.argv[1]
def get(path, **q):
    url = prom + path + ("?" + urllib.parse.urlencode(q) if q else "")
    with urllib.request.urlopen(url, timeout=20) as r:
        return json.load(r)["data"]
print("D4-04 Prometheus check -", datetime.datetime.now().astimezone().isoformat(timespec="seconds"))
print("Prometheus:", prom)
bad = 0

print("\n1) Targets scraped by the team Prometheus (DEV VM)")
print(f"   {'job':<20} {'env':<5} {'team':<5} {'health':<7} {'instance':<28} error")
for t in sorted(get("/api/v1/targets")["activeTargets"], key=lambda t: (t["labels"].get("env",""), t["labels"]["job"])):
    l = t["labels"]
    print(f"   {l['job']:<20} {l.get('env','-'):<5} {l.get('team','-'):<5} {t['health']:<7} {l['instance']:<28} {t.get('lastError','')}")
    bad += t["health"] != "up"

print("\n2) up{team=\"vega\"} by environment (includes the PROD targets collected through federation)")
for s in sorted(get("/api/v1/query", query='up{team="vega"}')["result"], key=lambda s: (s["metric"].get("env",""), s["metric"]["job"])):
    m = s["metric"]; v = s["value"][1]
    print(f"   env={m.get('env','-'):<5} job={m['job']:<20} instance={m.get('instance',''):<28} up={v}")
    bad += v != "1"

print("\n3) Series without team or env label (must be 0)")
n = get("/api/v1/query", query='count({__name__=~".+",team=""} or {__name__=~".+",env=""}) or vector(0)')["result"]
cnt = n[0]["value"][1] if n else "0"; print("  ", cnt); bad += cnt != "0"

print("\n4) Application and workload metrics per environment")
for title, q in [
    ("backend replicas scraped", 'count by (env) (up{team="vega",job="opsflow-backend"})'),
    ("API requests (total)",     'sum by (env) (opsflow_http_requests_total{team="vega"})'),
    ("pod restarts (OpsFlow)",   'sum by (env) (kube_pod_container_status_restarts_total{team="vega",namespace=~"opsflow-.*"})'),
    ("ready pods (OpsFlow)",     'sum by (env) (kube_pod_status_ready{team="vega",namespace=~"opsflow-.*",condition="true"})'),
]:
    res = {s["metric"].get("env","-"): s["value"][1] for s in get("/api/v1/query", query=q)["result"]}
    print(f"   {title:<26} dev={res.get('dev','MISSING'):<8} prod={res.get('prod','MISSING')}")
    bad += ("dev" not in res) + ("prod" not in res)

print("\nRESULT:", "PASS - all targets up, DEV and PROD labelled" if bad == 0 else f"FAIL - {bad} problem(s) above")
sys.exit(1 if bad else 0)
PY
rc=${PIPESTATUS[0]}
echo "Saved: $LOG"
exit $rc
