# ╔═════════════════════════════════════════════════════════════════════════╗
# ║  configuration.nix                                                      ║
# ║  thirty-six · HP Elite x360 830 G9 · cyx                                ║
# ║  NixOS 26.05 (Yarara) · KDE Plasma 6 · Wayland · Linux latest          ║
# ╚═════════════════════════════════════════════════════════════════════════╝
{ config, lib, pkgs, inputs, ... }:

{
  networking.hostName          = "thirty-six";
  networking.networkmanager.enable = true;

  time.timeZone      = "Africa/Johannesburg";
  i18n.defaultLocale = "en_US.UTF-8";

  # ╔═════════════════════════════════════════════════════════════════════╗
  # ║  NIX                                                                ║
  # ║  Binary caches · store optimisation · automatic GC                 ║
  # ╚═════════════════════════════════════════════════════════════════════╝
  nix.settings = {
    trusted-users       = [ "root" "cyx" ];
    auto-optimise-store = true;            # hard-link identical files in /nix/store

    # Existing nix-community cache + Added Noctalia v5 Cachix cache
    extra-substituters        = [ 
      "https://nix-community.cachix.org" 
      "https://noctalia.cachix.org"
    ];
    extra-trusted-public-keys = [
      "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
      "noctalia.cachix.org-1:Z8ZndC0I/3O1fK8666M/9I8wK9Dfev49YQv47VwLd6c="
    ]; # <-- Semicolon fixed!
  };

  # Garbage-collect old generations weekly; keep last 14 days
  nix.gc = {
    automatic = true;
    dates     = "weekly";
    options   = "--delete-older-than 14d";
  };

  nixpkgs.config.allowUnfree = true;

  # ╔═════════════════════════════════════════════════════════════════════╗
  # ║  BOOT & KERNEL                                                      ║
  # ║  systemd-boot · latest kernel · silent boot · hibernate resume     ║
  # ╚═════════════════════════════════════════════════════════════════════╝
  boot.loader.systemd-boot.enable             = true;
  boot.loader.systemd-boot.configurationLimit = 5;    # keep only last 5 generations
  boot.loader.efi.canTouchEfiVariables        = true;
  boot.loader.timeout                         = 0;    # skip boot menu (hold Space to open)

  boot.initrd.systemd.enable = true;
  boot.initrd.verbose        = false;    # silence initrd — no walls of text

  boot.kernelPackages  = pkgs.linuxPackages_latest;
  boot.consoleLogLevel = 0;               # suppress all kernel console messages

  boot.kernelParams = [
    # ── hibernate resume ──────────────────────────────────────────────
    "resume=UUID=3b8c1850-55e7-4fee-b151-7347570da541"

    "quiet"
    "splash"
    "loglevel=0"
    "rd.systemd.show_status=false"
    "rd.udev.log_level=0"
    "udev.log_priority=0"
    "vt.global_cursor_default=0"
    "plymouth.use-simpledrm=1"
    
    # Power & Graphics stability tunables for 12th Gen Intel
    "mem_sleep_default=s2idle"
    "usbcore.autosuspend=-1"
    "i915.enable_psr=0"          # Disables Panel Self Refresh to prevent flickering
    "i915.enable_dc=0"           # Disables GPU power saving states causing the QGV errors
    "intel_idle.max_cstate=2"
  ];

  # Swap partition used as hibernate target
  boot.resumeDevice = "/dev/disk/by-uuid/3b8c1850-55e7-4fee-b151-7347570da541";

  # ╔═════════════════════════════════════════════════════════════════════╗
  # ║  PLYMOUTH — boot & shutdown splash                                  ║
  # ║  Theme: "rings" from adi1090x — circular dot spinner               ║
  # ╚═════════════════════════════════════════════════════════════════════╝
  boot.plymouth = {
    enable        = true;
    theme         = "rings";
    themePackages = [
      (pkgs.adi1090x-plymouth-themes.override {
        selected_themes = [ "rings" ];   # only build this one — saves ~500 MB
      })
    ];
  };

  # ╔═════════════════════════════════════════════════════════════════════╗
  # ║  FAST BOOT                                                          ║
  # ║  Kills the two biggest boot-time offenders on most NixOS systems   ║
  # ╚═════════════════════════════════════════════════════════════════════╝
  # NM wait-online blocks boot for 5–30s waiting for a full connection.
  systemd.services.NetworkManager-wait-online.enable = false;
  # Don't wait forever for services to stop on shutdown/reboot
  systemd.settings.Manager = {
    DefaultTimeoutStopSec = "10s";
    DefaultTimeoutStartSec = "15s";
  };

  # ╔═════════════════════════════════════════════════════════════════════╗
  # ║  SLEEP & HIBERNATE                                                  ║
  # ║  Suspend → hibernate after 6 min · shutdown-mode hibernate         ║
  # ╚═════════════════════════════════════════════════════════════════════╝
  systemd.sleep.settings.Sleep = {
    HibernateDelaySec = "6min";           # auto-hibernate 6 min after suspend
    HibernateMode     = "shutdown";        # write to disk, fully power off
  };

  # Skip RAM size check — needed when battery is degraded / swap is tight
  systemd.services.systemd-logind.environment = {
    SYSTEMD_BYPASS_HIBERNATION_MEMORY_CHECK = "1";
  };

  # ╔═════════════════════════════════════════════════════════════════════╗
  # ║  LID SWITCH                                                         ║
  # ╚═════════════════════════════════════════════════════════════════════╝
  services.logind.settings.Login = {
    HandleLidSwitch              = "suspend"; # close lid → suspend
    HandleLidSwitchExternalPower = "suspend"; # same on AC
    HandleLidSwitchDocked        = "ignore";  # don't suspend when docked
  };

  # ╔═════════════════════════════════════════════════════════════════════╗
  # ║  POWER MANAGEMENT                                                   ║
  # ║  TLP handles everything — aggressive on battery, relaxed on AC     ║
  # ╚═════════════════════════════════════════════════════════════════════╝
  services.power-profiles-daemon.enable = lib.mkForce false;
  powerManagement.enable                = true;
  powerManagement.powertop.enable       = true;
  services.thermald.enable              = true;
  services.upower.enable                = true;
  services.tlp = {
    enable   = true;
    settings = {
      # ── CPU ───────────────────────────────────────────────────────────
      CPU_SCALING_GOVERNOR_ON_AC    = "performance";
      CPU_SCALING_GOVERNOR_ON_BAT   = "powersave";
      CPU_ENERGY_PERF_POLICY_ON_AC  = "performance";
      CPU_ENERGY_PERF_POLICY_ON_BAT = "power";
      CPU_MIN_PERF_ON_AC            = 0;
      CPU_MAX_PERF_ON_AC            = 100;
      CPU_MIN_PERF_ON_BAT           = 0;
      CPU_MAX_PERF_ON_BAT           = 20;     # ruthless — raise to 50 for coding on battery
      CPU_BOOST_ON_AC               = 1;
      CPU_BOOST_ON_BAT              = 0;      # no turbo on battery
      CPU_HWP_DYN_BOOST_ON_AC       = 1;
      CPU_HWP_DYN_BOOST_ON_BAT      = 0;

      # ── Intel Iris Xe iGPU ────────────────────────────────────────────
      INTEL_GPU_MIN_FREQ_ON_BAT     = 100;
      INTEL_GPU_MAX_FREQ_ON_BAT     = 500;
      INTEL_GPU_BOOST_FREQ_ON_BAT   = 500;
      # ── NVMe storage ──────────────────────────────────────────────────
      DISK_DEVICES                  = "nvme0n1";
      DISK_APM_LEVEL_ON_BAT         = "127 127";
      DISK_IOSCHED_ON_BAT           = "mq-deadline";
      SATA_LINKPWR_ON_BAT           = "med_power_with_dipm";
      PCIE_ASPM_ON_BAT              = "powersupersave";
      NMC_ENABLE_POWER_SAVE_ON_BAT  = 1;
      # ── Battery health (HP BAT0 — already at ~71% health) ─────────────
      START_CHARGE_THRESH_BAT0      = 40;
      STOP_CHARGE_THRESH_BAT0       = 80;

      # ── Peripherals ───────────────────────────────────────────────────
      USB_AUTOSUSPEND               = 1;
      USB_EXCLUDE_BTUSB             = 1;      # keep Bluetooth alive on battery
      WIFI_PWR_ON_BAT               = "on";
      RUNTIME_PM_ON_BAT             = "auto";
      PLATFORM_PROFILE_ON_AC        = "performance";
      PLATFORM_PROFILE_ON_BAT       = "low-power";
    };
  };

  # ╔═════════════════════════════════════════════════════════════════════╗
  # ║  GRAPHICS — Intel Iris Xe (Alder Lake)                              ║
  # ╚═════════════════════════════════════════════════════════════════════╝
  hardware.graphics = {
    enable      = true;
    enable32Bit = true;           # needed for Steam, Wine, etc.
    extraPackages = with pkgs; [
      intel-media-driver    # iHD — VAAPI for 12th gen+ (replaces i965)
      intel-compute-runtime # OpenCL via NEO
      vpl-gpu-rt            # OneVPL: AV1 hardware encode/decode
      intel-ocl             # legacy OpenCL fallback
    ];
  };

  # ╔═════════════════════════════════════════════════════════════════════╗
  # ║  WAYLAND                                                            ║
  # ║  Force Electron, Mozilla and Qt apps onto Wayland                   ║
  # ╚═════════════════════════════════════════════════════════════════════╝
  environment.sessionVariables = {
    LIBVA_DRIVER_NAME  = "iHD";       # tell libva to use iHD
    VDPAU_DRIVER       = "va_gl";     # VDPAU → VAAPI bridge
    NIXOS_OZONE_WL     = "1";         # Electron apps use Wayland
    MOZ_ENABLE_WAYLAND = "1";         # Firefox / Thunderbird native Wayland
    QT_QPA_PLATFORM    = "wayland";   # Qt apps native Wayland
  };

  # ╔═════════════════════════════════════════════════════════════════════╗
  # ║  DESKTOP — KDE Plasma 6                                             ║
  # ╚═════════════════════════════════════════════════════════════════════╝
  services.xserver.enable      = true;
  services.xserver.xkb.layout = "us";
  
  programs.niri.enable = true;

  services.displayManager.sddm = {
    enable         = true;
    wayland.enable = true;   # run SDDM itself on Wayland
  };

  services.desktopManager.plasma6.enable = true;
  
  qt = {
    enable        = true;
    platformTheme = "kde";
    style         = "breeze";
  };

  # Strip bloat from the default Plasma install
  environment.plasma6.excludePackages = with pkgs.kdePackages; [
    elisa          # music player  — using mpv / Spotify
    kmahjongg      # games
    kmines
    ksudoku
    kpat
    konversation   # IRC client    — using Discord (Vesktop)
    ktorrent       # torrent       — using qBittorrent
    kdepim-runtime # Akonadi/email heavyweight
  ];

  # PipeWire — replaces PulseAudio, supports ALSA + JACK
  services.pipewire = {
    enable            = true;
    alsa.enable       = true;
    alsa.support32Bit = true;
    pulse.enable      = true;
    jack.enable       = true;   # JACK compat for Kdenlive / audio work
  };

  # ╔═════════════════════════════════════════════════════════════════════╗
  # ║  BLUETOOTH                                                          ║
  # ╚═════════════════════════════════════════════════════════════════════╝
  hardware.bluetooth = {
    enable      = true;
    powerOnBoot = true;
    settings.Policy.AutoEnable = "true";
  };
  services.blueman.enable = true;

  # ╔═════════════════════════════════════════════════════════════════════╗
  # ║  FINGERPRINT                                                        ║
  # ╚═════════════════════════════════════════════════════════════════════╝
  services.fprintd.enable = true;
  security.pam.services.sudo.fprintAuth     = true;  # sudo prompts
  security.pam.services.polkit-1.fprintAuth = true;  # GUI auth dialogs
  security.pam.services.login.fprintAuth = false;
  # ╔═════════════════════════════════════════════════════════════════════╗
  # ║  TYPOGRAPHY                                                         ║
  # ╚═════════════════════════════════════════════════════════════════════╝
  fonts = {
    enableDefaultPackages = true;
    packages = with pkgs; [
      nerd-fonts.jetbrains-mono                                             # coding font with icons
      nerd-fonts.symbols-only                                               # icon-only nerd font for status bars
      inputs.apple-fonts.packages.${pkgs.stdenv.hostPlatform.system}.sf-pro  # Updated to modern syntax
      inputs.apple-fonts.packages.${pkgs.stdenv.hostPlatform.system}.sf-mono # Updated to modern syntax
      inputs.apple-fonts.packages.${pkgs.stdenv.hostPlatform.system}.ny      # Updated to modern syntax
    ];
    fontconfig.defaultFonts = {
      sansSerif = [ "SF Pro Display" "SF Pro Text" ];
      monospace  = [ "SF Mono" "JetBrainsMono Nerd Font" ];
    };
  };

  # ╔═════════════════════════════════════════════════════════════════════╗
  # ║  SHELL & CLI                                                        ║
  # ╚═════════════════════════════════════════════════════════════════════╝
  programs.zsh = {
    enable                    = true;
    enableCompletion          = true;
    autosuggestions.enable    = true;
    syntaxHighlighting.enable = true;
    histSize                  = 50000;
  };

  programs.starship.enable = true;

  programs.zoxide = {
    enable               = true;
    enableZshIntegration = true;
  };

  programs.fzf = {
    fuzzyCompletion = true;
    keybindings     = true;
  };

  programs.direnv = {
    enable               = true;
    enableZshIntegration = true;
    nix-direnv.enable    = true;
  };

  programs.nix-index = {
    enable               = true;
    enableZshIntegration = true;
  };

  # ╔═════════════════════════════════════════════════════════════════════╗
  # ║  USER                                                               ║
  # ╚═════════════════════════════════════════════════════════════════════╝
    users.users.cyx = {
    isNormalUser = true;
    description  = "cyx";
    shell        = pkgs.zsh;
    # Merged all your required groups cleanly into a single array
    extraGroups  = [ "wheel" "networkmanager" "video" "audio" "input" "i2c" ];
  };


  # ╔═════════════════════════════════════════════════════════════════════╗
  # ║  PACKAGES                                                           ║
  # ╚═════════════════════════════════════════════════════════════════════╝
  environment.systemPackages = with pkgs; [
    # ── system essentials ─────────────────────────────────────────────
    git wget curl
    unzip zip p7zip
    neovim
    fastfetch inxi       # system info
    lm_sensors           # CPU/mobo temps
    powertop             # power analysis
    brightnessctl        # backlight control
    udiskie              # auto-mount removable drives
    ntfs3g               # NTFS read/write
    apple-cursor         # macOS-style cursor
    pavucontrol
    vicinae
    ddcutil

    # ── monitoring ────────────────────────────────────────────────────
    btop                 # beautiful resource monitor
    htop                 # classic process viewer
    nvtopPackages.intel  # Intel iGPU usage
    tlp                  # exposes tlp-stat CLI

    # ── on-screen keyboard (tablet/touch mode) ────────────────────────
    onboard
    maliit-keyboard

    # ── nix tooling ───────────────────────────────────────────────────
    nh                   # friendly nixos-rebuild wrapper
    nix-output-monitor   # pretty build output (nom)
    nix-index            # nix-locate: find which package owns a file
    comma                # run any nixpkg once: , cowsay hello
    cachix               # binary cache management
    nurl                 # generate nix fetcher calls from URLs
    nvd                  # diff two system closures

    # ── terminal & shell ──────────────────────────────────────────────
    alacritty            # GPU-accelerated terminal
    kitty                # feature-rich terminal
    fzf                  # fuzzy finder
    eza bat              # modern ls / cat
    ripgrep fd           # modern grep / find
    delta                # beautiful git diffs
    dust                 # intuitive disk usage (nicer du)
    procs                # nicer ps
    tmux                 # terminal multiplexer
    yazi                 # terminal file manager (Rust)
    glow                 # render Markdown in terminal

    # ── development ───────────────────────────────────────────────────
    vscodium             # VS Code without telemetry
    gh                   # GitHub CLI
    python3
    nodejs_22
    nixd                 # Nix LSP for editor support
    rustup               # Rust toolchain manager

    # ── creative & media ──────────────────────────────────────────────
    kdePackages.kdenlive # video editor (VAAPI-accelerated)
    handbrake            # video transcoding
    mpv                  # media player (VAAPI-accelerated)
    imagemagick          # CLI image processing
    inkscape             # vector graphics

    # ── KDE apps ──────────────────────────────────────────────────────
    kdePackages.filelight                 # disk usage sunburst visualiser
    kdePackages.partitionmanager         # GParted-equivalent
    kdePackages.kate                     # powerful text editor
    kdePackages.kcalc                    # calculator
    kdePackages.qtstyleplugin-kvantum    # Kvantum theming engine
    kdePackages.plasma-browser-integration

    # ── apps ──────────────────────────────────────────────────────────
    vesktop              # Discord client (Vencord-patched)
    obsidian             # notes / knowledge base
    pear-desktop         # desktop companion
    blueman              # Bluetooth manager
    qbittorrent          # torrent client

    # ── browser (from flake input) ────────────────────────────────────
    inputs.zen-browser.packages.${pkgs.stdenv.hostPlatform.system}.default
    
    # ── Official Firefox Nightly Binary ───────────────────────────────
    inputs.firefox.packages.${pkgs.stdenv.hostPlatform.system}.firefox-nightly-bin
  ];

# ── Unfree Predicate Exceptions ─────────────────────────────────────
  nixpkgs.config.allowUnfreePredicate = pkg: builtins.elem (lib.getName pkg) [
    "steam"
    "steam-original"
    "steam-run"
    "firefox-nightly-bin"
  ];

   # ── DDC/CI Monitor Controls (ddcutil) ──────────────────────────────
   boot.kernelModules = [ "i2c-dev" ];
  
   services.udev.extraRules = ''
    KERNEL=="i2c-[0-9]*", GROUP="i2c", MODE="0660"
   '';

  # ╔═════════════════════════════════════════════════════════════════════╗
  # ║  ALIASES                                                            ║
  # ╚═════════════════════════════════════════════════════════════════════╝
  environment.shellAliases = {
    # ── nix ───────────────────────────────────────────────────────────
    nix-switch = "sudo nixos-rebuild switch --flake /etc/nixos#thirty-six |& nom";
    nix-boot   = "sudo nixos-rebuild boot   --flake /etc/nixos#thirty-six |& nom";
    nix-conf   = "sudo nvim /etc/nixos/hosts/thirty-six/configuration.nix";
    nix-home   = "sudo nvim /etc/nixos/hosts/thirty-six/home.nix";
    nix-flake  = "sudo nvim /etc/nixos/flake.nix";
    nix-clean  = "sudo nix-collect-garbage -d && sudo nix-store --optimise";
    nix-diff   = "nvd diff /run/current-system result";

    # ── shell ─────────────────────────────────────────────────────────
    ls   = "eza --icons --group-directories-first";
    ll   = "eza -la --icons --group-directories-first --git";
    lt   = "eza --tree --icons --level=2";
    cat  = "bat --style=plain";
    cd   = "z";
    grep = "rg";
    find = "fd";
    df   = "dust";
    ps   = "procs";
    top  = "btop";

    # ── git ───────────────────────────────────────────────────────────
    g    = "git";
    ga   = "git add .";
    gc   = "git commit -m";
    gp   = "git push";
    gs   = "git status";
    glog = "git log --oneline --graph --decorate --all";

    # ── power ─────────────────────────────────────────────────────────
    battery = "cat /sys/class/power_supply/BAT0/capacity && cat /sys/class/power_supply/BAT0/status";
    tlpstat = "sudo tlp-stat -s";
  };

  system.stateVersion = "26.05";
}
