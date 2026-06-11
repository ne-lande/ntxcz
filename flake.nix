{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    flake-parts.url = "github:hercules-ci/flake-parts";
  };
  outputs =
    inputs@{ self, ... }:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [
        "aarch64-darwin"
        "x86_64-darwin"
        "x86_64-linux"
      ];
      perSystem =
        { system, ... }:
        let
          pkgs = import inputs.nixpkgs {
            inherit system;
            config.allowUnfree = true;
          };
          tf = pkgs.terraform.withPlugins (p: [
            p.yandex-cloud_yandex
          ]);
        in
        {
          devShells = {
            default = pkgs.mkShell {
              nativeBuildInputs = with pkgs; [
                yandex-cloud
                tf
                steamcmd
              ];
              shellHook = ''
                _SA_ID_FILE="$PWD/.direnv/service-account-id"
                if [ -f "$_SA_ID_FILE" ]; then
                  export YC_TOKEN=$(yc iam create-token --impersonate-service-account-id "$(< "$_SA_ID_FILE")")
                  export YC_CLOUD_ID=$(yc config get cloud-id)
                  export YC_FOLDER_ID=$(yc config get folder-id)
                fi
              '';
            };
          };
        };
    };
}
