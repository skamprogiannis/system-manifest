{
  go_1_27,
  fetchurl,
}:
go_1_27.overrideAttrs (finalAttrs: _: {
  version = "1.27.5";
  src = fetchurl {
    url = "https://go.dev/dl/go${finalAttrs.version}.src.tar.gz";
    hash = "sha256-cri6xmlmaxpycG8HA7q/iTbzFhg6/UzcR5rbKlmzR3k=";
  };
})
