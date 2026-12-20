let
  models = import ./crofai-models.nix;
  optionalAttrs = c: attrs: if c then attrs else { };

  mkModel =
    m:
    {
      inherit (m) name;
      limit = {
        inherit (m) context output;
      };
    }
    // optionalAttrs (m.reasoning or false) { reasoning = true; }
    // optionalAttrs (m.image or false) {
      modalities = {
        input = [
          "text"
          "image"
        ];
        output = [ "text" ];
      };
    }
    // optionalAttrs (m ? variants) {
      variants = builtins.listToAttrs (
        map (v: {
          name = v;
          value = { };
        }) m.variants
      );
    }
    // optionalAttrs (m ? cost) {
      cost = {
        inherit (m.cost) input output;
        cache_read = m.cost.cacheRead;
      };
    };
in
{
  "$schema" = "https://opencode.ai/config.json";
  plugin = [
    "opencode-comments-plugin"
    "@simonwjackson/opencode-direnv"
    "opencode-wakatime"
    "opencode-cache-hit"
    "@tarquinen/opencode-dcp"
  ];
  agent.title.model = "opencode-go/minimax-m2.7";
  provider = {
    CrofAI = {
      npm = "@ai-sdk/openai-compatible";
      name = "CrofAI";
      options.baseURL = "https://crof.ai/v1";
      models = builtins.mapAttrs (_: mkModel) models;
    };
  };
}
