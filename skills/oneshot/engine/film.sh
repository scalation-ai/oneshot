#!/bin/bash
# film.sh: the one entry point. Run it from the user's folder: the film project is ./oneshot-output there
# (or the folder holding films.json, or MOTION_PROJECT, or an older ./motion-clip-output), and everything a film makes
# lands inside it.
#   init      film.sh init [folder]   set up the project in ./oneshot-output (or [folder]): brand.json,
#             story.md, rules.md, films.json, films/, reference/; renders/ fills as films are made
#   brand     film.sh brand [folder] [--write]   read the product's own fonts, colours, theme and name into brand.json
#   list      the project's films and their formats
#   new       film.sh new <id> phone|desktop|app [seconds] [--mood m[,m]] [--music track|file|none] [--voice [name]]
#             [--format f[,f]]   start a film from a template, registered (phone: a phone app; desktop: a web app in a
#             browser; app: a native desktop app on its computer's screen); it picks the edit style, the opening and the
#             music (a catalogue track of the mood), unlike the last film (--style, --open, --music to choose), and the
#             film takes its track's tempo; --voice: a narrator says each line as it appears; --format: its cuts, of
#             9:16, 16:9, 1:1 and 4:5 (or all)
#   music     film.sh music [mood]   the catalogue of CC0 tracks a film may use: tempo, moods, where each drops
#   capture   film.sh capture <url or file> <name> [width] [height]   a reference screenshot into reference/<name>.png
#   ref       film.sh ref <video>   a reference film in numbers (cuts, shot lengths, bursts, stillness, energy) into
#             reference/<video name>/ref.html, before a script is written against its feel
#   studio    open studio.html: every film of the project, both formats, with sound, scrubbable
#   gallery   every move of the library and every edit style and opening, live and as contact sheets with their speed,
#             to pick by looking: into renders/gallery/ in the project's brand (without a project, the engine's own
#             gallery/ folder, in its defaults); open its index.html
#   and per film, film.sh <film> <command> [format]:
#   build     inline the brand, fonts and library into films/<film>.html (every command does this first)
#   check     page errors, the engine's warnings, whether render(t) is pure (frames out of order match), and every
#             character the film's fonts cannot draw (drawn in a system font instead)
#   read      the film in numbers before anyone watches it: what carries each change of scene (or nothing does), the
#             rhythm and the rests, speed, cross-fades, legibility, the feed's safe zone, framing; into
#             renders/<film>-<format>/read.html (STRICT=1: exit 1 when a leg fails)
#   play      open the film alone in Chrome (it loops; space pauses, arrow keys step a frame)
#   stills    full-size frames at T="0,2.5,5" (default: one a second) into renders/<film>-<format>/stills (cleared first)
#   sheet     contact sheets, one frame every 0.125 s, into renders/<film>-<format>/
#   poster    the poster frame (T= or the film's "poster" second) into renders/
#   voice     a film with a voice: speak its lines (films/voice/), time each where its words appear, say which run long
#   music     film.sh <film> music [track|file|none]   the film's track bar by bar (how loud, where it rises and
#             drops), to cut it in the score; or another track, fetched and measured, the film moved to its tempo
#   audio     write the soundtrack from its score (films/<film>.score.cjs), the voice first if the film has one
#   onsets    the soundtrack's strongest hits against the bar lines (does the sound land on the picture)
#   listen    the soundtrack in numbers: hits a second, low end, mud, dings, beside the film's own track alone (what
#             the score adds on top of it is judged), and loudness against the series' other films (REF=<clip>: against
#             a reference instead)
#   preview   the film the user watches: rendered by HyperFrames at 1x with its motion blur (a 180 degree shutter,
#             never across a cut), into renders/. A preview without the shutter strobes on every fast move
#   subs      the film's words as caption files (.srt and .vtt) for a platform's own captions, timed as spoken in a film
#             with a voice, else as its lines show; preview and final write them next to the MP4
#   quick     1x, no motion blur: a fast look for yourself, never what the user is shown
#   final     the preview's motion blur at twice the size, scaled back down (4:5 stays at 1x); only once the preview is
#             approved. quick, preview and final print a line every tenth of the way with the time left, and keep
#             HyperFrames' full output in renders/<film>-<format>/render.log (KEEP=1 keeps its composition too)
#   gif       a looping GIF of the final (or the preview, rendered first if there is none), no sound (GIFW, GIFFPS)
# The format defaults to the film's first: phone (9x16), wide (16x9), square (1x1), 4x5, or all of the film's in turn.
set -e
ENGINE="$(cd "$(dirname "$0")" && pwd)"; CALLER="$PWD"
usage(){ sed -n '2,/^set -e/p' "$0" | sed '$d' | sed 's/^# \{0,1\}//'; }
OUT_DIR=oneshot-output                                 # the project's folder inside the user's folder
OLD_DIR=motion-clip-output                             # the same, from before the skill was renamed
[ -z "$1" ] && { usage; exit 1; }
command -v node >/dev/null || { echo "Node.js is missing. Install the LTS from https://nodejs.org, then run: bash \"$ENGINE/setup.sh\""; exit 1; }
[ -d "$ENGINE/node_modules/playwright" ] || { echo "The engine is not set up yet. Run once: bash \"$ENGINE/setup.sh\""; exit 1; }
# setup.sh keeps a copy of the lock it installed: a different one means the skill was updated since
cmp -s "$ENGINE/package-lock.json" "$ENGINE/node_modules/.oneshot-setup" || { echo "The skill was updated since the engine was set up. Run once: bash \"$ENGINE/setup.sh\""; exit 1; }
export NODE_PATH="$ENGINE/lib${NODE_PATH:+:$NODE_PATH}"   # scores load the sound kit: require('sfx')
json(){ node -e "$1" "${@:2}"; }

if [ "$1" = init ]; then
  P="${2:-$PWD/$OUT_DIR}"; P="$(mkdir -p "$P" && cd "$P" && pwd)"; mkdir -p "$P/films" "$P/reference"
  for f in brand.json story.md rules.md; do [ -e "$P/$f" ] || cp "$ENGINE/templates/$f" "$P/$f"; done
  [ -e "$P/films.json" ] || echo '{}' > "$P/films.json"
  [ -e "$P/.gitignore" ] || cp "$ENGINE/templates/gitignore" "$P/.gitignore"
  cp "$ENGINE/templates/studio.html" "$P/studio.html"; node "$ENGINE/meta.cjs" "$P" >/dev/null
  echo "Project ready in $P"
  echo "Fill in brand.json (colours, fonts, name), story.md (the numbers) and rules.md (what films may say),"
  echo "then start a film: bash \"$ENGINE/film.sh\" new <id> phone|desktop|app"; exit 0
fi

# the project: MOTION_PROJECT, else this folder if it holds films.json, else ./oneshot-output (or an older
# ./motion-clip-output when only that one exists)
if [ -n "$MOTION_PROJECT" ]; then PROJ="$MOTION_PROJECT"
elif [ -f "$PWD/films.json" ]; then PROJ="$PWD"
elif [ ! -f "$PWD/$OUT_DIR/films.json" ] && [ -f "$PWD/$OLD_DIR/films.json" ]; then PROJ="$PWD/$OLD_DIR"
else PROJ="$PWD/$OUT_DIR"; fi
if [ "$1" = ref ]; then   # a reference film: into the project's reference/ if there is a project, else next to the caller
  [ -n "$2" ] || { echo "usage: film.sh ref <video>"; exit 1; }
  V="$(cd "$CALLER" && cd "$(dirname "$2")" 2>/dev/null && pwd)/$(basename "$2")"; [ -f "$V" ] || { echo "'$2' is not a file"; exit 1; }
  N="$(basename "${2%.*}")"; if [ -f "$PROJ/films.json" ]; then O="$PROJ/reference/$N"; else O="$CALLER/$N-ref"; fi
  node "$ENGINE/tools/ref.cjs" "$V" "$O"; exit $?
fi
if [ "$1" = gallery ]; then   # in the project's brand when there is a project, else in the engine's defaults
  if [ -f "$PROJ/films.json" ]; then P="$(cd "$PROJ" && pwd)"; node "$ENGINE/tools/gallery.cjs" "$P/renders/gallery" "$P"
  else node "$ENGINE/tools/gallery.cjs" "$ENGINE/gallery"; fi; exit $?
fi
[ -f "$PROJ/films.json" ] || { echo "No film project here. Set one up with: bash \"$ENGINE/film.sh\" init (it makes ./$OUT_DIR)"; exit 1; }
PROJ="$(cd "$PROJ" && pwd)"; export MOTION_PROJECT="$PROJ"   # so the commands film.sh runs itself find it too
mkdir -p "$PROJ/films"; cd "$PROJ/films"
F=$1; CMD=$2
if [ "$F" = list ]; then json 'for(const[k,v]of Object.entries(require(process.argv[1])))console.log(`  ${k.padEnd(10)} ${v.title.padEnd(30)} ${v.formats.join(" ")}`)' "$PROJ/films.json"; exit 0; fi
if [ "$F" = studio ]; then
  cp "$ENGINE/templates/studio.html" "$PROJ/studio.html"; node "$ENGINE/meta.cjs" "$PROJ" >/dev/null
  for f in *.src.html; do [ -e "$f" ] && node "$ENGINE/build.cjs" "$PROJ" "$(basename "$f" .src.html)" >/dev/null; done
  URL="file://$PROJ/studio.html"; if command -v open >/dev/null; then open "$URL"; else xdg-open "$URL" >/dev/null 2>&1 || echo "$URL"; fi; exit 0
fi
export ONESHOT_CALLER="$CALLER"   # a music file the user names is a path from the folder film.sh was run in
if [ "$F" = new ]; then node "$ENGINE/tools/new.cjs" "$PROJ" "${@:2}"; exit $?; fi
if [ "$F" = music ]; then node "$ENGINE/tools/tracks.cjs" list "$2"; exit $?; fi
if [ "$F" = brand ]; then   # the product is the folder film.sh runs in (the one holding oneshot-output), or a given one
  SRC="$CALLER"; WR=""
  for a in "${@:2}"; do if [ "$a" = --write ]; then WR=--write; else SRC="$a"; fi; done
  SRC="$(cd "$CALLER" && cd "$SRC" 2>/dev/null && pwd)" || { echo "'$SRC' is not a folder"; exit 1; }
  case "$(basename "$SRC")" in "$OUT_DIR"|"$OLD_DIR") SRC="$(dirname "$SRC")";; esac
  node "$ENGINE/tools/brand.cjs" "$SRC" "$PROJ" $WR; exit 0
fi
if [ "$F" = capture ]; then
  [ -n "$2" ] && [ -n "$3" ] || { echo "usage: film.sh capture <url or file> <name> [width] [height]"; exit 1; }
  SRC="$2"
  if [[ "$SRC" != *://* ]]; then   # a file, relative to the folder film.sh was run from
    SRC="$(cd "$CALLER" && cd "$(dirname "$2")" 2>/dev/null && pwd)/$(basename "$2")"
    [ -f "$SRC" ] || { echo "'$2' is neither a file nor an address (https://...)"; exit 1; }
  fi
  mkdir -p "$PROJ/reference"; node "$ENGINE/tools/capture.cjs" "$SRC" "$PROJ/reference/$3.png" "${4:-1440}" "${5:-900}"; exit 0
fi
[ -z "$CMD" ] && { usage; exit 1; }
if [ "$CMD" = music ]; then   # the film's music, bar by bar; or another: a catalogue track, the user's file, or none
  if [ -z "$3" ]; then node "$ENGINE/tools/tracks.cjs" show "$PROJ" "$F"; else node "$ENGINE/tools/tracks.cjs" use "$PROJ" "$F" "$3"; fi; exit $?
fi
if [ "$3" = all ]; then   # every format of the film, in turn (an unknown film fails here: a loop over nothing would pass)
  FMTS="$(json 'const f=require(process.argv[1])[process.argv[2]];if(!f){console.error("Unknown film "+process.argv[2]);process.exit(1)}console.log(f.formats.join(" "))' "$PROJ/films.json" "$F")" || exit 1
  for x in $FMTS; do
    echo "== $F $x"; bash "$ENGINE/film.sh" "$F" "$CMD" "$x" || exit $?; done; exit 0
fi
META="$(node "$ENGINE/meta.cjs" "$PROJ" "$F" "$3")" || exit 1
eval "$META"
WORK="$OUTD/$ID-$FMT"; mkdir -p "$WORK"
node "$ENGINE/build.cjs" "$PROJ" "$ID" >/dev/null
T_="$ENGINE/tools"
soundtrack(){   # the voice's clips first, then the score
  if [ -n "$VOICE" ]; then node "$T_/voice.cjs" "$PROJ" "$ID" || exit $?; fi
  node "$SCORE" "$WAV" || exit $?; }
# the soundtrack again when it is missing or older than what it is made from: films.json (the film's music), the
# score, and for a film with a voice its lines (the source page) and their timing. Rebuilt only when missing, it
# outlived another track, a score edit or a changed line, and the film was heard (and measured) with its old sound
fresh_soundtrack(){
  local s; [ -f "$WAV" ] || { soundtrack; return; }
  for s in "$PROJ/films.json" "$SCORE" ${VOICE:+"$ID.src.html"} ${VOICE:+"$ID.voice.json"}; do
    if [ "$s" -nt "$WAV" ]; then soundtrack; return; fi; done; }
case $CMD in
  build) echo "built films/$HTML";;
  check) node "$T_/errs.cjs" "$HTML" "$Q" $W $H;;
  read)  node "$T_/read.cjs" "$HTML" $W $H "$Q" "$WORK" --fmt "$FMT" --title "$TITLE" ${STRICT:+--strict};;
  play)  URL="file://$PROJ/films/$HTML?${Q#&}"
         # a Chrome binary keeps the ?w=1 query; open(1) and xdg-open may drop it
         CH=""; for c in "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" google-chrome google-chrome-stable chromium chromium-browser; do
           if [ -x "$c" ] || command -v "$c" >/dev/null 2>&1; then CH="$c"; break; fi; done
         if [ -n "$CH" ]; then ("$CH" "$URL" >/dev/null 2>&1 &)
         elif command -v open >/dev/null; then open "$URL"; else xdg-open "$URL" >/dev/null 2>&1; fi;;
  stills) T=${T:-$(json 'console.log(Array.from({length:Math.ceil(+process.argv[1])},(_,i)=>i).join(","))' "$DUR")}
          rm -rf "$WORK/stills"; node "$T_/still.cjs" "$WORK/stills" "$T" "$HTML" $W $H "$Q"; echo "stills in $WORK/stills";;
  poster) T=${T:-$POSTER}; T=${T%%,*}; rm -rf "$WORK/poster"
          node "$T_/still.cjs" "$WORK/poster" "$T" "$HTML" $W $H "$Q"
          cp "$WORK/poster/"*.png "$OUTD/$TITLE $FMT poster.png"; echo "$OUTD/$TITLE $FMT poster.png";;
  voice) node "$T_/voice.cjs" "$PROJ" "$ID";;
  audio) soundtrack;;
  onsets) fresh_soundtrack
          if [ -n "$VOICE" ]; then   # the hits are the music's: measured without the voice, whose clips are listed after them
            NOVOICE=1 node "$SCORE" "$WORK/music.wav" >/dev/null; node "$T_/onsets.cjs" "$WORK/music.wav" "$BPM" 16 "$ID.voice.json"; rm -f "$WORK/music.wav"
          else node "$T_/onsets.cjs" "$WAV" "$BPM"; fi;;
  listen) fresh_soundtrack
          # against REF, else against the film's own track alone: what the score adds on top of it is what is judged
          if [ -n "$REF" ]; then node "$T_/listen.cjs" "$WAV" "$REF"
          else MUSICONLY=1 NOVOICE=1 node "$SCORE" "$WORK/music-alone.wav" >/dev/null
               node "$T_/listen.cjs" "$WAV" "$WORK/music-alone.wav" --own; rm -f "$WORK/music-alone.wav"; fi;;
  subs) node "$T_/subs.cjs" "$PROJ" "$ID" "$FMT" "$OUTD/$TITLE $FMT";;
  sheet) node "$T_/sheet.cjs" "$HTML" "$WORK/sheet" $DUR 0.125 $W $H "$Q";;
  quick|preview|final)
    # HyperFrames renders it (tools/hf.cjs): the film made a composition in renders/<film>-<format>/hf, its timeline
    # seeked 60 times a second, with HyperFrames' motion blur (none for quick); the final at twice the size, scaled down
    fresh_soundtrack
    if [ $CMD = final ]; then TAG=""; elif [ $CMD = preview ]; then TAG=" PREVIEW"; else TAG=" QUICK"; fi
    node "$T_/hf.cjs" "$HTML" "$WAV" $W $H $DUR "$Q" "$WORK/hf" "$OUTD/$TITLE $FMT$TAG.mp4" $CMD || exit 1
    [ -n "$KEEP" ] || { cp "$WORK/hf/render.log" "$WORK/render.log"; rm -rf "$WORK/hf"; }
    [ $CMD = quick ] || node "$T_/subs.cjs" "$PROJ" "$ID" "$FMT" "$OUTD/$TITLE $FMT$TAG";;
  gif) SRC="$OUTD/$TITLE $FMT.mp4"; [ -f "$SRC" ] || SRC="$OUTD/$TITLE $FMT PREVIEW.mp4"
       [ -f "$SRC" ] || { bash "$ENGINE/film.sh" "$F" preview "$FMT" || exit $?; }
       node "$T_/gif.cjs" "$SRC" "$OUTD/$TITLE $FMT.gif" $W $H "$GIFW" "$GIFFPS";;
  *) usage; exit 1;;
esac
