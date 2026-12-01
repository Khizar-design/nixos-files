{ config, lib, pkgs, inputs, ... }:

let
  cfg = config.khizar.packages;

  group = name: description: lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "${description} (see modules/system/packages.nix for the list).";
  };
in
{
  options.khizar.packages = {
    core.enable        = group "core" "Base CLI tooling";
    desktop.enable     = group "desktop" "Wayland desktop bits: shell, launcher, file manager, clipboard";
    browser.enable     = group "browser" "Zen Browser and Brave Origin";
    dev.enable         = group "dev" "Editors, IDEs, Node/Python toolchains";
    media.enable       = group "media" "Players, OBS, anime/podcast CLIs";
    office.enable      = group "office" "LibreOffice, Obsidian, Protonmail, Teams";
    ai.enable          = group "ai" "LM Studio and Claude Code";
    appearance.enable  = group "appearance" "GTK theme and cursor packages";
    fonts.enable       = group "fonts" "System font set";
    security.enable    = group "security" "Wireshark with a dumpcap setcap wrapper";

    extra = lib.mkOption {
      type = lib.types.listOf lib.types.package;
      default = [ ];
      description = "Host-specific extras that do not belong to a group.";
    };
  };

  config = lib.mkMerge [
    {
      nixpkgs.config.allowUnfree = true;
      programs.zsh.enable = true;
      # Run prebuilt dynamic binaries (Hermes installer's pinned uv, Python, Node)
      programs.nix-ld.enable = true;
      environment.systemPackages = cfg.extra;

      nixpkgs.overlays = [
        (final: prev: {
          noctalia-shell = final.writeShellScriptBin "noctalia-shell" ''
            bin=${final.noctalia}/bin/noctalia

            if [ "$1" = "ipc" ] && [ "$2" = "call" ]; then
              shift 2
              case "$1 $2" in
                "launcher toggle")     exec "$bin" msg panel-toggle launcher ;;
                "lockScreen lock")     exec "$bin" msg session lock ;;
                "sessionMenu toggle")  exec "$bin" msg panel-toggle session ;;
                "launcher clipboard")  exec "$bin" msg panel-toggle clipboard ;;
                "volume increase")     exec "$bin" msg volume-up ;;
                "volume decrease")     exec "$bin" msg volume-down ;;
                "volume muteOutput")   exec "$bin" msg volume-mute ;;
                "volume muteInput")    exec "$bin" msg mic-mute ;;
                "media next")          exec "$bin" msg media next ;;
                "media previous")      exec "$bin" msg media previous ;;
                "media playPause")     exec "$bin" msg media toggle ;;
                "brightness increase") exec "$bin" msg brightness-up ;;
                "brightness decrease") exec "$bin" msg brightness-down ;;
                "monitors off")        exec "$bin" msg dpms-off ;;
                *)
                  echo "noctalia-shell compat shim: no v5 mapping for 'ipc call $1 $2'" >&2
                  exit 1
                  ;;
              esac
            fi

            exec "$bin" "$@"
          '';
        })

        (final: prev: {
          ani-cli = prev.ani-cli.overrideAttrs (old: {
            version = "5.1.0-hianime";
            src = final.fetchFromGitHub {
              owner = "U-L-M-S";
              repo = "ani-cli";
              rev = "1e13b7666649b6a254c011fcb4916f78b7a55bf6";
              hash = "sha256-ViZ0WAoDRkj9C3TUp1S0va8cTmxRzFsdzu4fN34Jst0=";
            };
            postPatch = (old.postPatch or "") + ''
              sed -i 's/data-server-name="HD-1"/data-server-name="ZokoAnime"/' ani-cli
            '';
          });
        })

        # aw-core 0.5.17 requires peewee 3 but nixpkgs' peewee is now 4.x.
        # Upstream aw-core 0.5.18 allows peewee 4; drop this once nixpkgs bumps it.
        (final: prev: {
          pythonPackagesExtensions = prev.pythonPackagesExtensions ++ [
            (pyfinal: pyprev: {
              aw-core = pyprev.aw-core.override { peewee = pyfinal.peewee_3; };
            })
          ];

          # Already fixed in nixpkgs master; drop once the lock moves past it.
          aw-qt = prev.aw-qt.overridePythonAttrs {
            makeWrapperArgs = [
              "--suffix"
              "PATH"
              ":"
              (final.lib.makeBinPath [ final.xdg-utils ])
            ];
          };
        })
      ];
    }

    (lib.mkIf cfg.core.enable {
      environment.systemPackages = with pkgs; [
        ethtool
        vim
        neovim
        fastfetch
        fetch
        wget
        git
        tree
        unzip
        rsync
        btop
        openssh
        bash-completion
        kdePackages.okular
      ];
    })

    (lib.mkIf cfg.desktop.enable {
      environment.systemPackages = with pkgs; [
        alacritty
        noctalia-shell
        rofi
        thunar
        tumbler
        swaybg
        wlsunset
        xwayland-satellite
        wl-clipboard
        cliphist
        grim
        slurp
      ];
    })

    (lib.mkIf cfg.browser.enable {
      environment.systemPackages = with pkgs; [
        inputs.zen-browser.packages.${pkgs.stdenv.hostPlatform.system}.default
	brave-origin
      ];
    })

    (lib.mkIf cfg.dev.enable {
      environment.systemPackages = with pkgs; [
        nodejs_22
        bun
        pnpm
        python3
        gnumake
        jetbrains.idea
        vscode
        inputs.vm-curator.packages.${pkgs.system}.default
      ];
    })

    (lib.mkIf cfg.media.enable {
      environment.systemPackages = with pkgs; [
        vlc
        obs-studio
        ani-cli
        ani-skip
        castero
        poppler-utils
      ];
    })

    (lib.mkIf cfg.office.enable {
      environment.systemPackages = with pkgs; [
        libreoffice-stable
        obsidian
        teams-for-linux
        protonmail-desktop
      ];
    })

    (lib.mkIf cfg.ai.enable {
      environment.systemPackages = with pkgs; [
        claude-code
        lmstudio

        # LifeOS capabilities (Doctor): work system, hook JSON, media, YouTube, images, Fabric
        gh
        jq
        ffmpeg
        yt-dlp
        imagemagick
        fabric-ai
      ];
    })

    (lib.mkIf cfg.appearance.enable {
      environment.systemPackages = with pkgs; [
        capitaine-cursors
        adw-gtk3
      ];
    })

    (lib.mkIf cfg.fonts.enable {
      fonts.fontDir.enable = true;
      fonts.packages = with pkgs; [
        inter
        noto-fonts
        noto-fonts-cjk-sans
        noto-fonts-color-emoji
        cantarell-fonts
        liberation_ttf
        jetbrains-mono
        nerd-fonts.jetbrains-mono
        nerd-fonts.meslo-lg
        fira-code
        libre-baskerville
      ];
    })

    (lib.mkIf cfg.security.enable {
      programs.wireshark = {
        enable = true;
        package = pkgs.wireshark;
      };
    })
  ];
}
