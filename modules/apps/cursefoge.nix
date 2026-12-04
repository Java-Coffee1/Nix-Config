{ pkgs, ... }: {
  # CurseForge has no official Linux app; Prism Launcher can import CurseForge
  # modpack .zip files directly and also browse/install packs in-app.
  environment.systemPackages = [
    pkgs.prismlauncher
  ];
}
