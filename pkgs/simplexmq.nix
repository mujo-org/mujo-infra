# smp-server and xftp-server from the mujo-mq fork.
#
# Builds with nixpkgs' Haskell infrastructure on the nixos-23.11 package set
# (GHC 9.6.3, the compiler upstream CI uses). Versions that differ from that
# set are pinned to what cabal resolves for mujo-mq (index-state 2023-12-12),
# and the git dependencies from mujo-mq's cabal.project come in as flake
# inputs. When mujo-mq changes cabal.project or its index-state, update both.
{
  pkgs,
  src,
  aeson,
  socks,
  direct-sqlcipher,
  sqlcipher-simple,
  wai-yesod,
  wai-simplex,
}:
let
  lib = pkgs.lib;
  hl = pkgs.haskell.lib.compose;

  # Versioned attributes that exist in the package set.
  pinned = {
    ansi-terminal = "1.0";
    attoparsec-aeson = "2.2.0.1";
    crypton = "0.34";
    http2 = "4.2.2";
    http-client-tls = "0.3.6.3";
    resourcet = "1.3.0";
    split = "0.2.4";
    tagged = "0.8.8";
    tls = "1.9.0";
  };

  # Versions newer than the package set's Hackage snapshot, fetched directly.
  # These use the original .cabal file (no Hackage revisions), so bounds are dropped.
  fromHackage = {
    async = [ "2.2.5" "sha256-ijjfYMs4H5O/Cgi+J2mB5WtDOtzq4GSahxh5h+J/LPg=" ];
    http-types = [ "0.12.4" "sha256-SLehHi6LXPldVzp+Vads7nyykYZsDbjnN0yq6l1vFQQ=" ];
    ini = [ "0.4.1" "sha256-J1aUHE37ygFTqt/6sHJSrij7fFKx+lttHZsg97LGwyY=" ];
    old-time = [ "1.1.0.4" "sha256-8vLUmYofxop3YYoz6/bHPYWpHo0vAUPJyCb+yrY36gc=" ];
    optparse-applicative = [ "0.16.1.0" "sha256-M+vSvnFC8OZRjkJkAdnPvkoL7/gefacScsrqedePqso=" ];
    unix-compat = [ "0.7.1" "sha256-50KIsZVnQXzafKnxuYSMTTHCjP7AXaS3ihdYl+voQn8=" ];
    wai = [ "3.2.4" "sha256-NARmVhT5G1eMdtMM1xp7RFpevunThAB4tltCMih+qu8=" ];
  };

  hp = pkgs.haskell.packages.ghc96.override {
    overrides =
      self: super:
      lib.mapAttrs (
        name: version:
        let
          versioned = "${name}_${lib.replaceStrings [ "." ] [ "_" ] version}";
        in
        super.${versioned}
      ) pinned
      // lib.mapAttrs (
        pkg: v:
        hl.doJailbreak (
          self.callHackageDirect {
            inherit pkg;
            ver = builtins.elemAt v 0;
            sha256 = builtins.elemAt v 1;
          } { }
        )
      ) fromHackage
      // {
        # Tests and docs of dependencies are not needed to run the servers.
        mkDerivation =
          args:
          super.mkDerivation (
            args
            // {
              doCheck = false;
              doHaddock = false;
            }
          );
        # cabal.project: package cryptostore, flags: +use_crypton
        cryptostore = self.callCabal2nixWithOptions "cryptostore" (pkgs.fetchzip {
          url = "mirror://hackage/cryptostore-0.3.0.1/cryptostore-0.3.0.1.tar.gz";
          hash = "sha256-olWmsvMdM0woj3U3Wb7yfFn1xXTPnjm84CtG3O2NSSw=";
        }) "-fuse_crypton" { };
        aeson = self.callCabal2nix "aeson" aeson { };
        socks = self.callCabal2nix "socks" socks { };
        direct-sqlcipher = self.callCabal2nix "direct-sqlcipher" direct-sqlcipher { };
        sqlcipher-simple = self.callCabal2nix "sqlcipher-simple" sqlcipher-simple { };
        warp = self.callCabal2nix "warp" "${wai-simplex}/warp" { };
        warp-tls = self.callCabal2nix "warp-tls" "${wai-yesod}/warp-tls" { };
      };
  };
in
hl.justStaticExecutables (hp.callCabal2nix "simplexmq" src { })
