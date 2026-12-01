#!/usr/bin/env bash
set -euo pipefail

IMAGE=${KUKSA_IMAGE:-ghcr.io/eclipse-kuksa/kuksa-databroker:0.4.4}
CONTAINER_NAME=vehicledatabroker
PORT=55555

if [[ "$(uname -m)" != "x86_64" ]]; then
    echo "This helper is intended for the QEMU amd64 VM." >&2
    exit 1
fi

if ! command -v docker >/dev/null 2>&1; then
    echo "Docker is required in the VM." >&2
    exit 1
fi

sudo docker rm -f "$CONTAINER_NAME" >/dev/null 2>&1 || true
sudo docker pull "$IMAGE"

sudo docker run -d --name "$CONTAINER_NAME" \
  --restart unless-stopped \
  --network host \
  -e KUKSA_DATA_BROKER_PORT="$PORT" \
  "$IMAGE" --insecure

for attempt in {1..20}; do
    if (echo >/dev/tcp/127.0.0.1/$PORT) >/dev/null 2>&1; then
        echo "KUKSA Databroker is listening on 127.0.0.1:$PORT"
        sudo docker ps --filter "name=$CONTAINER_NAME"
        exit 0
    fi
    sleep 1
done

echo "Databroker did not become ready; recent logs:" >&2
sudo docker logs --tail 30 "$CONTAINER_NAME" >&2
exit 1
