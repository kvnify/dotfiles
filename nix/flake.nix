{
  description = "kvn's dotfiles: CLI packages installed into the user Nix profile";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
  };

  outputs = { self, nixpkgs }:
    let
      systems = [
        "aarch64-darwin"
        "x86_64-darwin"
        "aarch64-linux"
        "x86_64-linux"
      ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
    in
    {
      packages = forAllSystems (pkgs: {
        # Install:  nix profile install ./nix
        # Update:   nix flake update --flake ./nix && nix profile upgrade --all
        default = pkgs.buildEnv {
          name = "dotfiles-packages";
          paths = with pkgs; [
            # Core
            git
            gh
            wget
            tree
            jq

            # Per-project environments (hooked in zshrc)
            direnv
            nix-direnv

            # JavaScript / TypeScript (typescript-language-server backs the Claude Code typescript-lsp plugin)
            bun
            nodejs
            pnpm
            typescript
            typescript-language-server

            # Search / navigation (used by fzf.vim)
            fzf
            ripgrep
            fd
            bat

            # Nix tooling
            nixfmt-rfc-style
          ];
        };
      });

      formatter = forAllSystems (pkgs: pkgs.nixfmt-rfc-style);
    };
}
