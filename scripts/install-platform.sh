#!/usr/bin/env bash
# install-platform.sh - Install platform components into the local kind cluster.
# Idempotent: safe to run multiple times.
set -euo pipefail

echo "==> Adding Helm repos..."
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo add grafana https://grafana.github.io/helm-charts
helm repo add kyverno https://kyverno.github.io/kyverno
helm repo add falcosecurity https://falcosecurity.github.io/charts
helm repo add argo https://argoproj.github.io/argo-helm
helm repo update

echo "==> Installing Kyverno (policy engine)..."
helm upgrade --install kyverno kyverno/kyverno \
  --namespace kyverno --create-namespace \
  --set replicaCount=1 \
  --wait

echo "==> Applying Kyverno policies..."
kubectl apply -f policies/kyverno/

echo "==> Installing kube-prometheus-stack (monitoring)..."
helm upgrade --install kps prometheus-community/kube-prometheus-stack \
  --namespace monitoring --create-namespace \
  --set prometheus.prometheusSpec.retention=3d \
  --set grafana.adminPassword=admin \
  --set alertmanager.enabled=true \
  --wait --timeout 5m

echo "==> Installing Loki (logs)..."
helm upgrade --install loki grafana/loki-stack \
  --namespace monitoring \
  --set loki.persistence.enabled=false \
  --set promtail.enabled=true \
  --wait

echo "==> Installing Argo CD..."
kubectl create namespace argocd --dry-run=client -o yaml | kubectl apply -f -
kubectl apply -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/v2.11.3/manifests/install.yaml
echo "    Waiting for Argo CD to be ready..."
kubectl wait --for=condition=available deployment/argocd-server -n argocd --timeout=120s

echo "==> Platform components installed."
echo "    Grafana:  kubectl port-forward -n monitoring svc/kps-grafana 3000:80"
echo "    Argo CD:  kubectl port-forward -n argocd svc/argocd-server 8443:443"
echo "    App:      kubectl port-forward -n workloads svc/sample-api-sample-api 8080:80"
