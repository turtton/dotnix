{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  omoDir = "${config.home.homeDirectory}/.omo";

  omoConfig = {
    "$schema" =
      "https://raw.githubusercontent.com/code-yeongyu/oh-my-openagent/dev/assets/omo.schema.json";
    "[native]" = import ./senpi-base.nix;
    _migrations = [
      "2026-07-opencode-config-unification"
      "2026-08-reasoning-unification"
    ];
  };

  omoJsonc = pkgs.writeText "omo.jsonc" (builtins.toJSON omoConfig);
in
{
  imports = [
    inputs.skills-catalog.homeManagerModules.default
  ];

  home.activation.omo = lib.hm.dag.entryAfter [ "writeBoundary" "agent-skills" ] ''
    mkdir -p "${omoDir}"
    [ -f "${omoDir}/omo.jsonc" ] && mv -f "${omoDir}/omo.jsonc" "${omoDir}/omo.jsonc.old"
    cp -f ${omoJsonc} "${omoDir}/omo.jsonc"
    chmod u+w "${omoDir}/omo.jsonc"
  '';
}
