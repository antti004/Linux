## HealtCheck
hostnamectl
swapon --show
nmcli device status
systemctl is-active sshd
podman info --format '{{.Host.RemoteSocket.Exists}} {{.Version.Version}}'
podman run --rm docker.io/library/hello-world
systemctl is-active libvirtd
ip addr show virbr0
