{
  lib,
  pkgs,
  config,
  ...
}:
with lib;
let
  cfg = config.mayniklas.programs.sway;
  start-sway = pkgs.writeShellScriptBin "start-sway" /* sh */ ''
    export WLR_DRM_NO_MODIFIERS=1
    dbus-launch --sh-syntax --exit-with-session ${pkgs.sway}/bin/sway
  '';
  screenshot = pkgs.writeShellScript "sway-screenshot" ''
    set -euo pipefail

    capture_args=()
    if [[ "$1" != full ]]; then
      region=$(${pkgs.slurp}/bin/slurp) || exit 0
      [[ -n "$region" ]] || exit 0
      capture_args=(-g "$region")
    fi

    if [[ "$1" == clipboard ]]; then
      ${pkgs.grim}/bin/grim "''${capture_args[@]}" - | ${pkgs.wl-clipboard}/bin/wl-copy --type image/png
    else
      directory="$HOME/Pictures/Screenshots"
      mkdir -p "$directory"
      ${pkgs.grim}/bin/grim "''${capture_args[@]}" "$directory/Screenshot-$(date +'%Y-%m-%d_%H-%M-%S').png"
    fi
  '';
in
{

  options.mayniklas.programs.sway = {
    enable = mkEnableOption "enable sway";
    type = mkOption {
      type = types.enum [
        "desktop"
        "laptop"
      ];
      default = "laptop";
      example = "desktop";
    };
  };

  config = mkIf cfg.enable {

    mayniklas = {
      programs = {
        kanshi.enable = mkDefault true;
        mako.enable = mkDefault true;
        waybar.enable = true;
        wlsunset.enable = mkDefault true;
        wofi.enable = mkDefault true;
      };
    };

    home.packages = with pkgs; [
      slurp # select region on screen (for screenshots)
      start-sway
      wev # find out how a key is called
      wlay
      wl-clipboard
      wlr-randr
      xdg-utils # for opening default programs when clicking links
    ];

    # Use sway desktop environment with Wayland display server
    # https://rycee.gitlab.io/home-manager/options.html#opt-wayland.windowManager.sway.enable

    wayland.windowManager.sway = {

      enable = true;
      wrapperFeatures.gtk = true;

      # Sway-specific Configuration
      config = rec {

        input = {
          "type:keyboard" = {
            xkb_layout = "de";
            xkb_numlock = "enabled";
          };
          "type:touchpad" = {
            click_method = "clickfinger";
            tap = "enabled";
          };
        };

        # Set wallpaper for all screens
        output."*".bg = "${pkgs.my-wallpaper}/wallpaper.png fill #000000";

        modifier = "Mod4";

        terminal = "${pkgs.foot}/bin/foot";
        menu = "${pkgs.wofi}/bin/wofi --show drun";

        # Status bar(s)
        bars = [ { command = "${pkgs.waybar}/bin/waybar"; } ];

        startup = [
          { command = "${pkgs.networkmanagerapplet}/bin/nm-applet --indicator"; }
        ];

        keybindings = lib.mkOptionDefault (
          (lib.attrsets.mergeAttrsList [

            # general keybindings not specific to laptop or desktop
            (lib.optionalAttrs true {
              # take screenshot of whole screen
              "Print" = "exec ${screenshot} full";
              # take screenshot of selected region
              "Shift+Print" = "exec ${screenshot} region";
              # take screenshot of selected region to clipboard
              "Control+Print" = "exec ${screenshot} clipboard";
              # control volume
              "XF86AudioMute" = "exec ${pkgs.pulseaudio}/bin/pactl set-sink-mute @DEFAULT_SINK@ toggle";
              "XF86AudioRaiseVolume" = "exec ${pkgs.pulseaudio}/bin/pactl set-sink-volume @DEFAULT_SINK@ +5%";
              "XF86AudioLowerVolume" = "exec ${pkgs.pulseaudio}/bin/pactl set-sink-volume @DEFAULT_SINK@ -5%";
            })

            # desktop specific keybindings
            (lib.optionalAttrs (cfg.type == "desktop") { })

            # laptop specific keybindings
            (lib.optionalAttrs (cfg.type == "laptop") {
              # control brightness
              "XF86MonBrightnessUp" = "exec ${pkgs.brightnessctl}/bin/brightnessctl set 10%+";
              "XF86MonBrightnessDown" = "exec ${pkgs.brightnessctl}/bin/brightnessctl set 10%-";

              # open wlay to control displays
              "XF86Display" = "exec ${pkgs.wlay}/bin/wlay";

              # Screen lock
              "${modifier}+Shift+l" = "exec ${pkgs.swaylock}/bin/swaylock";
              # Suspend
              "${modifier}+Shift+s" = "exec ${pkgs.swaylock}/bin/swaylock -fF && systemctl suspend";
              # Hibernate
              "${modifier}+Shift+h" = "exec ${pkgs.swaylock}/bin/swaylock -fF && systemctl hibernate";
            })

          ])
        );

        colors =
          let
            c = config.pinpox.colors;
          in
          {
            focused = {
              background = "#${c.Blue}";
              border = "#${c.BrightBlue}";
              childBorder = "#${c.Blue}";
              indicator = "#${c.BrightBlue}";
              text = "#${c.Black}";
            };
            focusedInactive = {
              background = "#${c.BrightWhite}";
              border = "#${c.BrightBlack}";
              childBorder = "#${c.BrightWhite}";
              indicator = "#${c.BrightBlack}";
              text = "#${c.White}";
            };
            unfocused = {
              background = "#${c.Black}";
              border = "#${c.BrightBlack}";
              childBorder = "#${c.Black}";
              indicator = "#${c.BrightBlack}";
              text = "#${c.BrightBlack}";
            };
            urgent = {
              background = "#${c.Red}";
              border = "#${c.Black}";
              childBorder = "#${c.Red}";
              indicator = "#${c.Red}";
              text = "#${c.White}";
            };
          };
      };

    };

    programs = {
      zsh = {
        shellAliases = rec {
          # suspend
          zzz = "${pkgs.swaylock}/bin/swaylock -fF && systemctl suspend";
          # hibernate
          ZZZ = "${pkgs.swaylock}/bin/swaylock -fF && systemctl hibernate";
        };
      };
    };

  };
}
