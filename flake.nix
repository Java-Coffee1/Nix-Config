{
  description = "NixOS configuration for javi's machines";
  inputs = {
    nixpkgs.url = "nixpkgs/nixos-26.11";
    nixpkgs-unstable.url = "nixpkgs/nixos-unstable";
    # nixpkgs-unstable-outline.url = "nixpkgs/6774f7bc253789b113a4f39285dc0fa100abeacc"; # just a temp fix for outline, until it gets merged into nixpkgs-unstable
    # Pins Stalwart to the exact build email-nixos-btw was configured against, so a routine
    # `nix flake update` of the main nixpkgs input can't silently change its version underneath us.
    nixpkgs-stalwart.url = "nixpkgs/f5c082a40f7571c266e74e80ae2e68aadd8a9fc7";
    nixos-hardware.url = "github:NixOS/nixos-hardware/master";
    agenix.url = "github:ryantm/agenix";

    mangowm = {
      url = "github:mangowm/mango";
      inputs.nixpkgs-unstable.follows = "nixpkgs";
    };

    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    noctalia = {
      # desktop ui
      # url = "github:noctalia-dev/noctalia";
      url = "github:noctalia-dev/noctalia/cachix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    hjem = {
      url = "github:feel-co/hjem";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    wallpapers = {
      url = "git+ssh://git@github.com/Java-Coffee1/wallpaper.git";
      flake = false;
    };
    yazi-plugins = {
      url = "github:yazi-rs/plugins";
      flake = false;
    };
    javamurraywebsite = {
      url = "git+ssh://git@github.com/Java-Coffee1/javamurraywebsite.git";
      flake = false;
    };
    government_crow_website = {
      url = "git+ssh://git@github.com/Java-Coffee1/government_crow_website.git";
      flake = false;
    };
    pawprints-arcade = {
      url = "git+ssh://git@git.uninsane.org/java/pawprints-arcade.git";
      flake = false;
    };
    media-tools = {
      url = "git+ssh://git@git.uninsane.org/java/media-tools.git";
    };
    authentiknix = {
      url = "github:nix-community/authentik-nix";
    };
    declarative-jellyfin = {
      url = "github:Sveske-Juice/declarative-jellyfin";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    copyparty = {
      url = "github:9001/copyparty";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixflix = {
      url = "github:kiriwalawren/nixflix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    phonecam = {
      url = "git+ssh://git@git.uninsane.org/java/phonecam.git";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    crafty = {
      url = "git+ssh://git@git.uninsane.org/java/crafty-4.git?ref=refs/tags/v4.11.1-oidc.3";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Sable v2 Matrix client; not in nixpkgs yet, this is a maintained fork
    # that adds Nix packaging on top of upstream git.sable.moe/SableClient/Sable-next.
    sable.url = "github:dweee/sable";
  }; # end of inputs

  outputs =
    {
      nixpkgs,
      treefmt-nix,
      agenix,
      ...
    }@inputs:
    let
      mkHost =
        {
          name,
          system ? "x86_64-linux",
          modules ? [ ],
        }:
        nixpkgs.lib.nixosSystem {
          inherit system;
          specialArgs = { inherit inputs; };
          modules = [
            ./hosts/${name}
            agenix.nixosModules.default
            { networking.hostName = name; }
          ]
          ++ modules;
        };
    in
    {
      formatter = nixpkgs.lib.genAttrs [ "x86_64-linux" "aarch64-linux" ] (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          treefmtEval = treefmt-nix.lib.evalModule pkgs ./treefmt.nix;
        in
        treefmtEval.config.build.wrapper // { inherit (treefmtEval) config; }
      );
      #########################
      ## VM Hosts
      #########################
      nixosConfigurations = {
        fw-nixos-btw = mkHost {
          name = "fw-nixos-btw";
          modules = [
            inputs.hjem.nixosModules.default
            ./home/javi/home.nix
          ];
        };
        fw-iso = mkHost {
          name = "fw-nixos-btw";
          modules = [
            inputs.hjem.nixosModules.default
            ./home/javi/home.nix
            "${nixpkgs}/nixos/modules/installer/cd-dvd/installation-cd-graphical-base.nix"
          ];
        };

        homelab-nixos-btw = mkHost {
          name = "homelab-nixos-btw";
          modules = [
            inputs.hjem.nixosModules.default
            ./home/javi/home.nix
          ];
        };
        linux-iso-btw = mkHost {
          name = "linux-iso-btw";
          modules = [
            inputs.hjem.nixosModules.default
            inputs.nixflix.nixosModules.default
            ./home/javi/home.nix
          ];
        };
        email-nixos-btw = mkHost {
          name = "email-nixos-btw";
          modules = [
            inputs.hjem.nixosModules.default
            ./home/javi/home.nix
          ];
        };
        email-nixos-btw-iso = mkHost {
          name = "email-nixos-btw";
          modules = [
            inputs.hjem.nixosModules.default
            ./home/javi/home.nix
            "${nixpkgs}/nixos/modules/installer/cd-dvd/installation-cd-minimal.nix"
          ];
        };
        sso-nixos-btw = mkHost {
          name = "sso-nixos-btw";
          modules = [
            inputs.hjem.nixosModules.default
            ./home/javi/home.nix
          ];
        };
        #########################
        ## Bear Metal
        #########################

        code-nixos-btw = mkHost {
          name = "code-nixos-btw";
          modules = [
            inputs.hjem.nixosModules.default
            ./home/javi/home.nix
          ];
        };

        nas-nixos-btw = mkHost {
          name = "nas-nixos-btw";
          modules = [
            inputs.hjem.nixosModules.default
            ./home/nas-admin/home.nix
          ];
        };

        game-nixos-btw = mkHost {
          name = "game-nixos-btw";
          modules = [
            inputs.hjem.nixosModules.default
            ./home/javi/home.nix
          ];
        };

        frame-nixos-btw = mkHost {
          name = "frame-nixos-btw";
          modules = [
            inputs.hjem.nixosModules.default
            inputs.nixos-hardware.nixosModules.microsoft-surface-pro-intel
            ./home/javi/home.nix
          ];
        };
      };
    };
}
