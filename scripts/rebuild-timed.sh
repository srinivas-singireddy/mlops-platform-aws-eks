#!/usr/bin/env bash
# Timed rebuild: apply -> ArgoCD converge -> [hold] -> preclean -> destroy -> verify-clean
# Appends one row to docs/rebuild-log.csv per run, pass or fail. Full output in logs/.
# Usage: task rebuild-timed [HOLD=1] [DRY_RUN=1]
# bash 3.2 compatible (macOS default): no mapfile, no associative arrays.
set -uo pipefail

cd "$(git rev-parse --show-toplevel)" || exit 2

HOLD="${HOLD:-0}"
DRY_RUN="${DRY_RUN:-0}"
DEPLOY_REPO="../mlops-platform-deploy"
EXPECTED_APPS="root alloy karpenter karpenter-config kube-prometheus-stack loki tempo"
CONVERGE_TIMEOUT=1800
RUN_ID="$(date -u +%Y%m%dT%H%M%SZ)"
LOG="logs/rebuild-${RUN_ID}.log"
CSV="docs/rebuild-log.csv"
[ "$DRY_RUN" = "1" ] && CSV="logs/rebuild-log-dry.csv"

mkdir -p logs
exec > >(tee -a "$LOG") 2>&1

T_apply=0; T_converge=0; T_hold=0; T_preclean=0; T_destroy=0; T_verify=0
FAILED_PHASE=""
ARGO_APPS=0

run() {
  if [ "$DRY_RUN" = "1" ]; then echo "DRY: $*"; sleep 1; return 0; fi
  "$@"
}

phase() {
  local name="$1"; shift
  local t0; t0=$(date +%s)
  echo "=== [$name] start $(date -u +%H:%M:%SZ)"
  "$@"
  local rc=$?
  local dur=$(( $(date +%s) - t0 ))
  printf -v "T_${name}" '%s' "$dur"
  echo "=== [$name] end rc=$rc ${dur}s"
  if [ "$rc" -ne 0 ] && [ -z "$FAILED_PHASE" ]; then FAILED_PHASE="$name"; fi
  return "$rc"
}

converge() {
  if [ "$DRY_RUN" = "1" ]; then echo "DRY: converge"; return 0; fi
  local deadline=$(( $(date +%s) + CONVERGE_TIMEOUT ))
  local green=0 status="" missing notready line a
  while [ "$(date +%s)" -lt "$deadline" ]; do
    status=$(kubectl get applications -n argocd -o json 2>/dev/null \
      | jq -r '.items[] | "\(.metadata.name) \(.status.sync.status // "-") \(.status.health.status // "-")"')
    missing=""; notready=""
    for a in $EXPECTED_APPS; do
      line=$(printf '%s\n' "$status" | grep "^$a " || true)
      if [ -z "$line" ]; then missing="$missing $a"
      elif [ "$line" != "$a Synced Healthy" ]; then notready="$notready $a"
      fi
    done
    if [ -z "$missing$notready" ]; then
      green=$((green+1))
      if [ "$green" -ge 2 ]; then
        ARGO_APPS=$(printf '%s\n' "$status" | grep -c .)
        echo "  all expected apps Synced/Healthy on 2 consecutive polls"
        return 0
      fi
    else
      green=0
      echo "  waiting: missing=[${missing# }] not-ready=[${notready# }]"
    fi
    sleep 15
  done
  echo "ERROR: ArgoCD apps not converged after ${CONVERGE_TIMEOUT}s:"
  printf '%s\n' "$status"
  return 1
}

destroy_tf() {
  run task -s destroy-platform && run task -s destroy-cluster && run task -s destroy-network
}

hold() {
  read -r -p ">>> HOLD: validate now, then press Enter to destroy... " _
}

# --- pre-flight: no CSV row on failure, nothing has run yet ---
IAC_BRANCH=$(git branch --show-current)
IAC_SHA=$(git rev-parse --short HEAD)
DEPLOY_SHA=$(git -C "$DEPLOY_REPO" ls-remote origin main | cut -c1-7)
DIRTY=$(git status --porcelain | grep -v -e '^?? tools/$' -e 'docs/rebuild-log.csv$' || true)
if [ -n "$DIRTY" ] && [ "$DRY_RUN" != "1" ]; then
  echo "ABORT: working tree not clean, recorded SHA would not match what ran:"
  echo "$DIRTY"
  exit 2
fi
if [ -z "$DEPLOY_SHA" ]; then echo "ABORT: could not read deploy repo origin/main"; exit 2; fi
echo "run=$RUN_ID iac=$IAC_BRANCH@$IAC_SHA deploy=main@$DEPLOY_SHA hold=$HOLD dry=$DRY_RUN"
task -s verify-clean || { echo "ABORT: account not clean before apply"; exit 2; }

START=$(date +%s)

# --- bring-up: a failure here skips straight to teardown ---
if phase apply run task -s apply && phase converge converge; then
  if [ "$HOLD" = "1" ]; then phase hold hold; fi
fi

# --- teardown: always runs ---
if ! { phase preclean run task -s k8s-preclean \
       && phase destroy destroy_tf \
       && phase verify run task -s verify-clean; }; then
  echo "!!! TEARDOWN INCOMPLETE - resources may still be billing. Investigate, then: task destroy"
fi

END=$(date +%s)
TOTAL=$(( END - START - T_hold ))
FALLBACKS=$(grep -c "force-stripping" "$LOG" || true)
RESULT=pass; [ -n "$FAILED_PHASE" ] && RESULT=fail
HANDS_OFF=no
if [ "$RESULT" = pass ] && [ "$HOLD" = 0 ] && [ "$FALLBACKS" = 0 ]; then HANDS_OFF=yes; fi

[ -f "$CSV" ] || echo "run_id,iac_branch,iac_sha,deploy_sha,hold,apply_s,converge_s,hold_s,preclean_s,destroy_s,verify_s,total_s,argocd_apps,fallbacks,result,failed_phase,hands_off" > "$CSV"
echo "$RUN_ID,$IAC_BRANCH,$IAC_SHA,$DEPLOY_SHA,$HOLD,$T_apply,$T_converge,$T_hold,$T_preclean,$T_destroy,$T_verify,$TOTAL,$ARGO_APPS,$FALLBACKS,$RESULT,$FAILED_PHASE,$HANDS_OFF" >> "$CSV"

echo "=== RESULT: $RESULT ${FAILED_PHASE:+(failed: $FAILED_PHASE)} total=${TOTAL}s hands_off=$HANDS_OFF"
echo "=== row appended to $CSV; full log $LOG"
[ "$RESULT" = pass ]