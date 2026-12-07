{
    inputs.nixpkgs.url = "github:nixos/nixpkgs/nixos-22.05";
    outputs = {self, nixpkgs}:
        let
            pkgs = nixpkgs.legacyPackages.x86_64-linux;
        in{
           container-image-1 = pkgs.dockerTools.buildLayeredImage {
            name = container-imaage-1";
            tag = latest";
            contents = [
                pkgs.hello
            ];
            config.Cmd = ["hello"];
           };
        };
}