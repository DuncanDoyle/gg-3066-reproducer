#!/bin/bash
set -euo pipefail
. "$(dirname "$0")/env.sh"

if [ -z "${ENT_KGATEWAY_LICENSE_KEY:-}" ]; then
  echo "Set ENT_KGATEWAY_LICENSE_KEY to your Solo Enterprise for kgateway license key."
  exit 1
fi

ENT_KGATEWAY_CRDS_URL="oci://us-docker.pkg.dev/solo-public/enterprise-kgateway/charts/enterprise-kgateway-crds"
ENT_KGATEWAY_URL="oci://us-docker.pkg.dev/solo-public/enterprise-kgateway/charts/enterprise-kgateway"

printf "\nApply Gateway API CRDs %s ...\n" "${K8S_GW_API_VERSION}"
kubectl --context "${KUBE_CONTEXT}" apply --server-side \
  -f "https://github.com/kubernetes-sigs/gateway-api/releases/download/${K8S_GW_API_VERSION}/experimental-install.yaml"

printf "\nInstall Solo Enterprise for kgateway CRDs %s ...\n" "${ENT_KGATEWAY_VERSION}"
helm upgrade --install enterprise-kgateway-crds "${ENT_KGATEWAY_CRDS_URL}" \
  --kube-context "${KUBE_CONTEXT}" \
  --version "${ENT_KGATEWAY_VERSION}" \
  --namespace "${ENT_KGATEWAY_SYSTEM_NAMESPACE}" --create-namespace

printf "\nInstall Solo Enterprise for kgateway %s ...\n" "${ENT_KGATEWAY_VERSION}"
helm upgrade --install enterprise-kgateway "${ENT_KGATEWAY_URL}" \
  --kube-context "${KUBE_CONTEXT}" \
  --version "${ENT_KGATEWAY_VERSION}" \
  --namespace "${ENT_KGATEWAY_SYSTEM_NAMESPACE}" --create-namespace \
  --set-string licensing.licenseKey="${ENT_KGATEWAY_LICENSE_KEY}" \
  -f "${REPRO_DIR}/install/ent-kgateway-helm-values.yaml" \
  --wait
