# kgateway ignores `solo.io/endpoint-status` on WorkloadEntries

Reproducer for [solo-io/gloo-gateway#3066](https://github.com/solo-io/gloo-gateway/issues/3066).

Solo Istio peering marks a terminating remote pod by annotating its WorkloadEntry with `solo.io/endpoint-status: unheathy` (that misspelling is the real value). istiod and ztunnel treat it as unhealthy. Enterprise kgateway programs it as a `healthy` Envoy endpoint, so the gateway keeps sending requests to the terminating pod.

This runs on **one cluster, without istiod, ztunnel or peering**. kgateway reads ServiceEntries and WorkloadEntries directly, so the reproducer creates the objects that peering would generate:

| Resource | File | Role |
|---|---|---|
| ServiceEntry `autogen.httpbin.httpbin` | `serviceentries/httpbin-mesh-internal.yaml` | Same shape and labels as a peering-generated global service |
| WorkloadEntry `httpbin-healthy` | `workloadentries/httpbin-workloadentries.yaml` | httpbin pod IP, port 8080 (listening) |
| WorkloadEntry `httpbin-unhealthy` | same file | httpbin pod IP, port 9999 (closed, refuses connections like an app in graceful shutdown); annotated `unheathy` |
| HTTPRoute | `routes/httpbin-mesh-internal-httproute.yaml` | `Hostname` backendRef to `httpbin.httpbin.mesh.internal:8000`, as in the issue |

## Run

Requires minikube with the vfkit driver, helm, and `ENT_KGATEWAY_LICENSE_KEY`. Pick the SEFK line with `SEFK_LINE` (`2.4` by default, or `2.2`). Each line gets its own minikube profile (`gg-3066-24`, `gg-3066-22`). All scripts use `KUBECONFIG=./.kubeconfig` and pass `--context` explicitly, so `~/.kube/config` is not touched.

```sh
export SEFK_LINE=2.2                      # optional; default 2.4
./install/create-cluster.sh               # minikube profile gg-3066-<line>
./install/install-istio-crds.sh           # Istio CRDs only (istio/base chart)
./install/install-ent-kgateway-with-helm.sh   # SEFK with KGW_ENABLE_ISTIO_INTEGRATION=true
./install/setup.sh                        # Gateway, httpbin, ServiceEntry, WorkloadEntries, HTTPRoute
./test.sh
```

Delete the cluster with `KUBECONFIG=./.kubeconfig minikube delete -p gg-3066-22` (or `-24`).

## Expected

The gateway does not send new requests to the WorkloadEntry annotated unhealthy. Its Envoy endpoint is removed or marked `/failed_eds_health`, and all requests return 200.

## Actual

The same on SEFK 2.4.2 and 2.2.12:

```text
istio-se_istio-system_autogen.httpbin.httpbin_httpbin.httpbin.mesh.internal_8000::10.244.0.6:8080::health_flags::healthy
istio-se_istio-system_autogen.httpbin.httpbin_httpbin.httpbin.mesh.internal_8000::10.244.0.6:9999::health_flags::healthy

200: 10   non-200: 10
BUG REPRODUCED: the gateway sent requests to the endpoint annotated unhealthy.
```

Control: delete `httpbin-unhealthy` and `test.sh` returns 20/20 with 200.

## Root cause

The ServiceEntry plugin marks every WorkloadEntry `Ready: true` and never reads its annotations ([`collections.go`](https://github.com/kgateway-dev/kgateway/blob/v2.5.1/pkg/kgateway/extensions2/plugins/serviceentry/collections.go#L354-L358)). The readiness filter in [`endpoints.go`](https://github.com/kgateway-dev/kgateway/blob/v2.5.1/pkg/kgateway/extensions2/plugins/serviceentry/endpoints.go#L136) therefore only drops NotReady or terminating *pods*. The vendored copy in gloo-gateway (`third_party/kgateway`) is the same in `main`, `2.4.2`, `2.2.12` and the `2.2.x` branch. Enterprise promotes only `solo.io/draining-weight` into endpoint labels (`internal/plugins/plugins.go`), so no enterprise plugin sees `solo.io/endpoint-status` either.

The `2.2.x` branch already has `PromoteWorkloadEntryAnnotations` and `PeeringAliaser`, so a fix built on them can be backported.

## Notes

- The ServiceEntry plugin only runs with `KGW_ENABLE_ISTIO_INTEGRATION=true` (`install/ent-kgateway-helm-values.yaml`).
- The gateway pod carries `ambient.istio.io/redirection: enabled` (`gateways/gw-parameters.yaml`), as multicluster ingress requires. There is no istio-cni here, so the reproducer sets it directly. Enterprise's peering endpoint handling only runs for such gateways.
- The `Hostname` backendRef resolves from the `httpbin` namespace only because of the `solo.io/parent-service*` labels on the ServiceEntry (enterprise `PeeringAliaser`).
- The issue's 10-second hang after the pod is deleted needs a real flat-network multicluster setup to show. The root cause is the same.

## Versions

| Component | `SEFK_LINE=2.4` | `SEFK_LINE=2.2` |
|---|---|---|
| Solo Enterprise for kgateway | 2.4.2 (latest) | 2.2.12 (latest 2.2.x) |
| kgateway OSS base | v2.5.1 | v2.3.12 pre-release (`v2.3.12-0.20261102170720-849cb5dfa362`) |
| Gateway API | v1.7.0 | v1.5.1 |
| Istio CRDs (istio/base chart) | 1.30.8 | 1.30.8 |
| Kubernetes (minikube) | v1.37.0 | v1.37.0 |
| Reproduced | ✅ 2026-12-03 | ✅ 2026-12-03 |

The customer runs SEFK 2.2.x, and the issue was reported on 2.2.0 with Istio 1.30.2.
