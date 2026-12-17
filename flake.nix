{
  description = "NixOS Configurations";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.11";
    nixpkgs-unstable.url = "github:nixos/nixpkgs/nixos-unstable";
    nixos-hardware.url = "github:nixos/nixos-hardware";
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    dms = {
      # url = "github:duxlabs-dev/dux-shell/stable";
      # url = "git+file:///home/doppler/Code/dux-shell?rev=43255a46ea01e9d0de1fe8ce9897c0d71566b2a8";
      url = "git+file:///home/doppler/Code/dux-shell?rev=5f46104102a4217c42873f0f04205141b22ca80a";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    dgop = {
      url = "github:duxlabs-dev/dux-gop";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    dots.url = "github:gvolpe/dots";
    # dux-search
    dsearch = {
      url = "github:duxlabs-dev/dux-search";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Decrypts the Ecowitt station credentials at activation into /run/agenix.
    agenix = {
      url = "github:ryantm/agenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Provides the freebuff CLI (npm's freebuff is not in nixpkgs); its
    # wrapBuddy patches the Bun binary's interpreter so NixOS can run it.
    llm-agents = {
      url = "github:numtide/llm-agents.nix";
      # Reuse the existing unstable pin; wrapBuddy ships inside this flake
      # itself, so following only affects the wrapper toolchain.
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    # Only used by hosts/thinkpad/disk.nix, which is behind the useDisko
    # switch in hosts/thinkpad/hardware-configuration.nix.
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    mdview = {
      url = "git+file:///home/doppler/Code/mdview?ref=release";
    };
    astigmo = {
      url = "github:dopplerreflect/astigmo";
    };
  };

  outputs =
    {
      nixpkgs,
      nixpkgs-unstable,
      nixos-hardware,
      home-manager,
      ...
    }@inputs:
    {
      formatter.x86_64-linux = nixpkgs.legacyPackages.x86_64-linux.nixfmt;
      # homeConfigurations.doppler = home-manager.lib.homeManagerConfiguration {
      #   pkgs = nixpkgs.legacyPackages.x86_64-linux;
      #   extraSpecialArgs = { inherit inputs; };
      #   modules = [ ./hosts/thinkpad/home.nix inputs.dots.homeModules.default ];
      # };
      nixosConfigurations = {
        thinkpad =
          let
            system = "x86_64-linux";
          in
          nixpkgs.lib.nixosSystem {
            inherit system;
            specialArgs = {
              inherit inputs;
              pkgs-unstable = nixpkgs-unstable.legacyPackages.${system};
            };
            modules = [
              ./hosts/thinkpad/hardware-configuration.nix
              {
                nixpkgs = {
                  hostPlatform = "x86_64-linux";
                };
              }
              ./hosts/common.nix
              ./hosts/thinkpad
              home-manager.nixosModules.home-manager
              {
                home-manager = {
                  useGlobalPkgs = true;
                  useUserPackages = true;
                  extraSpecialArgs = {
                    inherit inputs;
                    # pkgs-unstable = nixpkgs-unstable.legacyPackages.${system};
                  };
                  users.doppler = {
                    imports = [
                      ./hosts/thinkpad/home.nix
                      inputs.dots.homeModules.default
                    ];
                  };
                };
              }
            ];
          };
        # mom's laptop
        nixos = nixpkgs.lib.nixosSystem {
          specialArgs = { inherit inputs; };
          modules = [ ./hosts/mom/configuration.nix ];
        };
        # pi = nixpkgs.lib.nixosSystem {
        #   specialArgs = { inherit inputs nixos-hardware; };
        #   modules = [
        #     { nixpkgs.hostPlatform = "aarch64-linux"; }
        #     nixos-hardware.nixosModules.raspberry-pi-4
        #     ./hosts/common.nix
        #     ./hosts/pi
        #     home-manager.nixosModules.home-manager
        #     {
        #       home-manager = {
        #         useGlobalPkgs = true;
        #         useUserPackages = true;
        #         users.doppler = import ./hosts/pi/home.nix;
        #       };
        #     }
        #   ];
        # };
        # iso = nixpkgs.lib.nixosSystem {
        #   system = "x86_64-linux";
        #   modules = [
        #     "${nixpkgs}/nixos/modules/installer/cd-dvd/installation-cd-minimal.nix"
        #     ({ pkgs, ... }: {
        #       console.keyMap = "dvorak";
        #       environment.systemPackages = with pkgs; [
        #         borgbackup
        #         git
        #         helix
        #         disko
        #       ];
        #     })
        #   ];
        # };
      };
    };
}
