#!/usr/bin/env fish
# check_hosts.fish
# Usage: check_hosts.fish host1 host2 ...
# Example: ./check_hosts.fish jackett.coreyburns.ca sonarr.coreyburns.ca

set -l TRAEFIK_NODE 192.168.2.121
if test -n "$TRAEFIK_NODE_IP"
    set TRAEFIK_NODE $TRAEFIK_NODE_IP
end

if test (count $argv) -eq 0
    echo "Usage: $argv[0] host1 host2 ..."
    exit 1
end

for host in $argv
    echo '============================================================'
    printf "Host: %s\n" $host
    echo '--- DNS (public) ---'
    echo "A:" (dig +short $host A 2>/dev/null | tr '\n' ' ')
    echo "AAAA:" (dig +short $host AAAA 2>/dev/null | tr '\n' ' ')

    echo '--- Traefik node test (local) ---'
    printf "Node: http://%s (Host header=%s)\n" $TRAEFIK_NODE $host
    # get HTTP status and first few lines of body
    set -l tmpfile (mktemp)
    set -l http_code (curl -sS -o $tmpfile -w "%{http_code}" --header "Host: $host" http://$TRAEFIK_NODE/ --max-time 5 2>/dev/null || echo "000")
    echo "HTTP_CODE: $http_code"
    if test -s $tmpfile
        echo 'Body (first 12 lines):'
        sed -n '1,12p' $tmpfile
    else
        echo '(no body)'
    end
    rm -f $tmpfile

    echo '--- Ingress (cluster) ---'
    set -l ingress_line (kubectl get ingress --all-namespaces -o wide 2>/dev/null | grep $host | head -n1)
    if test -z "$ingress_line"
        echo "No ingress found for $host"
    else
        echo "Ingress summary: $ingress_line"
        # parse namespace and name
        set -l ns (echo $ingress_line | awk '{print $1}')
        set -l name (echo $ingress_line | awk '{print $2}')
        echo "Describing ingress $name in namespace $ns (first 120 lines):"
        kubectl describe ingress $name -n $ns | sed -n '1,120p'
    end

    echo '--- Service & Endpoints (best-effort) ---'
    if test -n "$name" -a -n "$ns"
        # attempt to find backend services referenced in ingress
        set -l svc_names (kubectl describe ingress $name -n $ns 2>/dev/null | awk '/Service:|Backends:|service:/ {for(i=1;i<=NF;i++){ if ($i ~ /service:|Service:/) print $(i+1)}}' | tr -d ',')
        if test -z "$svc_names"
            echo "(Could not auto-extract service names from ingress describe. Listing services in namespace $ns)"
            kubectl get svc -n $ns -o wide | sed -n '1,120p'
        else
            for s in $svc_names
                echo "Service: $s"
                kubectl get svc $s -n $ns -o wide || echo "  svc $s not found"
                kubectl get endpoints $s -n $ns -o wide || echo "  endpoints for $s not found or empty"
            end
        end
    else
        echo "Skipping service checks (no ingress found)"
    end

    echo '--- Pods in namespace (short) ---'
    if test -n "$ns"
        kubectl get pods -n $ns -o wide | sed -n '1,120p'
    else
        kubectl get pods -n media -o wide | sed -n '1,120p'
    end

    echo ''
end

exit 0
