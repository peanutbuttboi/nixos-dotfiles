{ lib, pkgs, ... }:

let
    mkScript =
        { name, src, runtimeInputs ? [ ] }:
        pkgs.stdenvNoCC.mkDerivation {
            inherit name;
            dontUnpack = true;
            nativeBuildInputs = [ pkgs.makeWrapper ];
            buildInputs = [ pkgs.bash pkgs.python3 ];

            installPhase = ''
                install -Dm755 ${src} $out/libexec/${name}
                patchShebangs $out/libexec/${name}
                mkdir -p $out/bin
                makeWrapper $out/libexec/${name} $out/bin/${name} \
                    ${lib.optionalString (runtimeInputs != [ ]) "--prefix PATH : ${lib.makeBinPath runtimeInputs}"}
            '';
        };
in
{
    home.packages = [
        (mkScript {
            name = "ocr";
            src = ../scripts/ocr;
            runtimeInputs = with pkgs; [
                coreutils
                gnused
                grim
                slurp
                (tesseract.override { enableLanguages = [ "eng" ]; })
                imagemagick
                libnotify
                wl-clipboard
            ];
        })

        (mkScript {
            name = "ocr-math";
            src = ../scripts/ocr-math;
            runtimeInputs = with pkgs; [
                grim
                slurp
                wl-clipboard
            ];
        })

        (mkScript {
            name = "comfy";
            src = ../scripts/comfy;
            runtimeInputs = with pkgs; [
                coreutils
                direnv
                git
            ];
        })

        (mkScript {
            name = "pib";
            src = ../scripts/pib;
            runtimeInputs = with pkgs; [
                coreutils
                which
                bubblewrap
            ];
        })
    ];
}
