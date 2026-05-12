# Grafana Dashboards

JSON dashboard definitions provisioned via Grafana's sidecar.

## Included

- `platform-overview.json` - Node health, pod counts, resource utilization
- `sample-api.json` - Request rate, latency histograms, error ratio, SLO burn

## How provisioning works

kube-prometheus-stack's Grafana sidecar watches for ConfigMaps with the label
`grafana_dashboard: "1"` and auto-imports them. No manual upload needed.

## Creating new dashboards

1. Build the dashboard in Grafana UI.
2. Export as JSON (Share → Export → Save to file).
3. Add it here and create a ConfigMap in `gitops/platform/`.
4. Commit. Argo CD syncs. Dashboard appears on next Grafana restart.
