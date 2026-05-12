#!/usr/bin/env bash
# port-forward.sh - Forward Grafana, Argo CD, and the app to localhost.
set -euo pipefail

echo "Starting port-forwards (Ctrl+C to stop all)..."
echo "  Grafana:  http://localhost:3000 (admin/admin)"
echo "  Argo CD:  https://localhost:8443"
echo "  App:      http://localhost:8080"

kubectl port-forward -n monitoring svc/kps-grafana 3000:80 &
kubectl port-forward -n argocd svc/argocd-server 8443:443 &
kubectl port-forward -n workloads svc/sample-api-sample-api 8080:80 &

wait
