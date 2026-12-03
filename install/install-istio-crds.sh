#!/bin/bash
# Installs only the Istio CRDs. kgateway's ServiceEntry plugin reads ServiceEntries and
# WorkloadEntries directly, so istiod, ztunnel and peering are not needed to show the bug.
set -euo pipefail
. "$(dirname "$0")/env.sh"

helm repo add istio https://istio-release.storage.googleapis.com/charts >/dev/null 2>&1 || true
helm repo update istio >/dev/null
helm upgrade --install istio-base istio/base \
  --kube-context "${KUBE_CONTEXT}" \
  --version "${ISTIO_VERSION}" \
  --namespace istio-system --create-namespace \
  --wait
