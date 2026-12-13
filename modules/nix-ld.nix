{ pkgs, ... }:

{
    programs.nix-ld = {
        enable = true;
        # nix-ld already provides a default set of common libraries
        # (zlib, zstd, stdenv.cc.cc, curl, openssl, attr, libssh, bzip2,
        # libxml2, acl, libsodium, util-linux, xz, systemd).
        # Add extra libraries here only if an unpatched binary requires them.
        libraries = with pkgs; [
        ];
    };
}
