# installs the published v0.64.15 the way users do, on Linux or Windows (Git Bash), then indexes a small project and asks a question
set -u; bad=0; V=0.64.14; T=$(mktemp -d); say() { echo "RESULT $*"; }
ask() { # <gortex> <label>
  G=$1; P=$T/p-$2; mkdir -p $P; ( cd $P; git init -q .; printf 'module x\n\ngo 1.24\n' > go.mod; printf 'package x\n\nfunc Target() int { return 1 }\n' > a.go; printf 'package x\n\nfunc Caller() int { return Target() }\n' > b.go; git add .; git -c user.name=t -c user.email=t@t commit -qm x )
  "$G" version 2>&1 | head -2; "$G" version 2>&1 | grep -q "$V" && say "$2 version ok" || { say "$2 VERSION WRONG"; bad=1; }
  ( "$G" daemon start > $T/d-$2.log 2>&1 & ); for i in $(seq 60); do "$G" daemon status 2>/dev/null | grep -qiE 'ready|running' && break; sleep 1; done
  "$G" track "$P" 2>&1 | tail -1; for i in $(seq 60); do A=$("$G" call get_callers --index "$P" --arg id=a.go::Target 2>&1); echo "$A" | grep -q Caller && break; sleep 1; done
  echo "$A" | grep -q Caller && say "$2 finds the caller" || { say "$2 NO CALLER: $(echo "$A" | head -c 300)"; bad=1; }
  "$G" daemon stop 2>&1 | tail -1; }
case "$(uname -s)" in
MINGW*|MSYS*)
  powershell -NoProfile -ExecutionPolicy Bypass -Command "irm https://raw.githubusercontent.com/zzet/gortex/v0.64.15/scripts/install.ps1 | iex" 2>&1 | tail -15
  G=$(powershell -NoProfile -Command "[Environment]::GetEnvironmentVariable('Path','User') -split ';' | % { Join-Path \$_ 'gortex.exe' } | ? { Test-Path \$_ } | select -First 1" | tr -d '\r'); echo "installed: $G"
  [ -n "$G" ] && ask "$(cygpath -u "$G")" windows || { say "windows NOT INSTALLED"; bad=1; } ;;
*)
  curl -fsSL https://get.gortex.dev | sh 2>&1 | tail -15; G=$HOME/.local/bin/gortex
  [ -x $G ] && ask $G script || { say "script NOT INSTALLED"; bad=1; }
  cd $T; curl -fsSLO https://github.com/zzet/gortex/releases/download/v$V/gortex_linux_amd64.deb && sudo apt-get install -y ./gortex_linux_amd64.deb 2>&1 | tail -2; [ -x "$(dpkg -L gortex | grep '/bin/gortex$')" ] && $(dpkg -L gortex | grep '/bin/gortex$') version | grep -q $V && say "deb ok" || { say "deb BAD"; bad=1; }
  gh --version | head -1; curl -fsSLO https://github.com/zzet/gortex/releases/download/v$V/checksums.txt; for f in gortex_linux_amd64.rpm gortex_linux_amd64.apk gortex_linux_arm64.tar.gz gortex_darwin_amd64.tar.gz gortex_windows_amd64.zip; do curl -fsSLO https://github.com/zzet/gortex/releases/download/v$V/$f; done; grep -E 'linux_amd64.(rpm|apk|deb)|linux_arm64.tar.gz$|darwin_amd64|windows_amd64' checksums.txt | sha256sum -c 2>&1 | tail -7; grep -E 'linux_amd64.(rpm|apk|deb)|linux_arm64.tar.gz$|darwin_amd64|windows_amd64' checksums.txt | sha256sum -c --quiet && say "checksums ok" || { say "checksums BAD"; bad=1; } ;;
esac
say "install $(uname -s | cut -c1-5) bad=$bad"; exit $bad
