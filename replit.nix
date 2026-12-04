{ pkgs }: {
  deps = [
    pkgs.jdk21
    pkgs.curl
    pkgs.jq
    pkgs.python3
    pkgs.unzip
  ];
}
