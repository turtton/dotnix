inputs:
let
  remoteNixpkgsPatches = import ../nixpkgs-patches.nix;
  stateVersion = "23.11";
  createSystem =
    {
      system, # String
      hostname, # String
      modules, # [path]
      # [{ username::String;
      #    confPath::path;                home-manager configuration path
      #    osUserConfig::(input: {...});  nixos user configurations
      # }]
      homes,
      homeModules ? [ ], # [path]
      sharedOptions ? { }, # Additional options to be passed to home-manager and nixos
      isWsl ? false,
    }:
    let
      originPkgs = inputs.nixpkgs.legacyPackages.${system};
      nixpkgs = originPkgs.applyPatches {
        name = "nixpkgs-patched";
        src = inputs.nixpkgs;
        patches = map originPkgs.fetchpatch remoteNixpkgsPatches;
      };
      pkgs-staging-next = import inputs.nixpkgs-staging-next {
        inherit system;
        config.allowUnfree = true;
      };
      lib = originPkgs.lib;
      hostPlatform = originPkgs.stdenv.hostPlatform;
      nixosSystem = import (nixpkgs + "/nixos/lib/eval-config.nix");
      usernames = map (h: h.username) homes;
      # Targets for home-manager configurations
      homemanageables = lib.filter (h: h.confPath or null != null) homes;
      # Creates users basic home-manager configurations
      users = lib.foldl (
        acc: elem:
        {
          "${elem.username}" =
            { ... }:
            {
              home = {
                inherit (elem) username;
                inherit stateVersion;
                homeDirectory = "/home/${elem.username}";
              };
              imports = [
                elem.confPath
              ];
            };
        }
        // acc
      ) { } homemanageables;
    in
    nixosSystem {
      inherit system;
      modules =
        modules
        ++ [
          ./../overlay/d-linux.nix
          ./../module
          sharedOptions
          inputs.sops-nix.nixosModules.sops
          inputs.bootvine.nixosModules.default
        ]
        ++ (lib.optionals isWsl) [
          inputs.nixos-wsl.nixosModules.wsl
        ]
        ++ (lib.optionals (users != [ ]) [
          inputs.aagl.nixosModules.default
          inputs.home-manager.nixosModules.home-manager
          ### home-manager configurations ####
          {
            home-manager = {
              inherit users;
              useGlobalPkgs = true;
              useUserPackages = true;
              sharedModules = homeModules ++ [
                ./../module
                sharedOptions
                inputs.nix-index-database.homeModules.default
                inputs.zen-browser.homeModules.beta
              ];
              extraSpecialArgs = {
                inherit
                  inputs
                  system
                  hostPlatform
                  pkgs-staging-next
                  isWsl
                  ;
                isHomeManager = true;
              };
              backupFileExtension = "backup";
            };
            nixpkgs.config.permittedInsecurePackages = [
              # Allow discord dependency
              "openssl-1.1.1w"
              # bitwarden https://github.com/NixOS/nixpkgs/issues/526914
              "electron-39.8.10"
            ];

          }
          {
            system.stateVersion = stateVersion;
          }
        ])
        ++
          lib.concatMap

            ### Nixos user settings ###
            (
              h:
              [
                ({
                  users.users."${h.username}" = {
                    description = lib.mkDefault "${h.username}";
                    isNormalUser = lib.mkDefault true;
                    extraGroups = [
                      "input"
                      "networkmanager"
                      "wheel"
                      "dialout"
                      "adbusers"
                      "kvm"
                      "docker"
                      "render"
                      "video"
                    ];
                  };
                })
              ]
              ++ lib.optional (h.osUserConfig or null != null) h.osUserConfig
            )
            homes;
      specialArgs = {
        inherit
          inputs
          hostname
          usernames
          system
          pkgs-staging-next
          hostPlatform
          isWsl
          ;
        isHomeManager = false;
      };
    };
  createDarwinConfig =
    {
      system,
      hostname,
      username,
      modules,
      homeModule,
      sharedOptions ? { }, # Additional options to be passed to home-manager and nix-darwin
    }:
    let
      originPkgs = inputs.nixpkgs.legacyPackages.${system};
      hostPlatform = originPkgs.stdenv.hostPlatform;
      nixpkgs = originPkgs.applyPatches {
        name = "nixpkgs-patched";
        src = inputs.nixpkgs;
        patches = map originPkgs.fetchpatch remoteNixpkgsPatches;
      };
      homeDirectory = "/Users/${username}";
    in
    inputs.nix-darwin.lib.darwinSystem {
      specialArgs = {
        inherit
          inputs
          hostname
          username
          system
          hostPlatform
          ;
      };
      modules = modules ++ [
        ./../overlay/d-darwin.nix
        inputs.mac-app-util.darwinModules.default
        inputs.home-manager.darwinModules.home-manager
        {
          networking.hostName = hostname;
          users.users."${username}".home = homeDirectory;
          nixpkgs.hostPlatform = system;
          nixpkgs.source = nixpkgs;
          system.stateVersion = 5;
          system.primaryUser = username;
          home-manager = {
            useGlobalPkgs = true;
            useUserPackages = true;
            sharedModules = [
              ./../module
              sharedOptions
              inputs.nix-index-database.homeModules.default
              inputs.zen-browser.homeModules.beta
              inputs.mac-app-util.homeManagerModules.default
            ];
            users."${username}" = homeModule // {
              home = {
                inherit username stateVersion homeDirectory;
                enableNixpkgsReleaseCheck = true;
              };
            };
            backupFileExtension = "backup";
            extraSpecialArgs = {
              inherit
                inputs
                system
                username
                hostPlatform
                ;
              isHomeManager = true;
              isWsl = false;
            };
          };
        }
      ];
    };
  # It is used for non nixos systems
  createHomeManagerConfig =
    {
      system,
      username,
      overlays ? [ ],
      modules,
    }:
    let
      pkgs = import inputs.nixpkgs {
        inherit system overlays;
        config = {
          allowUnfree = true;
        };
      };
      hostPlatform = pkgs.stdenv.hostPlatform;
    in
    inputs.home-manager.lib.homeManagerConfiguration {
      inherit pkgs;
      extraSpecialArgs = {
        inherit
          inputs
          username
          system
          hostPlatform
          ;
      };
      modules = modules ++ [
        {
          home = {
            inherit username stateVersion;
            homeDirectory = "/home/${username}";
          };
          programs.home-manager.enable = true;
        }
      ];
    };
in
{
  nixos = {
    # System configurations
    maindesk = createSystem {
      system = "x86_64-linux";
      hostname = "maindesk";
      modules = [
        ./maindesk/nixos.nix
      ];
      homes = [
        rec {
          username = "turtton";
          confPath = ./maindesk/home-manager-niri.nix;
          osUserConfig =
            { pkgs, ... }:
            {
              users.users."${username}" = {
                shell = pkgs.zsh;
                openssh.authorizedKeys.keys = [
                  "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIA/8nfHCulkm71YTzMXgrvTF+G9RQ9LUvy6pKat/FXot"
                ];
              };
              # imports = [
              #   (import ./../os/wm/plasma5.nix { inherit username; })
              # ];
              services.greetd = {
                enable = true;
                settings = {
                  initial_session = {
                    command = "niri-session";
                    user = username;
                  };
                  default_session = {
                    command = "${pkgs.tuigreet}/bin/tuigreet --time --cmd niri-session";
                    user = username;
                  };
                };
              };
            };
        }
      ];
      homeModules = [
        inputs.plasma-manager.homeManagerModules.plasma-manager
      ];
      sharedOptions = {
        packs.niri.enable = true;
        packs.noctalia.enable = true;
        packs.bemoji.enable = true;
        packs.android.enable = true;
        packs.remote-desktop = {
          enable = true;
          server = true;
        };
        packs.winapps.enable = false;
        packs.vial.enable = true;
        packs.bluray.enable = true;
        packs.bitwarden.enable = true;
        packs.jetbrains = {
          toolbox.enable = true;
          ides = {
            idea.enable = true;
            webstorm.enable = true;
            rust-rover.enable = true;
            datagrip.enable = true;
            pycharm.enable = true;
          };
        };
      };
    };
    bridgetop = createSystem {
      system = "x86_64-linux";
      hostname = "bridgetop";
      modules = [
        ./bridgetop/nixos.nix
      ];
      homes = [
        rec {
          username = "bbridge";
          confPath = ./bridgetop/home-manager-niri.nix;
          osUserConfig =
            { pkgs, ... }:
            {
              users.users."${username}" = {
                shell = pkgs.zsh;
                openssh.authorizedKeys.keys = [
                  "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIA/8nfHCulkm71YTzMXgrvTF+G9RQ9LUvy6pKat/FXot"
                ];
              };
              # imports = [
              #   (import ./../os/wm/plasma5.nix { inherit username; })
              # ];
              services.greetd = {
                enable = true;
                settings = {
                  initial_session = {
                    command = "niri-session";
                    user = username;
                  };
                  default_session = {
                    command = "${pkgs.tuigreet}/bin/tuigreet --time --cmd niri-session";
                    user = username;
                  };
                };
              };
            };
        }
      ];
      homeModules = [
        inputs.plasma-manager.homeManagerModules.plasma-manager
      ];
      sharedOptions = {
        packs.niri.enable = true;
        packs.noctalia.enable = true;
        packs.bemoji.enable = true;
        packs.remote-desktop.enable = true;
        packs.vial.enable = true;
        packs.bitwarden.enable = true;
        packs.jetbrains = {
          toolbox.enable = true;
          ides = {
            idea.enable = true;
            webstorm.enable = true;
            rust-rover.enable = true;
            datagrip.enable = true;
            pycharm.enable = true;
          };
        };
      };
    };
    virtbox = createSystem {
      system = "x86_64-linux";
      hostname = "virtbox";
      modules = [
        ./virtbox/nixos.nix
      ];
      homes = [
        rec {
          username = "turtton";
          confPath = ./virtbox/home-manager-hypr.nix;
          osUserConfig =
            { pkgs, ... }:
            {
              users.users."${username}".shell = pkgs.zsh;
              services.greetd = {
                enable = true;
                settings = {
                  initial_session = {
                    command = "Hyprland";
                    user = username;
                  };
                  default_session = {
                    command = "${pkgs.tuigreet}/bin/tuigreet --time --cmd start-hyprland";
                    user = username;
                  };
                };
              };
            };
        }
        # rec {
        #   username = "testuser";
        #   confPath = ./virtbox/home-manager-hypr.nix;
        #   osUserConfig = { pkgs, ... }: {
        #     users.users."${username}".shell = pkgs.zsh;
        #   };
        # }
      ];
      sharedOptions = {
        packs.bemoji.enable = true;
        packs.bitwarden.enable = true;
      };
    };
    atticserver = createSystem {
      system = "x86_64-linux";
      hostname = "atticserver";
      modules = [
        ./atticserver/nixos.nix
      ];
      homes = [
        rec {
          username = "atticserver";
          confPath = ./atticserver/home-manager.nix;
          osUserConfig =
            { pkgs, ... }:
            {
              users.users."${username}" = {
                shell = pkgs.zsh;
                hashedPassword = "$y$j9T$YBM6ZWl/jcXc0PAV6QMWd.$ZK0sLnObalAYMcFlAXRViFDdkOzkszowP3CWtEo.ky6";
                group = "users";
                extraGroups = [
                  "wheel"
                ];
                openssh.authorizedKeys.keys = [
                  "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIA/8nfHCulkm71YTzMXgrvTF+G9RQ9LUvy6pKat/FXot"
                ];
              };
            };
        }
      ];
    };
    wslac = createSystem {
      system = "x86_64-linux";
      hostname = "nixos";
      modules = [
        ./wslac/nixos.nix
      ];
      homes = [
        rec {
          username = "nixos";
          confPath = ./wslac/home-manager.nix;
          osUserConfig =
            { pkgs, ... }:
            {
              users.users."${username}" = {
                shell = pkgs.zsh;
              };
            };
        }
      ];
      isWsl = true;
    };
  };
  darwin = {
    "dreamac" =
      let
        identity = import ./dreamac/identity.nix;
      in
      createDarwinConfig {
        system = "aarch64-darwin";
        inherit (identity) hostname username;
        modules = [
          ./dreamac/darwin.nix
          { nix.settings.build-dir = identity.nixBuildDir; }
        ];
        homeModule = import ./dreamac/home-manager.nix;
        sharedOptions = {
          packs.jetbrains.ideavimrc.enable = true;
        };
      };
  };
  home-manager = {
    /*
      "turtton@virtbox" = createHomeManagerConfig {
      system = "x86_64-linux";
      username = "turtton";
      modules = [
        ./virtbox/home-manager.nix
        inputs.plasma-manager.homeManagerModules.plasma-manager
        ./../overlay
      ];
        };
    */
  };
}
