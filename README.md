# CP Company Debian Kiosk

Deployment repository for CP Company Debian 13 kiosk machines.

## Installation on a clean Debian 13 machine

Run these commands from a root shell:

```bash
sudo -i

apt update
apt install -y git

git clone https://github.com/cp-transfer/debian-kiosk.git /opt/kiosk
cd /opt/kiosk

bash bootstrap/bootstrapv1.sh
```

The repository is private. Before cloning, make sure root has GitHub authentication configured and permission to read `cp-transfer/debian-kiosk`. If authentication is unavailable, configure an approved SSH key or GitHub credential for root; do not embed a token in the clone URL or in this repository.

The bootstrap script prepares the Debian machine and reboots it into the kiosk desktop environment. It must be started as root.

## Deploy the kiosk configuration

After the bootstrap reboot, sign in as the `cpcompany` user and run:

```bash
cd /opt/kiosk
./tools/deploy.sh
```

Run deployment as `cpcompany`, not as root. The deployment script invokes individual installers with the privileges they require.

Deployment installs and configures the kiosk applications and settings. Allow it to finish its checks; a failed required step must be resolved before the kiosk is considered ready.

## Repository workflow

The `main` branch is the deployment source. On an existing installation, review and pull repository changes deliberately before running deployment again.