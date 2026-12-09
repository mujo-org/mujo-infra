{
  description = "Nix/NixOS configs and deployment for Mujo relays";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    disko.url = "github:nix-community/disko";
    disko.inputs.nixpkgs.follows = "nixpkgs";

    # The servers build on the package set mujo-mq's dev shell pins (GHC 9.6.3).
    nixpkgs-hs.url = "github:NixOS/nixpkgs/205fd4226592cc83fd4c0885a3e4c9c400efabb5";
    mujo-mq = {
      # cbits/blst and cbits/libbbs are git submodules
      url = "git+https://github.com/mujo-org/mujo-mq?submodules=1";
      flake = false;
    };

    # Git dependencies from mujo-mq's cabal.project, same revisions.
    aeson = {
      url = "github:simplex-chat/aeson/aab7b5a14d6c5ea64c64dcaee418de1bb00dcc2b";
      flake = false;
    };
    socks = {
      url = "github:simplex-chat/hs-socks/a30cc7a79a08d8108316094f8f2f82a0c5e1ac51";
      flake = false;
    };
    direct-sqlcipher = {
      url = "github:simplex-chat/direct-sqlcipher/2330df3dc8c4b660674d3c02d76bb86f66c2abee";
      flake = false;
    };
    sqlcipher-simple = {
      url = "github:simplex-chat/sqlcipher-simple/a46bd361a19376c5211f1058908fc0ae6bf42446";
      flake = false;
    };
    wai-yesod = {
      url = "github:yesodweb/wai/ec5e017d896a78e787a5acea62b37a4e677dec2e";
      flake = false;
    };
    wai-simplex = {
      url = "github:simplex-chat/wai/63667cb577d09c967ddcd945e42c324872dfeb7d";
      flake = false;
    };
  };

  outputs =
    inputs@{ self, nixpkgs, ... }:
    let
      systems = [
        "aarch64-linux"
        "x86_64-linux"
      ];
      forAll = f: nixpkgs.lib.genAttrs systems f;
    in
    {
      packages = forAll (system: {
        mujo-mq = import ./pkgs/simplexmq.nix {
          pkgs = inputs.nixpkgs-hs.legacyPackages.${system};
          src = inputs.mujo-mq;
          inherit (inputs)
            aeson
            socks
            direct-sqlcipher
            sqlcipher-simple
            wai-yesod
            wai-simplex
            ;
        };
      });

      nixosModules = {
        smp-server = ./modules/smp-server.nix;
        xftp-server = ./modules/xftp-server.nix;
      };

      nixosConfigurations.relay-ams1 = nixpkgs.lib.nixosSystem {
        specialArgs.mujo-mq = self.packages.aarch64-linux.mujo-mq;
        modules = [
          inputs.disko.nixosModules.disko
          self.nixosModules.smp-server
          self.nixosModules.xftp-server
          ./hosts/relay-ams1
        ];
      };
    };
}
