# DreamKIT QEMU Development VM

This setup boots an Ubuntu 24.04 amd64 VM on the host QEMU/KVM emulator. It provides a graphical desktop for building and learning the portable DreamKIT source.

The VM does not emulate Jetson CUDA, NVIDIA hardware, QNX, NXP S32G peripherals, CAN, or physical actuators.

## Prepare

Requirements: KVM access, QEMU, `qemu-img`, `curl`, `mkfs.vfat`, and `mcopy`.

```bash
cd tools/qemu
./setup.sh
```

The first run downloads the Ubuntu 24.04 cloud image and creates a 20 GB virtual disk.

## Boot

```bash
cd tools/qemu/vm
./run.sh
```

The VM opens a GTK window. If cloud-init is still provisioning, wait for the XFCE desktop login to become ready.

- Username: `dreamkit`
- Password: `dreamkit`
- SSH: `ssh -p 2222 dreamkit@localhost`

## Shared source

The repository share is mounted automatically by the VM setup at `/mnt/dreamkit`. If it is not mounted, run:

```bash
sudo modprobe 9pnet_virtio
sudo modprobe 9p
sudo mkdir -p /mnt/dreamkit
sudo mount -t 9p repo /mnt/dreamkit -o trans=virtio,version=9p2000.L
cd /mnt/dreamkit
```

## Build the IVI application

```bash
cd /mnt/dreamkit/dreamos-core/dk-ivi-lite
./build.sh
```

On a bare host VM, the Docker route may require Docker installation and rootless or privileged access. The repository's `build.sh` is the official container build entry point.

## Run the Qt container on the VM desktop

From an XFCE terminal, install and grant local container access to X11:

```bash
sudo apt-get update
sudo apt-get install -y x11-xserver-utils
xhost +SI:localuser:root

sudo docker run --rm \
  -e DISPLAY=:0 \
  -e QT_QPA_PLATFORM=xcb \
  -e QT_QUICK_BACKEND=software \
  -v /tmp/.X11-unix:/tmp/.X11-unix \
  --device /dev/dri:/dev/dri \
  dk_ivi:latest
```

For a display-independent startup test:

```bash
sudo docker run --rm -e QT_QPA_PLATFORM=offscreen dk_ivi:latest
```

## Run KUKSA Databroker

From the VM host, start the Eclipse KUKSA databroker on port `55555`:

```bash
cd /mnt/dreamkit/tools/qemu
./start-kuksa.sh
```

The script starts `ghcr.io/eclipse-kuksa/kuksa-databroker:0.4.4` with insecure gRPC enabled. Check it with:

```bash
docker logs -f vehicledatabroker
(timeout 2 bash -c '</dev/tcp/127.0.0.1/55555') && echo "Databroker reachable"
```

Restart IVI after the databroker is listening. This provides an empty/mock vehicle signal environment unless a custom VSS model is mounted into the container.

## Network limitations

The VM uses NAT and forwards host port `2222` to guest SSH. Vehicle services that use `127.0.0.1:55555` need a Kuksa data broker in the VM or a reachable forwarding setup. Physical CAN and hardware-backed vehicle signals are not available in this VM.
