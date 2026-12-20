{
  config,
  lib,
  pkgs,
  ...
}:
let
  agentDir = ".senpi/agent";

  settingsJson = pkgs.writeText "senpi-settings.json" (
    builtins.toJSON {
      permissionPreset = "full-access";
      packages = [ ];
    }
  );
in
{
  home.packages = [
    pkgs.senpi
    pkgs.omo-native
    pkgs.ripgrep
  ];

  home.sessionVariables.OMO_CODING_AGENT_DIR = "${config.home.homeDirectory}/${agentDir}";

  home.activation.senpi = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    senpi_dir="$HOME/${agentDir}"
    $DRY_RUN_CMD mkdir -p "$senpi_dir"
    [ -f "$senpi_dir/settings.json" ] && $DRY_RUN_CMD mv -f "$senpi_dir/settings.json" "$senpi_dir/settings.json.old"
    $DRY_RUN_CMD cp -f "${settingsJson}" "$senpi_dir/settings.json"
    $DRY_RUN_CMD chmod u+w "$senpi_dir/settings.json"

    if [ -f "$senpi_dir/models.json" ] && ${pkgs.jq}/bin/jq -e '(.providers // {}) | has("cli-proxy-api")' "$senpi_dir/models.json" > /dev/null; then
      if [ -n "$DRY_RUN_CMD" ]; then
        echo "Would remove cli-proxy-api from $senpi_dir/models.json"
      else
        models_json="$(${pkgs.jq}/bin/jq 'del(.providers["cli-proxy-api"])' "$senpi_dir/models.json")"
        cp -p "$senpi_dir/models.json" "$senpi_dir/models.json.old"
        printf '%s\n' "$models_json" > "$senpi_dir/models.json"
      fi
    fi

    [ -f "$senpi_dir/sandbox.json" ] && $DRY_RUN_CMD mv -f "$senpi_dir/sandbox.json" "$senpi_dir/sandbox.json.old"
  '';
}
