## Install from ISO
### over http
sudo coreos-installer install /dev/sda --ignition-url http://192.168.2.104:1180/config-podman.ign --insecure-ignition

### from file
sudo coreos-installer install /dev/sda --ignition-file config.ign


## Create ign file from bu
butane --pretty --strict config.bu > config.ign

## Check if docker is installed
systemctl is-active docker
docker run --rm hellow-world


## Create password
podman run -ti --rm quay.io/coreos/mkpasswd --method=yescrypt
