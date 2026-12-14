{
  pkgs,
  lib,
  config,
  inputs,
  system,
  isHomeManager,
  hostPlatform,
  ...
}:
let
  cfg = config.packs.noctalia;
  hyprlandEnabled = config.wayland.windowManager.hyprland.enable or false;
in
{
  imports = lib.optionals (!isHomeManager && hostPlatform.isLinux) [
    inputs.noctalia.nixosModules.default
  ];

  options.packs.noctalia = {
    enable = lib.mkEnableOption "Noctalia shell (bar, launcher, lock screen)";
  };

  config = lib.mkIf cfg.enable (
    if !hostPlatform.isLinux then
      { }
    else if isHomeManager then
      lib.mkMerge [
        {
          home.packages = with pkgs; [
            wl-clipboard
            cliphist
          ];
          programs.noctalia = {
            enable = true;
            package = inputs.noctalia.packages.${system}.default;
            settings = {
              bar.main = {
                # Keep the bar pinned to the per-host primary output; hosts enable it on their monitor.
                enabled = false;
                position = "left";
                capsule = false;
                start = [
                  "control-center"
                  "network"
                  "bluetooth"
                  "media"
                  "active_window"
                ];
                center = [ "workspaces" ];
                end = [
                  "tray"
                  "privacy"
                  "sysmon-cpu"
                  "sysmon-temp"
                  "sysmon-mem"
                  "sysmon-disk"
                  "battery"
                  "volume"
                  "clock"
                  "notifications"
                ];
              };
              battery.warning_threshold = 20;
              notification = {
                filter_order = [ "mute" ];
                filter.mute = {
                  enabled = true;
                  match_content = ".*";
                  show_toast = true;
                  save_history = true;
                  play_sound = false;
                };
              };
              widget = {
                workspaces = {
                  show_labels = false;
                  labels_only_when_occupied = false;
                  hide_when_empty = false;
                };
                sysmon-cpu = {
                  type = "sysmon";
                  stat = "cpu_usage";
                  visualization = "none";
                };
                sysmon-temp = {
                  type = "sysmon";
                  stat = "cpu_temp";
                  visualization = "none";
                };
                sysmon-mem = {
                  type = "sysmon";
                  stat = "ram_pct";
                  visualization = "none";
                };
                sysmon-disk = {
                  type = "sysmon";
                  stat = "disk_used_pct";
                  path = "/";
                  visualization = "none";
                };
              };
              dock.enabled = false;
              theme = {
                mode = "dark";
                source = "builtin";
                builtin = "Catppuccin";
              };
              wallpaper = {
                enabled = true;
                fill_mode = "crop";
                directory = "${pkgs.wallpaper-outerspace}";
              };
              shell = {
                avatar_path = "${pkgs.nixos-icons}/share/icons/hicolor/256x256/apps/nix-snowflake.png";
                corner_radius_scale = 0.2;
                clipboard_enabled = true;
                time_format = "{:%H:%M}";
                polkit_agent = true;
              };
              location = {
                auto_locate = false;
                address = "Kyoto, Japan";
              };
            };
          };
        }
        # Hyprland-specific keybindings
        (lib.mkIf hyprlandEnabled {
          wayland.windowManager.hyprland.settings = {
            bind = [
              "$mainMod, V, exec, noctalia msg panel-toggle clipboard"
              "$mainMod, d, exec, noctalia msg panel-toggle launcher"
              "$mainMod SHIFT, d, exec, noctalia msg panel-toggle launcher /calc"
            ];
          };
        })
      ]
    else
      { }
  );
}
