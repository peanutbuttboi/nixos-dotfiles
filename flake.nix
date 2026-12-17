{
    inputs = {
        nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

        home-manager = {
            url = "github:nix-community/home-manager";
            inputs.nixpkgs.follows = "nixpkgs";
        };

        spicetify-nix = {
            url = "github:Gerg-L/spicetify-nix";
            inputs.nixpkgs.follows = "nixpkgs";
        };

        mddog = {
            url = "github:qu8n/mddog";
            inputs.nixpkgs.follows = "nixpkgs";
        };

        # Track the cachix branch and keep their own locked nixpkgs so store paths hit noctalia.cachix.org.
        umbriel.url = "github:noctalia-dev/umbriel/cachix";
        noctalia.url = "github:noctalia-dev/noctalia/cachix";
        noctalia-greeter.url = "github:noctalia-dev/noctalia-greeter/cachix";
        luciole.url = "github:noctalia-dev/luciole/cachix";

        # Keep llm-agents' own locked nixpkgs so store paths hit cache.numtide.com.
        llm-agents.url = "github:numtide/llm-agents.nix";
    };

    outputs = { self, nixpkgs, home-manager, ... } @ inputs: {
        nixosConfigurations.bottle = nixpkgs.lib.nixosSystem {
            specialArgs = { inherit inputs; };
            modules = [
                ./configuration.nix
                home-manager.nixosModules.home-manager
                {
                    home-manager = {
                        useGlobalPkgs = true;
                        useUserPackages = true;
                        extraSpecialArgs = { inherit inputs; };
                        users.peanut = import ./home;
                        backupFileExtension = "backup";
                    };
                }
            ];
        };
    };
}
