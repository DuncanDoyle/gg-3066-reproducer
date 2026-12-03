#!/bin/sh
# Shared settings. Source it: `. install/env.sh`
# The cluster gets its own kubeconfig, so ~/.kube/config is never touched.

REPRO_DIR="$(cd "$(dirname "${BASH_SOURCE:-$0}")/.." && pwd)"
export REPRO_DIR

# Pick the SEFK line with SEFK_LINE=2.2 or SEFK_LINE=2.4 (default). Each line gets its own cluster.
#   SEFK 2.4.2  -> kgateway OSS v2.5.1               -> Gateway API v1.7.0
#   SEFK 2.2.12 -> kgateway OSS v2.3.12 (pseudo-ver) -> Gateway API v1.5.1
export SEFK_LINE="${SEFK_LINE:-2.4}"
case "${SEFK_LINE}" in
  2.2) export ENT_KGATEWAY_VERSION="2.2.12" K8S_GW_API_VERSION="v1.5.1" ;;
  2.4) export ENT_KGATEWAY_VERSION="2.4.2"  K8S_GW_API_VERSION="v1.7.0" ;;
  *) echo "Unsupported SEFK_LINE=${SEFK_LINE} (use 2.2 or 2.4)"; return 1 2>/dev/null || exit 1 ;;
esac
export ENT_KGATEWAY_SYSTEM_NAMESPACE="kgateway-system"

export MINIKUBE_PROFILE="gg-3066-${SEFK_LINE/./}"
export KUBECONFIG="${REPRO_DIR}/.kubeconfig"
export KUBE_CONTEXT="${MINIKUBE_PROFILE}"

# Only the Istio CRDs (ServiceEntry, WorkloadEntry) are needed; no istiod.
export ISTIO_VERSION="1.30.8"
