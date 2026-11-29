{ pkgs, hostPlatform, ... }:
{
  home.packages =
    with pkgs;
    [
      (rust-bin.stable.latest.default.override {
        extensions = [
          "rust-src"
          "rust-analyzer"
        ];
      })
      cargo-deny # dependency license checker
      cargo-cache # cache management
      cargo-nextest # test runner
      cargo-workspaces # workspace management
      cargo-machete # unused dependencies detector
      cargo-features-manager # unused feature detector
      # cargo-vet # crate security checker TODO: https://github.com/NixOS/nixpkgs/pull/370510
      sccache # ccache like compiler cache
      crate2nix
    ]
    ++ lib.optionals hostPlatform.isLinux [
      # Linter error occured on darwin
      cargo-watch # auto-reload
    ];
  # clang+mold could not resolve devEnv libraries defined in flake
  # so we need to set env vars in each project with `mold.override(p: { extraPackages = [ openssl ]; })`
  # home.file.".cargo/config.toml".text = ''
  #   		[target.x86_64-unknown-linux-gnu]
  #   		linker = "${pkgs.clang}/bin/clang"
  #   		rustflags = ["-C", "link-arg=-fuse-ld=${pkgs.mold}/bin/mold"]
  #   		'';
  home.file.".cargo/config.toml".text = ''
    [build]
    rustc-wrapper = "${pkgs.sccache}/bin/sccache"

    [build.gc]
    max-size = "250 GiB"
    shared-max-size = "50 GiB"
  '';
}
