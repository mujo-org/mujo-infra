{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.mujo-xftp;
  state = "/var/lib/mujo-xftp";
in
{
  options.services.mujo-xftp = {
    enable = lib.mkEnableOption "the Mujo XFTP file relay (xftp-server from mujo-mq)";
    package = lib.mkOption {
      type = lib.types.package;
      description = "Package that provides bin/xftp-server.";
    };
    fqdn = lib.mkOption {
      type = lib.types.str;
      description = "Public host name; common name of the online TLS certificate.";
    };
    port = lib.mkOption {
      type = lib.types.port;
      default = 443;
    };
    quota = lib.mkOption {
      type = lib.types.str;
      default = "100gb";
      description = "Total storage for uploaded file chunks.";
    };
    expireFilesHours = lib.mkOption {
      type = lib.types.ints.positive;
      default = 48;
    };
    requirePassword = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Require a password to upload. A random one is generated at init and
        stays in the ini file (never in the Nix store).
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

    systemd.services.mujo-xftp = {
      description = "Mujo XFTP file relay";
      wantedBy = [ "multi-user.target" ];
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];
      environment = {
        XFTP_SERVER_CFG_PATH = "${state}/etc";
        XFTP_SERVER_LOG_PATH = "${state}/log";
      };
      path = [
        cfg.package
        pkgs.crudini
        pkgs.openssl
      ];
      # Same guard as the SMP module: init replaces the server identity.
      preStart = ''
        ini="$XFTP_SERVER_CFG_PATH/file-server.ini"
        if [ ! -e "$ini" ]; then
          if [ -e "$XFTP_SERVER_CFG_PATH/ca.crt" ]; then
            echo "file-server.ini is missing but keys exist; refusing to re-init" >&2
            exit 1
          fi
          xftp-server init \
            --fqdn ${lib.escapeShellArg cfg.fqdn} \
            --path ${state}/files \
            --quota ${lib.escapeShellArg cfg.quota}
        fi
        ${lib.optionalString cfg.requirePassword ''
          # outside the init block, so a failed first start cannot leave the relay open
          crudini --get "$ini" AUTH create_password >/dev/null 2>&1 \
            || crudini --set "$ini" AUTH create_password "$(openssl rand -hex 16)"
        ''}
        crudini --set "$ini" INFORMATION source_code ${lib.escapeShellArg cfg.sourceCode}
        crudini --set "$ini" STORE_LOG expire_files_hours ${toString cfg.expireFilesHours}
        crudini --set "$ini" FILES storage_quota ${lib.escapeShellArg cfg.quota}
        crudini --set "$ini" TRANSPORT host ${lib.escapeShellArg cfg.fqdn}
        crudini --set "$ini" TRANSPORT port ${toString cfg.port}
      '';
      serviceConfig = {
        ExecStart = "${cfg.package}/bin/xftp-server start";
        DynamicUser = true;
        # init does not create the files directory
        StateDirectory = [
          "mujo-xftp"
          "mujo-xftp/files"
        ];
        StateDirectoryMode = "0700";
        UMask = "0077";
        Restart = "always";
        RestartSec = 5;
        LimitNOFILE = 1048576;
        AmbientCapabilities = "CAP_NET_BIND_SERVICE";
        CapabilityBoundingSet = "CAP_NET_BIND_SERVICE";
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
        SystemCallArchitectures = "native";
      };
    };
  };
}
