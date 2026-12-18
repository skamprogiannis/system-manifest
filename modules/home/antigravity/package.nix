{antigravity-cli, fetchurl}:
antigravity-cli.overrideAttrs (old: {
  version = "1.6.0";
  src = fetchurl {
    url = "https://storage.googleapis.com/antigravity-public/antigravity-cli/1.6.0-6289397793030144/linux-x64/cli_linux_x64.tar.gz";
    hash = "sha512-IT7EdlxtNKVwpldVq2f/s/ZIiL50geI1mHOqqoKKmb2iPouYI3WlYNBQJrUvoSpHUOeRsSm3hlmjWk/AZpyoQw==";
  };
  passthru = (old.passthru or {}) // {
    wholeVersion = "1.6.0-6289397793030144";
  };
})
