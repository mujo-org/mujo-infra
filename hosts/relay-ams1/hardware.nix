# Oracle Cloud VM.Standard.A1.Flex (aarch64, virtio-scsi boot volume, UEFI).
{ modulesPath, ... }:
{
  imports = [ (modulesPath + "/profiles/qemu-guest.nix") ];
  boot.initrd.availableKernelModules = [
    "xhci_pci"
    "virtio_pci"
    "virtio_scsi"
    "usbhid"
  ];
  # OCI serial console
  boot.kernelParams = [ "console=ttyAMA0" ];
  nixpkgs.hostPlatform = "aarch64-linux";
}
