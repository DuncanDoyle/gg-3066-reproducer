#!/bin/bash
# Shows that kgateway programs a WorkloadEntry annotated `solo.io/endpoint-status: unheathy`
# as a HEALTHY Envoy endpoint, and that the gateway sends requests to it.
set -uo pipefail
. "$(dirname "$0")/install/env.sh"
K="kubectl --context ${KUBE_CONTEXT}"
REQUESTS=${REQUESTS:-20}

$K -n ingress-gw port-forward deploy/gw 19000:19000 >/dev/null 2>&1 &
PF_ADMIN=$!
$K -n ingress-gw port-forward svc/gw 8080:80 >/dev/null 2>&1 &
PF_GW=$!
trap 'kill ${PF_ADMIN} ${PF_GW} 2>/dev/null' EXIT
sleep 3

echo "=== 1. WorkloadEntries behind httpbin.httpbin.mesh.internal"
$K -n istio-system get workloadentry -l app=httpbin-peered \
  -o custom-columns='NAME:.metadata.name,ADDRESS:.spec.address,PORT:.spec.ports.http,ENDPOINT-STATUS:.metadata.annotations.solo\.io/endpoint-status'

echo
echo "=== 2. Gateway Envoy endpoints for the ServiceEntry cluster"
echo "Expected: only the :8080 endpoint, or :9999 marked unhealthy (/failed_eds_health)"
EPS=$(curl -s localhost:19000/clusters | grep -E '^istio-se_.*httpbin\.httpbin\.mesh\.internal.*::health_flags::')
echo "${EPS}"
if [ -z "${EPS}" ]; then
  echo "SETUP PROBLEM: no istio-se_ cluster for httpbin.httpbin.mesh.internal. Check the HTTPRoute status."
  exit 1
fi

echo
echo "=== 3. Send ${REQUESTS} requests through the gateway"
echo "Expected: all 200. Actual: about half are 503 (connection refused at the unhealthy endpoint)"
ok=0; fail=0
for _ in $(seq 1 "${REQUESTS}"); do
  code=$(curl -s -o /dev/null -w '%{http_code}' -H 'Host: api.example.com' localhost:8080/get)
  if [ "${code}" = "200" ]; then ok=$((ok+1)); else fail=$((fail+1)); fi
done
echo "200: ${ok}   non-200: ${fail}"

echo
if [ "${ok}" -eq 0 ]; then
  echo "SETUP PROBLEM: no request succeeded, so the healthy endpoint is not reachable either."
  exit 1
elif [ "${fail}" -gt 0 ]; then
  echo "BUG REPRODUCED: the gateway sent requests to the endpoint annotated unhealthy."
else
  echo "Not reproduced: no requests reached the endpoint annotated unhealthy."
fi
