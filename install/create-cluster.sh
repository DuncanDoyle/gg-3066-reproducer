#!/bin/bash
# Creates a single-node minikube cluster. KUBECONFIG (from env.sh) points at a file in this
# project, so minikube writes the context there and ~/.kube/config stays untouched.
set -euo pipefail
. "$(dirname "$0")/env.sh"

minikube start -p "${MINIKUBE_PROFILE}" --driver=vfkit --cpus=4 --memory=8g
kubectl --context "${KUBE_CONTEXT}" get nodes
