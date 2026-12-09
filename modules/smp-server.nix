{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.mujo-smp;
in
{
  options.services.mujo-smp = {
    enable = lib.mkEnableOption "the Mujo SMP relay (smp-server from mujo-mq)";
    package = lib.mkOption {
      type = lib.types.package;
      description = "Package that provides bin/smp-server.";
    };
    fqdn = lib.mkOption {
      type = lib.types.str;
      description = "Public host name; common name of the online TLS certificate.";
    };
    port = lib.mkOption {
      type = lib.types.port;
      default = 5223;
    };
    expireMessagesDays = lib.mkOption {
      type = lib.types.ints.positive;
      default = 7;
      description = "Undelivered messages are deleted after this many days.";
    };
    requirePassword = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Require a password to create queues. A random one is generated at
        init and stays in the ini file (never in the Nix store).
      '';
    };
    sourceCode = lib.mkOption {
      type = lib.types.str;
      default = "https://github.com/mujo-org/mujo-mq";
      description = "Shown to clients; AGPLv3 requires offering the modified source.";
    };
  };

  config = lib.mkIf cfg.enable {
    networking.firewall.allowedTCPPorts = [ cfg.port ];

    systemd.services.mujo-smp = {
      description = "Mujo SMP relay";
      wantedBy = [ "multi-user.target" ];
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];
      environment = {
        SMP_SERVER_CFG_PATH = "/var/lib/mujo-smp/etc";
        SMP_SERVER_LOG_PATH = "/var/lib/mujo-smp/log";
      };
      # init shells out to openssl for the keys and certificates
      path = [
        cfg.package
        pkgs.crudini
        pkgs.openssl
      ];
      # init wipes the config dir and creates a new server identity, so it runs
      # only on a fresh state dir; a missing ini next to existing keys is an error.
      preStart = ''
        ini="$SMP_SERVER_CFG_PATH/smp-server.ini"
        if [ ! -e "$ini" ]; then
          if [ -e "$SMP_SERVER_CFG_PATH/ca.crt" ]; then
            echo "smp-server.ini is missing but keys exist; refusing to re-init" >&2
            exit 1
          fi
          smp-server init --yes --store-log --daily-stats --disable-web \
            --fqdn ${lib.escapeShellArg cfg.fqdn} \
            --source-code=${lib.escapeShellArg cfg.sourceCode} \
            ${lib.optionalString (!cfg.requirePassword) "--no-password"}
        fi
        crudini --set "$ini" STORE_LOG expire_messages_days ${toString cfg.expireMessagesDays}
        crudini --set "$ini" TRANSPORT host ${lib.escapeShellArg cfg.fqdn}
        crudini --set "$ini" TRANSPORT port ${toString cfg.port}
      '';
      serviceConfig = {
        ExecStart = "${cfg.package}/bin/smp-server start";
        DynamicUser = true;
        StateDirectory = "mujo-smp";
        StateDirectoryMode = "0700";
        UMask = "0077";
        Restart = "always";
        RestartSec = 5;
        LimitNOFILE = 1048576;
        NoNewPrivileges = true;
        ProtectSystem = "strict";
        ProtectHome = true;
        PrivateTmp = true;
        PrivateDevices = true;
        ProtectKernelTunables = true;
        ProtectKernelModules = true;
        ProtectControlGroups = true;
        RestrictAddressFamilies = [
          "AF_INET"
          "AF_INET6"
          "AF_UNIX"
        ];
        CapabilityBoundingSet = "";
        SystemCallArchitectures = "native";
      };
    };
  };
}
