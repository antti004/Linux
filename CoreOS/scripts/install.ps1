$TargetIP   = "192.168.2.118"
$TargetDisk = "/dev/sda"
$HostIP="192.168.2.104"
$HostPort=8000
$IgnFile = "config-telegraf.ign"

ssh -o StrictHostKeyChecking=accept-new "core@${TargetIP}" `
    "sudo coreos-installer install '${TargetDisk}' `
    --ignition-url 'http://${HostIP}:${HttpPort}/${IgnFile}' `
    --insecure-ignition && sudo reboot"
