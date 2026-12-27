#!/bin/bash
# Does the daemon survive real projects? Each one is indexed, some of its files are saved, the daemon is restarted, and more files are saved.
# Rule, written down before the run: the daemon never ends by itself, and its log has no panic. A project that can't be fetched or isn't ready within ten minutes is only reported.
# PART 1..6 takes every sixth project. REPOS and PROGRAM replace the list and the program for a trial.
set -uo pipefail
export PART=${PART:-1}
W=${WORK:-/mnt/crash}; mkdir -p "$W" 2>/dev/null || { sudo mkdir -p "$W"; sudo chown "$(id -u)" "$W"; }
list="bevyengine/bevy tokio-rs/tokio clap-rs/clap ratatui/ratatui serde-rs/serde BurntSushi/ripgrep sharkdp/bat astral-sh/ruff helix-editor/helix meilisearch/meilisearch rust-lang/cargo alacritty/alacritty
starship/starship diesel-rs/diesel SeaQL/sea-orm actix/actix-web rust-lang/rust-analyzer nushell/nushell dani-garcia/vaultwarden hyperium/hyper leptos-rs/leptos iced-rs/iced tauri-apps/tauri rust-lang/mdBook
caddyserver/caddy uber-go/zap spf13/cobra gin-gonic/gin gohugoio/hugo prometheus/prometheus etcd-io/etcd traefik/traefik golang/tools junegunn/fzf charmbracelet/bubbletea go-gorm/gorm
sqlalchemy/sqlalchemy django/django pallets/flask pallets/click fastapi/fastapi psf/requests scrapy/scrapy pydantic/pydantic pytest-dev/pytest celery/celery encode/httpx python-poetry/poetry
vuejs/core nestjs/nest expressjs/express reduxjs/redux vitejs/vite sveltejs/svelte withastro/astro trpc/trpc prettier/prettier vuejs/pinia mui/base-ui nuxt/nuxt excalidraw/excalidraw axios/axios
google/gson jhy/jsoup spring-projects/spring-petclinic apache/commons-lang square/retrofit ReactiveX/RxJava junit-team/junit-framework mybatis/mybatis-3 google/guava projectlombok/lombok
square/okhttp Kotlin/kotlinx.coroutines square/kotlinpoet ktorio/ktor JetBrains/Exposed android/nowinandroid
DapperLib/Dapper JamesNK/Newtonsoft.Json Humanizr/Humanizer App-vNext/Polly dotnet/eShop FluentValidation/FluentValidation serilog/serilog
fmtlib/fmt nlohmann/json google/leveldb redis/redis curl/curl jqlang/jq gabime/spdlog catchorg/Catch2 google/googletest git/git facebook/folly libuv/libuv
rails/rails sinatra/sinatra jekyll/jekyll heartcombo/devise composer/composer laravel/framework guzzle/guzzle symfony/console
Alamofire/Alamofire vapor/vapor apple/swift-argument-parser AFNetworking/AFNetworking playframework/playframework typelevel/cats dart-lang/http felangel/bloc
elixir-lang/elixir phoenixframework/phoenix jgm/pandoc koalaman/shellcheck ocaml/dune Kong/kong edubart/nelua-lang imba/imba zigtools/zls tidyverse/dplyr ninenines/cowboy clojure/clojure
prometheus-community/helm-charts graphql/graphql-js terraform-aws-modules/terraform-aws-vpc noir-lang/noir ohmyzsh/ohmyzsh OpenZeppelin/openzeppelin-contracts protocolbuffers/protobuf ansible/ansible-examples"
list=${REPOS:-$list}
P=${PROGRAM:-}
if [ -z "$P" ]; then
  P=$W/gortex
  CGO_CFLAGS="-O2 -g -fno-strict-aliasing" CGO_CXXFLAGS="-O2 -g -fno-strict-aliasing" go build -trimpath -o "$P" ./cmd/gortex/ || { echo "RESULT BAD: the program can't be built"; exit 1; }
fi
echo "tested: $(git rev-parse HEAD^ 2>/dev/null), $(uname -s)"
alive() { [ "${1:-0}" -gt 1 ] && kill -0 "$1" 2>/dev/null; }
bad=0 n=0 done=0 late=0 away=0
one() {
  local repo=$1 L=${1//\//-} R s e pid=0 i phase
  [ -d "$repo" ] && L=$(basename "$repo") # the path of the socket must stay short
  R=$W/r/$L; rm -rf "$R"; mkdir -p "$R/home" "$R/tmp" "$R/x"
  if [ -d "$repo" ]; then cp -R "$repo" "$R/src"; else timeout 300 git clone -q --depth 1 "https://github.com/$repo" "$R/src" 2>/dev/null || { echo "AWAY $repo"; away=$((away+1)); return; }; fi
  e=(env -i PATH="$PATH" HOME="$R/home" TMPDIR="$R/tmp" XDG_CONFIG_HOME="$R/x/c" XDG_CACHE_HOME="$R/x/k" XDG_DATA_HOME="$R/x/d" XDG_STATE_HOME="$R/x/s" XDG_RUNTIME_DIR="$R/x" GOFLAGS=-mod=mod)
  save() { # ten code files, spread over the project: an empty line at the end, then one at the top
    git -C "$R/src" ls-files | grep -E '\.(rs|go|py|ts|tsx|js|vue|svelte|astro|java|kt|cs|c|h|cc|cpp|hpp|rb|php|swift|m|scala|dart|ex|exs|hs|ml|lua|nelua|imba|zig|R|erl|clj|tpl|graphql|tf|nr|sh|sol|proto|ya?ml)$' | awk -v s="$1" '{a[NR]=$0} END {k=int(NR/10); if(k<1)k=1; for(i=1+s;i<=NR;i+=k) if(c++<10) print a[i]}' | while IFS= read -r f; do
      [ -f "$R/src/$f" ] && [ ! -L "$R/src/$f" ] || continue
      printf '\n' >> "$R/src/$f"; sleep 0.2; { printf '\n'; cat "$R/src/$f"; } > "$R/tmp/f" && cat "$R/tmp/f" > "$R/src/$f"; sleep 0.2
    done
  }
  ready() { for i in $(seq 300); do alive "$pid" || return 2; s=$("${e[@]}" "$P" daemon status 2>&1); echo "$s" | grep -qE 'state +(ready \(|degraded)' && return 0; sleep 2; done; return 1; }
  start() { # the process number stands in the log
    "${e[@]}" "$P" daemon start >> "$R/daemon.log" 2>&1 < /dev/null &
    for i in $(seq 120); do
      pid=$(grep -rhoaE 'listening on .*\(pid [0-9]+\)' "$R/daemon.log" "$R/x" "$R/home" --include='*.log' 2>/dev/null | grep -oE '[0-9]+\)$' | tr -d ')' | sort -un | while read -r x; do kill -0 "$x" 2>/dev/null && echo "$x"; done | tail -1)
      [ -n "$pid" ] && "${e[@]}" "$P" daemon status > /dev/null 2>&1 && return 0; sleep 0.5
    done
    pid=0; tail -5 "$R/daemon.log" | cut -c1-300; return 1
  }
  local t=$SECONDS why=""
  for phase in index saves restart saves-after; do
    case $phase in
      index) start; timeout 900 "${e[@]}" "$P" track "$R/src" > "$R/track.log" 2>&1; ready;;
      saves) save 0; sleep 6; ready;;
      restart) "${e[@]}" "$P" daemon stop > /dev/null 2>&1; for i in $(seq 60); do alive "$pid" || break; sleep 0.5; done; alive "$pid" && why="didn't stop"; start && ready;;
      saves-after) save 1; sleep 6; ready;;
    esac
    case $? in 0) ;; 2) why="the daemon ended during: $phase"; break;; *) why="${why:-not ready in time: $phase}"; break;; esac
  done
  local files; files=$(echo "$s" | grep -F "$R/src" | sed 's/│/|/g' | awk -F'|' '{print $4" files,"$5" symbols"}' | tr -s ' ')
  [ -z "$why" ] && ! echo "$files" | grep -qE ' [1-9][0-9]* symbols' && why="nothing indexed: $(tail -2 "$R/track.log" | tr '\n' ' ' | cut -c1-300)"
  "${e[@]}" "$P" daemon stop > /dev/null 2>&1; sleep 1; alive "$pid" && kill -9 "$pid"
  if grep -rqaE '^panic:|^fatal error:|panic recovered|recovered panic|SIGSEGV|invalid memory address|nil map' "$R/daemon.log" "$R/x" --include='*.log' 2>/dev/null; then why="${why:+$why, }a panic in the log"; fi
  n=$((n+1))
  case $why in
    *panic*|*ended*) bad=$((bad+1)); echo "CRASH $repo: $why |$files, $((SECONDS-t)) s"; grep -rhaE -A24 '^panic:|^fatal error:|panic recovered|recovered panic|SIGSEGV|nil map' "$R/daemon.log" | grep -vE '^\s*$' | head -30 | cut -c1-220;;
    "") done=$((done+1)); echo "ok $repo |$files, $((SECONDS-t)) s";;
    *) late=$((late+1)); echo "LATE $repo: $why |$files, $((SECONDS-t)) s";;
  esac
  [ -n "${KEEP:-}" ] || rm -rf "$R"
}
i=0
for repo in $list; do i=$((i+1)); [ $((i % ${PARTS:-6})) = $((PART % ${PARTS:-6})) ] && one "$repo"; done
echo "part $PART: $n projects tried, $done fine, $bad crashed, $late not ready in time, $away not fetched"
if [ $bad = 0 ] && [ $done -gt 0 ]; then echo "RESULT GREEN"; else echo "RESULT RED: see CRASH above"; exit 1; fi
