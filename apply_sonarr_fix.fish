#!/usr/bin/env fish
# Safe apply script for sonarr-anime fixes
# Usage: ./apply_sonarr_fix.fish
set NAMESPACE media
# 1) Check for existing PVC
if kubectl get pvc sonarr-anime-config -n $NAMESPACE >/dev/null 2>&1
    echo "PVC 'sonarr-anime-config' already exists in namespace $NAMESPACE — skipping creation.";
else
    echo "Applying PVC sonarr-anime-config...";
    kubectl apply -f ./sonarr-anime-pvc.yaml -n $NAMESPACE || exit 1;
end

# 2) Patch the deployment using the strategic merge patch JSON
echo "Patching deployment sonarr-anime (update containerPort/probes)...";
kubectl patch deployment sonarr-anime -n $NAMESPACE --type=strategic --patch-file=./sonarr-anime-deployment-patch.json || exit 1;

# 3) Restart the deployment to pick up the template change
echo "Restarting deployment sonarr-anime...";
kubectl rollout restart deployment/sonarr-anime -n $NAMESPACE || exit 1;

# 4) Wait for rollout
echo "Waiting for rollout to complete...";
kubectl rollout status deployment/sonarr-anime -n $NAMESPACE || exit 1;

# 5) Show verification commands output
echo "PVC status:";
kubectl get pvc sonarr-anime-config -n $NAMESPACE -o wide || true;

echo "Pods for sonarr-anime:";
kubectl get pods -n $NAMESPACE -l app=sonarr-anime -o wide || true;

echo "Tip: To view logs of the current pod run:";
echo "  kubectl logs -n $NAMESPACE (kubectl get pod -n $NAMESPACE -l app=sonarr-anime -o jsonpath='{.items[0].metadata.name}') -c sonarr-anime -f"
