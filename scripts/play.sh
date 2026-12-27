#!/bin/zsh
# Play M.O.A.T. in the browser on this Mac. Nothing is written to the database.
#   scripts/play.sh            start (builds the app the first time)
#   scripts/play.sh --build    build again after changes
set -e
cd "$(dirname "$0")/.."
flutter=$(command -v flutter || find ~/.local/share/mise -maxdepth 6 -path '*bin/flutter' 2>/dev/null | head -1)
[[ -f backend/.local/rounds.json ]] || .venv/bin/python -m backend.devserver --export
if [[ "$1" == "--build" || ! -f app/build/play/index.html ]]; then
  (cd app && "$flutter" build web --release --no-web-resources-cdn --no-wasm-dry-run \
    --dart-define=MOAT_LOCAL_PLAY=true --output=build/play)
fi
.venv/bin/python -m backend.devserver & api=$!
python3 -m http.server 8080 --bind 127.0.0.1 --directory app/build/play >/dev/null 2>&1 & web=$!
trap 'kill $api $web 2>/dev/null' EXIT INT TERM
sleep 2
echo "\nM.O.A.T.: http://127.0.0.1:8080/?user=kristoffer   (ctrl-c stops it)"
echo "Jump ahead: curl -X POST 'http://127.0.0.1:8000/dev/advance?user=kristoffer&level=4&money=9000'"
[[ -n "$NO_OPEN" ]] || open "http://127.0.0.1:8080/?user=kristoffer"
wait
