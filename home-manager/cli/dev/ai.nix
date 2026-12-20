{
  pkgs,
  lib,
  hostPlatform,
  ...
}:
{
  imports = [
    ./opencode
    ./omo
    ./herdr
    ./senpi
    ./claude-code
  ];
  home = {
    packages =
      with pkgs;
      [
        cursor-cli
        llm-agents.copilot-cli
        llm-agents.codex
      ]
      ++ pkgs.lib.optionals hostPlatform.isLinux [
        llm-agents.chatgpt
        codex-latest
      ];
    sessionVariables = {
      CURSOR_AGENT_PATH = "${lib.getExe pkgs.cursor-cli}";
    };
  };
}
