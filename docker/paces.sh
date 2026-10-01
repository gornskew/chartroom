#!/bin/bash
#
# Put a chartroom image through its paces: start it, wait for the room
# to muster healthy, then have the engine reckon a textbook orbit.
# Exits non-zero (and the image is not pushed) if either fails.
#
#   bash docker/paces.sh <image> <container-name>

set -e

image="$1"
container="$2"

cleanup () { docker rm -f "$container" >/dev/null 2>&1 || true; }
trap cleanup EXIT

docker run -d --name "$container" "$image"

# Movement 1: the muster -- the bridge's own ping answers.
deadline=$((SECONDS+120))
while :; do
    status=$(docker inspect -f '{{.State.Health.Status}}' "$container")
    echo "chamber: $status (${SECONDS}s)"
    [ "$status" = healthy ] && break
    if [ $SECONDS -ge $deadline ]; then
        echo "the room never mustered healthy"
        docker logs "$container" | tail -40
        exit 1
    fi
    sleep 5
done

# Movement 2: the reckoning -- elem2rv on a near-circular a=7000 km
# LEO must return |r| within a hair of a(1-e) and a sane circular
# speed.
docker exec -i "$container" python - <<'PACES'
import json, math, urllib.request
ping = json.load(urllib.request.urlopen("http://localhost:9110/chartroom/ping", timeout=5))
print("ping:", ping)
assert ping.get("service") == "bsk-bridge", ping
req = json.dumps({"mu": 398600.4418, "a": 7000.0, "e": 0.001,
                  "i": 0.5, "Omega": 0.3, "omega": 0.2, "f": 0.0}).encode()
out = json.load(urllib.request.urlopen(
    urllib.request.Request("http://localhost:9110/chartroom/elem2rv", data=req,
                           headers={"Content-Type": "application/json"}), timeout=10))
rmag = math.sqrt(sum(x*x for x in out["r"]))
vmag = math.sqrt(sum(x*x for x in out["v"]))
print(f"|r| = {rmag:.3f} km (expect ~6993), |v| = {vmag:.4f} km/s (expect ~7.55)")
assert abs(rmag - 7000.0*(1-0.001)) < 1.0, rmag
assert 7.4 < vmag < 7.7, vmag
print("the engine reckons true")
PACES
