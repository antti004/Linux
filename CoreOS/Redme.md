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



### Telegraf.service debugging
sudo journalctl -u telegraf.service -n 100 --no-pager
sudo systemctl cat telegraf.service
cat /etc/containers/systemd/telegraf.container
sudo ausearch -m avc -ts recent

sudo systemctl reset-failed telegraf.service
sudo systemctl start telegraf.service
### Logid
sudo journalctl -u telegraf.service -f


## Node-Red
podman run -d -p 1880:1880 --name nodered --restart always docker.io/nodered/node-red:latest
### Update packages in container
podman exec -it nodered /bin/bash
cd /data
npm i node-red-contrib-iiot-opcua@3.11.1-4
podman stop nodered
podman start nodered



# NixOs
## Download coreos latest qemu image
### enable coreos-installer

- rebuild index
sudo nix --extra-experimental-features "nix-command flakes" search nixpkgs coreos



nix --extra-experimental-features "nix-command flakes" shell nixpkgs#coreos-installer