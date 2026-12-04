## DOOR data-plane helm chart

## Prerequisites
- Kubernetes: 1.20, 1.21, 1.22

- ```shell
   kubectl create namespace door-system
  ```
## Get Repo Info

```
helm repo add door-repo https://beopencloud.github.io/cno
helm repo update 
```

## Install Chart DOOR data-plane

```
helm install door door-repo/door-agent --namespace door-system --create-  namespace
```

## Uninstall DOOR data-plane

```
helm uninstall door-agent --namespace door-system
kubectl delete namespace door-system
```

## Configuration
```shell
kubectl create secret generic my-licence \
--from-literal=uuid=<uuid licence>
--from-file=user.key=<user.key>
--from-file=user.crt=<user.crt>
--from-file=ca.crt=<ca.crt>
--namespace door-system
```

- __DOOR API infos__

```yaml
global:
  # door-api config
  doorAPI:
    protocol: http
    # internalServiceName: door-api-svc
    externalUrl: api.door.io
    ...
```

- __Config DOOR Agent__

Set metricServer to false if you already have metric server installed in the cluster.

```yaml
doorAgent:
  metricServer: true
  image:
    name: docker.io/beopenit/door-agent
    version: v1.0.0
  kafka:
    brokers: <kafka brokers>
  licence:
    secret:
      name: my-licence
```

- __Changes in v3.0.22__

- Default door-agent image: `v3.0.21` instead of `v3.0.5`. A new install now gets the agent that runs on the Door control-plane cluster. Set `doorAgent.image.version` to keep another version.
- Two optional door-agent settings, off by default and rendered only when `true`:

```yaml
doorAgent:
  # DOMAIN_OPERATOR_ENABLED: the agent handles domain CRDs. Only on a cluster
  # that runs the Door domain operator.
  domainOperatorEnabled: false
  # SMART_PORT_LISTEN_SCAN: read listening ports from /proc on App status sync.
  smartPortListenScan: false
```

With `smartPortListenScan: true`, the agent can start ephemeral containers from `harbor.tooling.door.africa/default/smart-port-proc:1` and `busybox:1.36`. Enable it only on a cluster that can pull them. Both keys render only when they are exactly `true`.

- __Changes in v3.0.21__

- door-agent: new env `METRICS_SERVER_LOOP_INTERVAL_SECOND`, the pause between two endpoint metrics cycles. door-agent v3.0.21 reads it (default 30 in the agent); older agents ignore it.

```yaml
doorAgent:
  rateLimit:
    METRICS_SERVER_LOOP_INTERVAL_SECOND: 120  # the template uses 120 when unset
```

- Prometheus in `door-monitoring`: scrape and rule evaluation every 15s instead of 5s; the demo rule and the alerting block are removed; image pinned to `prom/prometheus:v3.16.0` with `IfNotPresent`; strategy RollingUpdate with `maxSurge: 0` and `maxUnavailable: 1` (the PVC is RWO); optional `resources`, `nodeSelector`, `tolerations` and `affinity`. See `monitoring.*` in values.yaml.

- __Optional door-agent settings (v3.0.16)__

All of them default to the previous rendering.

```yaml
doorAgent:
  # defaultCluster=true only: set to false to drop the door-api-check initContainer
  # (door-api not deployed in this cluster).
  waitForDoorApi: true
  # Scheduling of the door-agent Deployment, rendered only when set.
  nodeSelector:
    workload-tier: heavy
  tolerations: []
  affinity: {}
  kafka:
    # Secrets of the kafka-user and kafka-ca volumes. Empty keeps the historical names
    # (door-kafka-superadmin / the licence Secret when defaultCluster=false, and
    # door-kafka-cluster-cluster-ca-cert).
    userSecret: door-agent-do-kafka-user
    caSecret: door-agent-do-kafka-ca
```
