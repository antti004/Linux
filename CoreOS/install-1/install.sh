virt-install --name=fcos-2 --vcpus=1 --ram=2048 --os-variant=fedora-coreos-stable \
    --import --network=bridge=virbr0 --graphics=none \
    --qemu-commandline="-fw_cfg name=opt/com.coreos/config,file=${PWD}/telegraf.ign" \
    --disk="size=20,backing_store=${PWD}/fcos-2.qcow2"