{ lib, stdenv, rustPlatform, fetchFromGitHub, makeWrapper, mpv, iina, yt-dlp, ffmpeg }:

rustPlatform.buildRustPackage rec {
  pname = "ani-cli-rs";
  version = "0.11.2";

  src = fetchFromGitHub {
    owner = "vorlie";
    repo = "ani-cli-rs";
    tag = version;
    hash = "sha256-vEE2EzDvL4JnCN4wfHwVF4asfdBtwMezigh4q/K1H9s=";
  };

  cargoHash = "sha256-jIuMsNjASNPAYXOdKN9VGVeexnuZBbGiHdItqoMxLqA=";

  nativeBuildInputs = [ makeWrapper ];

  # showcase_* integration tests call a hidden --demo-mode flag that the
  # default release build doesn't accept.
  checkFlags = [ "--skip=showcase_" ];

  # It logs to ./ani-cli-rs.log in the current directory by default; send that
  # to the cache dir instead. Players and download helpers are looked up on PATH at runtime. Suffix
  # (not prefix) so anything already on the user's PATH wins. macOS builds
  # always drive IINA; other desktops default to mpv.
  postInstall = ''
    wrapProgram $out/bin/ani-cli-rs \
      --run 'export ANI_CLI_LOG_PATH="''${ANI_CLI_LOG_PATH:-''${XDG_CACHE_HOME:-$HOME/.cache}/ani-cli-rs/ani-cli-rs.log}"' \
      --suffix PATH : ${lib.makeBinPath ([ yt-dlp ffmpeg ] ++ (if stdenv.hostPlatform.isDarwin then [ iina ] else [ mpv ]))}
  '';

  meta = {
    description = "Cross-platform Rust port of ani-cli";
    homepage = "https://github.com/vorlie/ani-cli-rs";
    license = lib.licenses.gpl3Only;
    mainProgram = "ani-cli-rs";
  };
}
