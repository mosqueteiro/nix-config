{ lib, rustPlatform, fetchFromGitHub }:

rustPlatform.buildRustPackage rec {
  pname = "allium";
  version = "3.10.0";

  src = fetchFromGitHub {
    owner = "juxt";
    repo = "allium-tools";
    rev = "v${version}";
    hash = "sha256-yMtRauSKAL+/RUdjzHc8BDr6ESWmZ6/H1qB9qka3pA0=";
  };

  cargoHash = "sha256-rSg08/eaeRHUJCf68Fq4kZUWmtsxL/45FFkYPHwV6I4=";

  cargoBuildFlags = [ "-p" "allium-cli" ];

  meta = {
    description = "CLI for checking and analysing Allium specification files";
    homepage = "https://github.com/juxt/allium-tools";
    license = lib.licenses.mit;
    maintainers = [ ];
    mainProgram = "allium";
  };
}
