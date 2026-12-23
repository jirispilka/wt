#!/usr/bin/env bash
# Session-id parsing, the PR card, and what wt opens where.
set -uo pipefail
cd "$(dirname "$0")"

fail=0
t() { # <desc> <expected> <actual>
    if [ "$2" = "$3" ]; then printf 'ok   %s\n' "$1"
    else printf 'FAIL %s: want %q got %q\n' "$1" "$2" "$3"; fail=1; fi
}

u=https://claude.ai/code/session_01AbC_x-1
eval "$(sed -n '/^norm_session()/,/^}/p' wt)"
t "bare id"        "$u" "$(norm_session session_01AbC_x-1)"
t "api cse_ id"    "$u" "$(norm_session cse_01AbC_x-1)"
t "full url"       "$u" "$(norm_session "$u")"
t "junk rejected"  "1"  "$(norm_session /home/jirka >/dev/null; echo $?)"
t "empty rejected" "1"  "$(norm_session "" >/dev/null; echo $?)"

# keep in sync with the scan() in wt-status's jq program
scan='https://claude\\.ai/code/session_[A-Za-z0-9_-]+'
body() { jq -rn --arg b "$1" "((\$b | [scan(\"$scan\")] | last) // \"\")"; }
# the activity join key comes from the worktree PATH, so a checkout inside the
# worktree cannot rename the activity; branches keep their slashes
eval "$(sed -n '/^wt_name()/,/^}/p' wt)"
t "wt_name flat"    "repo: main"     "$(wt_name "$HOME/.worktrees/repo/main")"
t "wt_name slashes" "repo: feat/a/b" "$(wt_name "$HOME/.worktrees/repo/feat/a/b")"

# the per-repo marker: same repo -> same slot forever (no state anywhere), and
# an explicit WT_REPO_MARKS entry beats the hash
eval "$(sed -n '/^repo_mark()/,/^}/p' wt)"
mark() { IFS=$'\t' read -r e a i <<<"$(repo_mark "$1")"; printf '%s %s %s\n' "$e" "$a" "$i"; }
t "mark stable"     "$(WT_REPO_MARKS= mark wt)" "$(WT_REPO_MARKS= mark wt)"
t "mark in palette" "1" \
  "$(WT_REPO_MARKS= mark wt | grep -cE '^(.) (203|215|221|114|75|141|137|245) folder-(red|orange|yellow|green|blue|violet|brown|grey)$')"
t "mark override"   "🟢 114 folder-green" "$(WT_REPO_MARKS="wt:green" mark wt)"
t "mark emoji"      "🌳 114 folder-green" "$(WT_REPO_MARKS="other:red wt:green:🌳" mark wt)"
t "mark bad color"  "$(WT_REPO_MARKS= mark wt)" "$(WT_REPO_MARKS="wt:puce" mark wt)"

t "pr body link"   "$u" "$(body "closes #12

🤖 Generated with [Claude Code](https://claude.com/claude-code)
Session: $u")"
t "no link"        ""   "$(body "just a normal PR body")"
t "last wins"      "$u" "$(body "https://claude.ai/code/session_old $u")"

# wt-status and wt end to end, hermetic: a linked worktree under a fake HOME and
# stubs on PATH for everything that reaches GitHub, Plasma or an app. Stubs log
# their arguments to $tmp/log.
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
wtp="$tmp/.worktrees/repo/feat-x"
mkdir -p "$tmp/repo" "$tmp/bin" "$tmp/cache/wt-status" "$tmp/run"
git -C "$tmp/repo" init -q -b main
git -C "$tmp/repo" -c user.name=t -c user.email=t@t commit -q --allow-empty -m x
git -C "$tmp/repo" worktree add -q -b feat-x "$wtp"
cat >"$tmp/bin/gh" <<'SH'
#!/bin/sh
[ "$1 $2 $3" = "pr list --head" ] && {
    # merged PRs, one "<branch> <head sha> [<earlier commit>]" per line
    for q; do :; done
    while read -r b sha old; do
        [ "$b" = "$4" ] && printf '[{"number":7,"headRefOid":"%s","commits":[{"oid":"%s"},{"oid":"%s"}]}]' \
            "$sha" "$old" "$sha" | jq -r "$q"
    done <"$MERGED"
    exit 0
}
[ "$1 $2" = "api graphql" ] && { cat "$MYPRS"; exit; }
case "$1 $2 $3" in
"pr view 9") echo "OPEN false away"; exit ;;
"pr view 10") echo "OPEN true free"; exit ;;
"pr view "[0-9]*) exit 1 ;;
esac
[ "$1" = repo ] && { echo https://github.com/o/r; exit; }
[ "$FAKE_PR_STATE" = NONE ] && exit 1
case "$*" in *"-q .url"*) echo https://github.com/o/r/pull/7; exit ;; esac
printf '{"number":7,"title":"T","url":"https://github.com/o/r/pull/7","state":"%s","isDraft":false,"author":{"login":"me"},"reviewDecision":"","latestReviews":[],"reviewRequests":[],"statusCheckRollup":[],"closingIssuesReferences":[],"additions":1,"deletions":0,"mergeStateStatus":"CLEAN","body":""}\n' "$FAKE_PR_STATE" | jq -c ". + $FAKE_PR_EXTRA"
SH
cat >"$tmp/bin/qdbus6" <<'SH'
#!/bin/sh
case "$*" in
*CurrentActivity) echo id1 ;;
*ListActivities) echo id1 ;;
*ActivityName*) echo "$FAKE_ACTIVITY" ;;
*SetActivityDescription*) printf '%s\n' "$5" >"$HOME/desc" ;;
esac
SH
cat >"$tmp/bin/herdr-app" <<'SH'
#!/bin/sh
[ -n "$FAKE_SPACES" ] || exit 1
[ "$1" = ls ] && { echo "$FAKE_SPACES"; exit; }
echo "herdr $*" >>"$LOG"
SH
for app in t3 google-chrome webstorm wezterm; do
    printf '#!/bin/sh\necho "%s $*" >>"$LOG"\n' "$app" >"$tmp/bin/$app"
done
printf '#!/bin/sh\n' >"$tmp/bin/sleep"   # wt add keeps a 120s sleeper around
chmod +x "$tmp"/bin/*
# a cloud session working on this branch: agents must not touch the PR verdict
jq -n --arg ts "$(date -u +%Y-%m-%dT%H:%M:%S.000000Z)" '{at: (now | floor), sessions: [
    {id: "cse_01AbC", url: "https://claude.ai/code/session_01AbC", title: "T",
     state: "working", detail: "", needs_action: null, category: "", unread: false,
     repos: [], heads: [["", "feat-x"]], updated_at: $ts}]}' >"$tmp/cache/wt-status/cloud.json"
box() { # <cmd…> — run with the fake HOME and the stubs
    env HOME="$tmp" XDG_CACHE_HOME="$tmp/cache" XDG_CONFIG_HOME="$tmp/config" \
        XDG_RUNTIME_DIR="$tmp/run" LOG="$tmp/log" MERGED="$tmp/merged" MYPRS="$tmp/myprs" PATH="$tmp/bin:$PATH" \
        FAKE_PR_EXTRA="${extra:-null}" FAKE_PR_STATE="${pr:-OPEN}" FAKE_ACTIVITY="${act-repo: feat-x}" \
        FAKE_SPACES="${spaces-}" "$@"
}
card() { pr=$1 box ./wt-status "$wtp" force | jq -c '[.title, .subtitle, .url, .badge.text, .badge.level]'; }
t "card open"   '["T","#7 · repo","https://github.com/o/r/pull/7","open","dim"]' "$(card OPEN)"
t "card merged" '["T","#7 · repo","https://github.com/o/r/pull/7","merged — wt remove?","ok"]' "$(card MERGED)"
t "card no pr"  '["feat-x","repo","https://github.com/o/r/compare/feat-x?expand=1","no PR yet","dim"]' "$(card NONE)"
# who reviewed: names on the badge, everyone in the tooltip, bots' comments nowhere
rev() { extra=$1 card OPEN >/dev/null; extra=$1 box ./wt-status "$wtp" | jq -r '[.badge.short, .badge.level, .reviews] | join("|")'; }
said() { printf '{"author":{"login":"%s"},"state":"%s"}' "$1" "$2"; }
t "review approved" "✔ ann|ok|✔ ann" "$(rev '{"reviewDecision":"APPROVED","latestReviews":['"$(said ann APPROVED),$(said bot COMMENTED)"']}')"
t "review one of two" "○ bob ✔ ann|warn|✔ ann · ○ bob" \
    "$(rev '{"reviewDecision":"REVIEW_REQUIRED","reviewRequests":[{"login":"bob"}],"latestReviews":['"$(said ann APPROVED)"']}')"
t "review asked again" "○ ann|warn|○ ann" \
    "$(rev '{"reviewDecision":"REVIEW_REQUIRED","reviewRequests":[{"login":"ann"}],"latestReviews":['"$(said ann APPROVED)"']}')"
t "review many" "○ a, b +1|warn|○ a, b, team" "$(rev '{"reviewRequests":[{"login":"a"},{"login":"b"},{"name":"team"}]}')"
t "review changes" "✘ changes · ann|error|✘ ann" "$(rev '{"reviewDecision":"CHANGES_REQUESTED","latestReviews":['"$(said ann CHANGES_REQUESTED)"']}')"
t "review behind failing CI" "✘ CI failing · 1/1|error|✔ ann" \
    "$(rev '{"reviewDecision":"APPROVED","statusCheckRollup":[{"conclusion":"FAILURE"}],"latestReviews":['"$(said ann APPROVED)"']}')"
t "draft has its own level" "draft|info|" "$(rev '{"isDraft":true}')"

# the Meta+Q switcher shows only the activity's description; the second run is a
# cache hit, which knows the PR number from the cached url alone
desc() { card "$1" >/dev/null; rm "$tmp/desc"; pr=$1 box ./wt-status "$wtp" >/dev/null; paste -sd'|' "$tmp/desc"; }
t "switcher has the PR number" "🔧 open|#7 T" "$(desc OPEN)"
t "switcher without a PR" "0" "$(desc NONE | grep -c '#')"
# the panel widget: one command for whatever activity is current
panel() { act=$1 box ./wt-status current | jq -c '[.branch, .number, .badge.text]'; }
t "panel worktree" '["feat-x","#7","open"]' "$(card OPEN >/dev/null; panel "repo: feat-x")"
t "panel plain activity" '["Work",null,null]' "$(panel Work)"
t "list row is PR only" "T|open|PR #7 me" "$(WT_FORCE=1 box ./wt-status "$wtp" plain |
    sed -E $'s/\x1b\\[[0-9;]*m//g' | paste -sd'|')"

opened() { : >"$tmp/log"; box ./wt open "$1" >/dev/null 2>&1; echo "$? $(cat "$tmp/log")"; }
t "open herdr creates" "0 herdr do space.new --name repo: feat-x --folder $wtp" \
    "$(spaces='{"spaces":[{"id":"s1","name":"repo"}]}' opened herdr)"
t "open herdr selects" "0 herdr do space.select --id s2" \
    "$(spaces='{"spaces":[{"id":"s1","name":"repo"},{"id":"s2","name":"repo: feat-x"}]}' opened herdr)"
t "open herdr down"    "1 " "$(opened herdr)"
t "open t3"            "0 t3 app $wtp" "$(opened t3)"
t "open elsewhere"     "1 " "$(act=Work opened t3)"

# one page per --app window: a normal window would take the main window's place
# in Chrome's session restore. herdr is down here, and add must still finish.
: >"$tmp/log"
box ./wt add "$tmp/repo" feat-x >/dev/null 2>&1; rc=$?
for _ in 1 2 3 4 5 6 7 8 9 10; do   # the apps are launched in the background
    [ "$(wc -l <"$tmp/log")" -ge 4 ] && break; sleep 0.2
done
t "add opens" "0
google-chrome --profile-directory=Default --app=https://claude.ai/code/session_01AbC
google-chrome --profile-directory=Default --app=https://github.com/o/r/pull/7
webstorm $wtp
wezterm start --always-new-process --cwd $wtp" "$rc
$(sort "$tmp/log")"

# wt add <pr number>, and the open PRs that have no worktree here. The branch is
# often checked out by another tool already, which git refuses to share.
git -C "$tmp/repo" remote add origin git@github.com:o/repo.git
git -C "$tmp/repo" worktree add -q -b away "$tmp/t3/away"
git -C "$tmp/repo" worktree add -q -b lost "$tmp/t3/lost"; rm -rf "$tmp/t3/lost"
ours="$tmp/.worktrees/repo"
printf '%s\t%s\t%s\t%s\n' 7 o/repo feat-x "has a worktree" 9 o/repo away "in t3" \
    12 o/repo lost "folder gone" 5 o/other x "not cloned" >"$tmp/myprs"
touch "$tmp/t3/away/new-file"
git -C "$tmp/repo" branch free
mkdir -p "$tmp/code" "$tmp/config/wt"
echo "WT_REPOS=$tmp/code" >"$tmp/config/wt/config"
git init -q "$tmp/code/no-origin"
t "list shows homeless prs" "#9 repo away
#12 repo lost" "$(box ./wt list | grep -oE '#(9|12|7|5) +[^ ]+ +[^ ]+' | tr -s ' ')"
add() { (cd "$1" && box "$OLDPWD/wt" add "$2") >/dev/null 2>&1; }
add "$tmp/repo" 9 </dev/null
t "add pr: no answer, no move" "there" "$([ -d "$tmp/t3/away" ] && [ ! -e "$ours/away" ] && echo there)"
echo y | add "$tmp/repo" 9
t "add pr moves with its files" "moved" "$([ ! -e "$tmp/t3/away" ] && [ -f "$ours/away/new-file" ] && echo moved)"
add "$tmp" 12 </dev/null
t "add pr outside a repo, folder gone" "lost" "$(git -C "$ours/lost" branch --show-current 2>/dev/null)"
t "add fork pr refused" "1" "$(add "$tmp/repo" 10; echo $?)"

# wt clean: only a merged PR with nothing left behind goes, wherever the
# worktree lives; a vanished folder loses its entry but never its branch
r="$tmp/code/r"
mkdir -p "$r"
git -C "$r" init -q -b main
git -C "$r" config user.name t; git -C "$r" config user.email t@t
git -C "$r" commit -q --allow-empty -m x
for b in done behind dirty ahead open gone busy; do
    git -C "$r" worktree add -q -b "$b" "$tmp/away/$b"
    git -C "$tmp/away/$b" commit -q --allow-empty -m "$b"   # never on main: a squash merge
    # behind: the PR got one more commit on GitHub that was never fetched here
    case "$b" in
    open | gone) ;;
    behind) echo "$b 1234567890123456789012345678901234567890 $(git -C "$r" rev-parse "$b")" ;;
    *) echo "$b $(git -C "$r" rev-parse "$b")" ;;
    esac
done >"$tmp/merged"
echo "feat-x $(git -C "$tmp/repo" rev-parse feat-x)" >>"$tmp/merged"
touch "$tmp/away/dirty/new-file"
echo .env >>"$r/.git/info/exclude"; touch "$tmp/away/done/.env"
git -C "$tmp/away/ahead" commit -q --allow-empty -m "after the merge"
git -C "$r" worktree add -q --detach "$tmp/away/orphan" main
git -C "$tmp/away/orphan" commit -q --allow-empty -m "on no branch"
rm -rf "$tmp/away/gone" "$tmp/away/orphan"
# an agent is known by its process name; this one waits on a pipe nobody writes
printf '#!/bin/sh\nread -r _ <"$1"\n' >"$tmp/codex"; chmod +x "$tmp/codex"; mkfifo "$tmp/pipe"
(cd "$tmp/away/busy" && exec "$tmp/codex" "$tmp/pipe") & busy=$!
(cd "$tmp/away/behind" && exec tail -f /dev/null) & helper=$!
left() { git -C "$r" worktree list --porcelain | sed -n 's|^worktree .*/away/||p' | sort | paste -sd' '
         git -C "$r" for-each-ref --format='%(refname:short)' refs/heads | paste -sd' '; }
said=$(yes n | box ./wt clean 2>&1)
t "clean asks first" "ahead behind busy dirty done gone open orphan
ahead behind busy dirty done gone main open" "$(left)"
t "clean names ignored files" "1" "$(grep -c '\.env' <<<"$said")"
# done has a .env, busy an agent; behind only an IDE helper, feat-x and gone nothing
t "clean says what is safe" "2 3" "$(grep -c 'CHECK FIRST' <<<"$said") $(grep -c SAFE <<<"$said")"
t "clean lists what goes last" "dirty done" \
    "$(grep -oE 'away/(dirty|done)' <<<"$said" | sed 's|away/||' | paste -sd' ')"
count() { git -C "$r" worktree list; git -C "$tmp/repo" worktree list; }
before=$(count | wc -l)
echo y | box ./wt clean >/dev/null 2>&1
t "clean asks for each" "$((before - 1))" "$(count | wc -l)"
yes | box ./wt clean >/dev/null 2>&1
t "clean keeps unmerged work" "ahead dirty open orphan
ahead dirty gone main open" "$(left)"
t "clean removes wt's own" "gone" "$([ -d "$wtp" ] || echo gone)"
kill "$busy" "$helper"

# wt-cloud's normalize(): the private-API shape, from a real (redacted) response
python3 - <<'PY' || fail=1
import importlib.machinery, importlib.util, sys
spec = importlib.util.spec_from_loader(
    "wt_cloud", importlib.machinery.SourceFileLoader("wt_cloud", "./wt-cloud"))
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)

def sess(worker="idle", status="active", category="review_ready", needs=""):
    return {"id": "cse_01AbC", "status": status, "worker_status": worker,
            "title": "T", "last_event_at": "2026-07-28T18:51:55.514591Z",
            "unread": True,
            "external_metadata": {"post_turn_summary": {
                "status_category": category, "needs_action": needs,
                "status_detail": "D"}},
            "config": {
                "sources": [{"type": "git_repository",
                             "url": "https://github.com/apify/apify-mcp-server"}],
                "outcomes": [{"type": "git_repository", "git_info": {
                    "type": "github", "repo": "apify/apify-mcp-server",
                    "branches": ["claude/foo-ab12"], "ref": None}}]}}

bad = 0
def t(desc, want, got):
    global bad
    print(("ok   " if want == got else "FAIL ") + desc
          + ("" if want == got else ": want %r got %r" % (want, got)))
    bad |= want != got

# the web url reuses the api id's body under a session_ prefix
t("session url", "https://claude.ai/code/session_01AbC", m.normalize(sess())["url"])
t("branch match", [["apify/apify-mcp-server", "claude/foo-ab12"]],
  m.normalize(sess())["heads"])
t("running",   "working",   m.normalize(sess(worker="running"))["state"])
# only a live prompt is an interrupt...
t("requires",  "needs-you", m.normalize(sess(worker="requires_action"))["state"])
# ...an idle session that merely ENDED its turn asking something is your turn:
# nearly every session ends that way, so it must not read as an alarm
t("need_input", "your-turn", m.normalize(sess(category="need_input"))["state"])
t("failed",     "failed",    m.normalize(sess(category="failed"))["state"])
t("done",       "done",      m.normalize(sess())["state"])
t("archived",   "archived",  m.normalize(sess(status="archived", worker="running"))["state"])
t("api id form", "https://claude.ai/code/session_01AbC",
  m.normalize({"id": "cse_01AbC"})["url"])
t("missing config", [], m.normalize({"id": "cse_x"})["heads"])
t("ssh remote",  "apify/apify-mcp-server", m.slug("git@github.com:apify/apify-mcp-server.git"))
t("https remote", "apify/apify-mcp-server", m.slug("https://github.com/apify/apify-mcp-server"))
t("junk remote",  "", m.slug("nonsense"))
sys.exit(1 if bad else 0)
PY

exit $fail
