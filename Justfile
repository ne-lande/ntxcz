set-sa:
    #!/usr/bin/env bash
    read -rp "Yandex Cloud service account ID: " _SA_ID
    printf '%s' "$_SA_ID" > .direnv/service-account-id
    direnv reload

@nix:
    NIXPKGS_ALLOW_UNFREE=1 nix develop --impure --command zeditor .

[group('deploy')]
[group('terraform')]
[working-directory: 'deploy']
validate:
    @terraform validate

[group('deploy')]
[group('terraform')]
[working-directory: 'deploy']
plan:
    @[ -n "$YC_TOKEN" ] || { echo "error: YC credentials not loaded — run 'just set-sa' first"; exit 1; }
    @terraform plan

[group('deploy')]
[group('terraform')]
[working-directory: 'deploy']
apply:
    @[ -n "$YC_TOKEN" ] || { echo "error: YC credentials not loaded — run 'just set-sa' first"; exit 1; }
    @terraform apply

[group('deploy')]
[group('terraform')]
[working-directory: 'deploy']
destroy:
    @[ -n "$YC_TOKEN" ] || { echo "error: YC credentials not loaded — run 'just set-sa' first"; exit 1; }
    @terraform destroy

[group('deploy')]
[working-directory: 'deploy']
ssh:
    @ssh yc-user@$(terraform output -raw external_ip)
