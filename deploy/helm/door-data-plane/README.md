# door-agent (door-data-plane)

Helm chart for the Door dataplane on Kubernetes:

- Door agent
- Contour / Envoy APIM gateway (`door-apigateway`)
- Optional APIM / CD / CI / onboard / helm-operator / monitoring components

**Chart name:** `door-agent` (see `Chart.yaml`)  
**Version:** see `Chart.yaml` `version`

## Default backend (APIM)

When `doorApiGateway.defaultBackend.enabled` is true (and the external gateway
type is `loadBalancer` or `hostPort`), the chart deploys:

- `Deployment` / `Service` `door-apim-default-backend` in `door-apigateway`
- Catch-all `HTTPRoute` on `Gateway/door` listeners `http` and `https`

Unmatched traffic gets a branded Door APIM page, and the HTTPS listener stays
programmed in Envoy.

Image: `docker.io/doorcloud/door-apim-default-backend` (immutable tags only).

## Values of interest

```yaml
global:
  doorAPI:
    externalUrl: https://api.example.com   # required — your Door API URL

doorApiGateway:
  external:
    type: loadBalancer
    # loadBalancerIP: "…"
  defaultBackend:
    enabled: true
    image:
      repository: docker.io/doorcloud/door-apim-default-backend
      tag: "v.0.0.<sha>"   # never :latest
```

Provide licence material and Kafka brokers via values (do not commit real
secrets). See [`values.yaml`](./values.yaml) and [`../../README.md`](../../README.md).

## Changes in v3.0.23

One chart line again. `doorcloud/door` is the source; `beopencloud/cno`
carries the same package as a mirror. v3.0.23 is v3.0.18 of this repository
plus what `beopencloud/cno` added in v3.0.19 to v3.0.22.

- **Default images are the production set**: door-agent `v3.0.23`
  (v3.0.22 plus the fix of the logger panic on a failed Kafka send),
  door-cd-operator `v3.0.8`, apim-operator `v3.0.11`, door-helm `v3.0.9`,
  onboarding-operator-kubernetes `v3.0.2`. Before, the defaults dated from
  August (door-agent `v3.0.7`, which cannot talk to a Kafka 4 bus).
- **`values.schema.json`**: unknown keys are refused at the top level, in the
  five component blocks and in their `image` blocks, in `global.doorAPI`,
  `doorAgent.kafka`, `doorAgent.licence`, `monitoring`, `ciDockerEngine` and
  `doorApiGateway`. An image is `image.name` + `image.version`:
  `image.repository` / `image.tag`, or the short keys `onboarding` / `apim`,
  now fail the install with a schema error instead of being ignored.
- **Onboarding operator**: `DEFAULT_VIEWER_ROLE` is now set, from
  `doorOnboarding.viewerRole` (default `door-viewer-cluster-role`, the
  ClusterRole this chart creates). Without it the operator bound viewers to
  `viewer`, which does not exist. Extra variables: `doorOnboarding.envs`.
- **`doorCD.env`** (a map) is accepted but not rendered. The CD operator reads
  its variables from `doorCD.envs` (a list); `DEFAULT_INTERNAL_GATEWAY_DOMAIN`
  stays `door.local` unless you set it there.
- From `beopencloud/cno`: `doorAgent.waitForDoorApi`,
  `doorAgent.nodeSelector` / `tolerations` / `affinity`,
  `doorAgent.kafka.userSecret` / `caSecret`,
  `doorAgent.rateLimit.METRICS_SERVER_LOOP_INTERVAL_SECOND` (default 120),
  `doorAgent.domainOperatorEnabled` and `doorAgent.smartPortListenScan`
  (rendered only when exactly `true`), and a lighter Prometheus in
  `door-monitoring` (image pinned to `prom/prometheus:v3.16.0`, pull
  `IfNotPresent`, scrape every 15s, demo alert removed, `maxSurge: 0` because
  the volume is ReadWriteOnce, optional `resources` and scheduling under
  `monitoring.*`).
- Kept from this repository: the APIM default backend, the
  `door-apigateway-tls-delegation`, and the Prometheus volume permissions
  (`init-permissions` and `fsGroupChangePolicy`).

Render tests, no cluster needed: `tests/door-agent-chart/test.sh`.
