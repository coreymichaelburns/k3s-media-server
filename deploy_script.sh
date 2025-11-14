#!/usr/bin/env bash
# Simple deployment script for media stack

# Safer bash options
set -euo pipefail

# Usage: ./deploy_script.sh [manifest] [namespace]
# Defaults: manifest=media_stack_k3s.yaml, namespace=media
manifest="${1:-media_stack_k3s.yaml}"
namespace="${2:-media}"

echo "=== Deploying Media Stack to k3s ==="
echo "Manifest: ${manifest}"
echo "Namespace: ${namespace}"
echo ""

# Basic checks
if ! command -v kubectl >/dev/null 2>&1; then
  echo "Error: kubectl is not installed or not in PATH." >&2
  exit 2
fi

if [ ! -f "$manifest" ]; then
  echo "Error: manifest '$manifest' not found." >&2
  exit 3
fi

echo "Applying ${manifest}..."
kubectl apply -f "$manifest"

echo ""
echo "Waiting for deployments in namespace '$namespace' to be available (timeout 300s)..."
kubectl wait --for=condition=available --timeout=300s \
  deployment --all -n "$namespace" || echo "Warning: some deployments did not become available within timeout."

echo ""
echo "=== Deployment Status ==="
kubectl get pods -n "$namespace" --show-labels
echo ""
kubectl get svc -n "$namespace"
echo ""
kubectl get ingress -n "$namespace"

echo ""
echo "=== Deployed Services (informational) ==="
echo "Core Services:"
echo "  - qBittorrent: https://qbittorrent.coreyburns.ca"
echo "  - FlareSolverr: http://flaresolverr:8191 (internal)"
echo "  - Prowlarr: https://prowlarr.coreyburns.ca"
echo ""
echo "Media Management:"
echo "  - Sonarr (TV): https://sonarr.coreyburns.ca"
echo "  - Radarr (Movies): https://radarr.coreyburns.ca"
echo "  - Lidarr (Music): https://lidarr.coreyburns.ca"
echo "  - Readarr (Books): https://readarr.coreyburns.ca"
echo "  - Bazarr (Subtitles): https://bazarr.coreyburns.ca"
echo ""
echo "Streaming:"
echo "  - Plex: https://plex.coreyburns.ca"
echo "  - Tautulli: https://tautulli.coreyburns.ca"
echo ""
echo "UI:"
echo "  - Overseerr: https://overseerr.coreyburns.ca"
echo "  - Homarr: https://homarr.coreyburns.ca"
echo ""
echo "=== Next Steps ==="
echo "1. Create/update API keys secret (do NOT store real keys in the manifest):"
echo "   kubectl -n ${namespace} create secret generic arr-api-keys --from-literal=sonarr=... --from-literal=radarr=... --dry-run=client -o yaml | kubectl apply -f -"
echo ""
echo "2. Configure FlareSolverr in Prowlarr: http://flaresolverr:8191 (internal)"
echo ""
echo "3. Connect services together through their web UIs"
echo ""
echo "To view logs: kubectl logs -n ${namespace} deployment/<name>"
echo "To restart: kubectl rollout restart deployment/<name> -n ${namespace}"
echo "To delete everything: kubectl delete -f ${manifest}"
