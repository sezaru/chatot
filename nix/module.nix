self: {
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.programs.chatot;
in {
  options.programs.chatot = {
    enable = lib.mkEnableOption "chatot, the GTK4 WhatsApp client";

    package = lib.mkOption {
      type = lib.types.package;
      default = self.packages.${pkgs.stdenv.hostPlatform.system}.default;
      defaultText = lib.literalExpression "chatot.packages.\${system}.default";
      description = "The chatot package to install.";
    };

    notificationSound = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      example = lib.literalExpression "./whatsapp-tone.oga";
      description = ''
        Audio file that replaces the built-in notification chime. The sound
        picked in Preferences still wins over it.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [
      (
        if cfg.notificationSound == null
        then cfg.package
        else cfg.package.override {inherit (cfg) notificationSound;}
      )
    ];
  };
}
