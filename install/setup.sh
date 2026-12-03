#!/bin/bash
set -euo pipefail
. "$(dirname "$0")/env.sh"
K="kubectl --context ${KUBE_CONTEXT}"
cd "${REPRO_DIR}"

printf "\nDeploy the Gateway ...\n"
$K create namespace ingress-gw --dry-run=client -o yaml | $K apply -f -
$K apply -f gateways/gw-parameters.yaml
$K apply -f gateways/gw.yaml

printf "\nDeploy httpbin (the workload behind the WorkloadEntries) ...\n"
$K create namespace httpbin --dry-run=client -o yaml | $K apply -f -
$K apply -f apis/httpbin.yaml
$K -n httpbin rollout status deploy/httpbin --timeout=180s

printf "\nDeploy the ServiceEntry and WorkloadEntries ...\n"
$K apply -f serviceentries/httpbin-mesh-internal.yaml
# Both WorkloadEntries point at the httpbin pod IP, so look it up and fill it in.
POD_IP=$($K -n httpbin get pod -l app=httpbin -o jsonpath='{.items[0].status.podIP}')
echo "httpbin pod IP: ${POD_IP}"
sed "s/__HTTPBIN_POD_IP__/${POD_IP}/g" workloadentries/httpbin-workloadentries.yaml | $K apply -f -

printf "\nDeploy the HTTPRoute ...\n"
$K apply -f routes/httpbin-mesh-internal-httproute.yaml

$K -n ingress-gw rollout status deploy/gw --timeout=180s
