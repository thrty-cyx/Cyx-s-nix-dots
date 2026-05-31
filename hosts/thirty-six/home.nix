{ inputs, ... }:

{
  imports = [
    inputs.noctalia.homeModules.default
  ];

  home.stateVersion = "26.05";
  home.enableNixpkgsReleaseCheck = false;

  # Enable the environment 
  programs.noctalia.enable = true;

  # Configure Noctalia v5 word-for-word according to the documentation
  home.file.".config/noctalia/config.toml".text = ''
    [shell]
    ui_scale = 1.0

    [theme]
    scheme = "Lavender"
    dark_mode = true

    [bar.default]
    position = "top"
    thickness = 34
    width = "100%"
    margin = 0
    widgets = [
      "launcher",
      "workspaces",
      "clock",
      "network",
      "audio",
      "battery"
    ]
  '';
}
