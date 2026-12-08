#!/usr/bin/env bash
# =============================================================================
#  sanitize
# -----------------------------------------------------------------------------
#  Copyright (c) 2026 Jogesh S Nanda
#  @ RIL and InSpire Lab, Indian Institute of Science (IISc), Bengaluru
#  All rights reserved.
# -----------------------------------------------------------------------------
#  Description:
#    Recursively cleans up file and folder names inside a directory so they
#    can be copied safely across filesystems, USB drives, scp/rsync, network
#    shares and Windows machines without "invalid name" or quoting errors.
#
#  What it does to every name:
#    1. Converts accented/Unicode letters to plain ASCII (é -> e, ü -> u)
#    2. Keeps SINGLE spaces between words ("my file.txt" stays as it is)
#       but fixes bad whitespace:
#         - tabs / newlines            -> a single space
#         - double spaces "a  b"       -> "a b"
#         - leading / trailing spaces  -> removed
#         - space before a dot "a .txt"-> "a.txt"
#       (with -u, every space becomes "_" instead: "my file" -> "my_file")
#    3. Replaces anything that is not A-Z a-z 0-9 . _ - or space with "_"
#    4. Collapses repeated "_" and removes "_" next to a dot or a space
#         "report final!.pdf"  ->  "report final.pdf"
#    5. Strips a leading "-" or "_" (a leading "-" is read as an option by
#       commands like cp, mv, rm)
#    6. Keeps the leading "." of hidden files (.bashrc stays .bashrc)
#    7. Never overwrites: if the new name is taken, adds _1, _2, ...
#
#  Usage:
#    sanitize [OPTIONS] [DIRECTORY]
#
#  Options:
#    -n, --dry-run   List every file/folder that would be renamed (no changes)
#    -a, --analyze   Count how many names need renaming, by type of problem
#                    (no changes). Can be combined with -n.
#    -u, --underscore  Replace ALL spaces with "_" (strict mode, best for
#                    folders used by scripts)
#    -y, --yes       Rename without asking for confirmation
#        --no-color  Plain output without colours (also: NO_COLOR=1)
#    -h, -help, --help   Show help and documentation
#    -v, --version   Show version
#
#  Examples:
#    sanitize -a                 # how many names need fixing?
#    sanitize -n                 # which ones, and what will they become?
#    sanitize                    # rename (asks for confirmation first)
#    sanitize -y ~/data          # rename in ~/data without asking
#    sanitize -u                 # strict: "my file.txt" -> "my_file.txt"
#
#  Changelog:
#    1.2.0  Single spaces are now allowed in names; added -u (strict mode)
#    1.1.0  Added -n, -a, -help, confirmation prompt and formatted output
#    1.0.0  First version
#
#  Notes:
#    - The .git folder (if any) is skipped so repositories are not damaged.
#    - Renaming is permanent. Use -a / -n first to review.
#    - Scripts, code or links that refer to the old names must be updated.
#
#  Requirements: bash 4.4+, find, sed, tr, grep, mv (iconv optional, é -> e)
#
#  Exit codes: 0 = success / nothing to do, 1 = bad usage or a rename
#              failed, 130 = interrupted with Ctrl+C
# =============================================================================

# Treat use of an unset variable as an error (catches typos in variable names).
set -u

VERSION="1.2.0"
SCRIPT_NAME=$(basename -- "$0")

# -----------------------------------------------------------------------------
# Default settings (changed by command-line options)
# -----------------------------------------------------------------------------
LIST=0          # -n : print the list of items that would be renamed
ANALYZE=0       # -a : print statistics about names that need renaming
ASSUME_YES=0    # -y : skip the confirmation question
ALLOW_SPACE=1   # 1 = keep single spaces, 0 = turn every space into "_" (-u)
USE_COLOR=1     # --no-color turns this off
TARGET="."      # directory to process (default: current directory)

# -----------------------------------------------------------------------------
# usage: help and documentation (shown with -h, -help or --help)
# -----------------------------------------------------------------------------
usage() {
    cat <<EOF
${C_BOLD}NAME${C_RESET}
    $SCRIPT_NAME - make file and folder names safe to copy (v$VERSION)

${C_BOLD}SYNOPSIS${C_RESET}
    $SCRIPT_NAME [OPTIONS] [DIRECTORY]

${C_BOLD}DESCRIPTION${C_RESET}
    Checks every file and folder in DIRECTORY (default: the current
    directory) and all of its subfolders, and renames names that can cause
    errors when copying, archiving or moving them to another system.

    Each name is cleaned as follows:
      - accented / Unicode letters become plain ASCII   (café      -> cafe)
      - single spaces between words are KEPT            (my file   stays)
      - double spaces become one                        (a  b      -> a b)
      - tabs / newlines become a space                  (a<TAB>b   -> a b)
      - leading / trailing spaces are removed           ( a.txt    -> a.txt)
      - a space before the extension is removed         (a .txt    -> a.txt)
      - other characters outside A-Z a-z 0-9 . _ - and space become "_",
        then tidied                                     (a&b       -> a_b)
                                                        (report!.pdf -> report.pdf)
      - a leading "-" or "_" is removed                 (-x.sh     -> x.sh)
      - hidden files keep their leading dot             (.bashrc stays)
      - existing files are never overwritten; clashing names get _1, _2 ...

    With -u (strict mode) every space becomes "_" as well (my file -> my_file).

${C_BOLD}OPTIONS${C_RESET}
    -n, --dry-run    List every item that would be renamed, with its new
                     name and the reason. Nothing is changed.
    -a, --analyze    Analyse the tree and report how many names need
                     renaming, split by type of problem. Nothing is changed.
                     Combine with -n to get both the report and the list.
    -u, --underscore Strict mode: replace every space with "_". Use this for
                     folders processed by shell scripts, where spaces need
                     quoting. Can be combined with -a / -n.
    -y, --yes        Rename without asking for confirmation.
        --no-color   Disable coloured output (or set NO_COLOR=1).
    -h, -help, --help
                     Show this help and exit.
    -v, --version    Show the version and exit.

${C_BOLD}EXAMPLES${C_RESET}
    $SCRIPT_NAME -a            How many names need fixing here?
    $SCRIPT_NAME -n            Which ones, and what will they become?
    $SCRIPT_NAME -a -n ~/data  Both, for another folder
    $SCRIPT_NAME               Rename here (asks before changing anything)
    $SCRIPT_NAME -y ~/data     Rename in ~/data without asking
    $SCRIPT_NAME -u -n         Preview strict mode (spaces -> "_")

${C_BOLD}NOTES${C_RESET}
    - The .git folder is skipped so repositories are not damaged.
    - Renaming is permanent. Review with -a / -n first.
    - Scripts, code or links that use the old names must be updated.

${C_BOLD}EXIT STATUS${C_RESET}
    0    success, or nothing to do
    1    invalid usage, or at least one rename failed
    130  interrupted with Ctrl+C

${C_BOLD}AUTHOR${C_RESET}
    Copyright (c) 2026 Jogesh S Nanda @ RIL and InSpire Lab, IISc.
    All rights reserved.
EOF
}

# -----------------------------------------------------------------------------
# Parse command-line arguments
# -----------------------------------------------------------------------------
SHOW_HELP=0
while [[ $# -gt 0 ]]; do
    case "$1" in
        -n|--dry-run|--list)    LIST=1 ;;
        -a|--analyze|--analyse) ANALYZE=1 ;;
        -an|-na)                LIST=1; ANALYZE=1 ;;   # combined short flags
        -u|--underscore|--strict) ALLOW_SPACE=0 ;;
        -y|--yes)               ASSUME_YES=1 ;;
        --no-color|--no-colour) USE_COLOR=0 ;;
        -h|-help|--help)        SHOW_HELP=1 ;;
        -v|--version)           echo "$SCRIPT_NAME $VERSION"; exit 0 ;;
        --)                     shift; [[ $# -gt 0 ]] && TARGET="$1"; break ;;
        -*)
            echo "$SCRIPT_NAME: unknown option '$1'" >&2
            echo "Try '$SCRIPT_NAME -help' for more information." >&2
            exit 1 ;;
        *)                      TARGET="$1" ;;
    esac
    shift
done

# -----------------------------------------------------------------------------
# Colours: only when writing to a terminal, and not disabled by the user.
# Piping the output to a file therefore gives clean text with no escape codes.
# -----------------------------------------------------------------------------
if (( USE_COLOR )) && [[ -t 1 && -z "${NO_COLOR:-}" ]]; then
    C_RESET=$'\e[0m'; C_BOLD=$'\e[1m'; C_DIM=$'\e[2m'
    C_RED=$'\e[31m'; C_GREEN=$'\e[32m'; C_YELLOW=$'\e[33m'
    C_BLUE=$'\e[34m'; C_CYAN=$'\e[36m'
else
    C_RESET=""; C_BOLD=""; C_DIM=""
    C_RED=""; C_GREEN=""; C_YELLOW=""; C_BLUE=""; C_CYAN=""
fi

if (( SHOW_HELP )); then
    usage
    exit 0
fi

# -----------------------------------------------------------------------------
# Output helpers - every message has a consistent, labelled format
# -----------------------------------------------------------------------------
RULE_HEAVY="================================================================"
RULE_LIGHT="----------------------------------------------------------------"

info()    { printf '%s[INFO]%s  %s\n'  "$C_BLUE"   "$C_RESET" "$*"; }
success() { printf '%s[ OK ]%s  %s\n'  "$C_GREEN"  "$C_RESET" "$*"; }
warn()    { printf '%s[WARN]%s  %s\n'  "$C_YELLOW" "$C_RESET" "$*" >&2; }
error()   { printf '%s[ERROR]%s %s\n'  "$C_RED"    "$C_RESET" "$*" >&2; }

# section TITLE : bold heading with an underline
section() {
    printf '\n%s%s%s\n' "$C_BOLD" "$1" "$C_RESET"
    printf '%s%s%s\n' "$C_DIM" "$RULE_LIGHT" "$C_RESET"
}

# kv LABEL VALUE [EXTRA] : aligned "label : value" line for reports
kv() {
    printf '  %-24s : %s%s%s %s\n' "$1" "$C_BOLD" "$2" "$C_RESET" "${3:-}"
}

# visible TEXT : show tabs/newlines inside names as \t and \n so a strange
# file name cannot break the layout of the terminal output
visible() {
    local s="${1//$'\n'/\\n}"
    printf '%s' "${s//$'\t'/\\t}"
}

# progress CURRENT TOTAL LABEL : one-line progress counter, terminal only.
# Written to stderr and overwritten in place with "\r".
SHOW_PROGRESS=0
[[ -t 2 ]] && SHOW_PROGRESS=1
progress() {
    (( SHOW_PROGRESS )) || return 0
    local pct=$(( $2 > 0 ? $1 * 100 / $2 : 100 ))
    printf '\r%s[....]%s  %s %d/%d (%d%%)' "$C_CYAN" "$C_RESET" "$3" "$1" "$2" "$pct" >&2
}
progress_done() {
    (( SHOW_PROGRESS )) && printf '\r\e[K' >&2
    return 0
}

# A clean message if the user presses Ctrl+C part-way through.
trap 'progress_done; echo; error "Interrupted by user. Items already renamed keep their new names."; exit 130' INT

# -----------------------------------------------------------------------------
# Validate the target directory
# -----------------------------------------------------------------------------
if [[ ! -d "$TARGET" ]]; then
    error "'$TARGET' is not a directory."
    echo "Try '$SCRIPT_NAME -help' for more information." >&2
    exit 1
fi
TARGET_ABS=$(cd -- "$TARGET" && pwd)

# Check once whether iconv exists. It is used to turn accented letters into
# plain ASCII; without it those characters simply become "_".
HAVE_ICONV=0
command -v iconv >/dev/null 2>&1 && HAVE_ICONV=1

# Names made only of these characters (plus . _ - and, by default, a space)
# are already safe. The letters are spelled out on purpose: ranges like A-Z
# can also match accented letters in some locales.
SAFE_CHARS='ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789'
if (( ALLOW_SPACE )); then
    CLEAN_RE="^\.?[${SAFE_CHARS}][${SAFE_CHARS} ._-]*\$"
else
    CLEAN_RE="^\.?[${SAFE_CHARS}][${SAFE_CHARS}._-]*\$"
fi

# -----------------------------------------------------------------------------
# is_clean NAME
#   Fast check (no external commands) for names that need no change, so large
#   trees are processed quickly. Returns 0 (true) if NAME is already clean.
# -----------------------------------------------------------------------------
is_clean() {
    local n="$1"
    [[ "$n" =~ $CLEAN_RE ]] || return 1        # unsafe characters / start
    [[ "$n" == *__* ]]      && return 1        # repeated underscores
    [[ "$n" == *_.* || "$n" == *._* ]] && return 1   # "_" next to a dot
    [[ "$n" == *_ || "$n" == *- ]]     && return 1   # trailing "_" or "-"
    if (( ALLOW_SPACE )); then
        [[ "$n" == *"  "* ]]              && return 1  # double space
        [[ "$n" == *" " ]]                && return 1  # trailing space
        [[ "$n" == *" ."* ]]              && return 1  # space before a dot
        [[ "$n" == *" _"* || "$n" == *"_ "* ]] && return 1  # "_" next to a space
    fi
    return 0
}

# -----------------------------------------------------------------------------
# sanitize NAME
#   Takes a single file/folder name (no path) and prints the cleaned version.
#   Example: "My Report (final)!.pdf"  ->  "My_Report_final.pdf"
# -----------------------------------------------------------------------------
sanitize() {
    local name="$1"     # the name being cleaned
    local prefix=""     # holds "." for hidden files so it is not stripped
    local ascii         # temporary result of the iconv conversion

    # Step 1: hidden files (".bashrc") - set the leading dot aside so the
    #         cleanup below does not remove it; it is added back at the end.
    if [[ "$name" == .* ]]; then
        prefix="."
        name="${name#.}"
    fi

    # Step 2: transliterate Unicode to ASCII (café -> cafe).
    #         C.UTF-8 is used because iconv needs a UTF-8 locale to
    #         transliterate. Characters with no ASCII form become "?", which
    #         the next step turns into "_". If iconv fails (e.g. the name is
    #         not valid UTF-8), the name is kept and cleaned byte by byte.
    if (( HAVE_ICONV )); then
        if ascii=$(printf '%s' "$name" | LC_ALL=C.UTF-8 iconv -f UTF-8 -t ASCII//TRANSLIT 2>/dev/null); then
            name="$ascii"
        fi
    fi

    # Step 3: character cleanup. LC_ALL=C makes tr/sed work byte by byte, so
    #         even odd or broken bytes in a name are handled safely.
    if (( ALLOW_SPACE )); then
        # Default mode - single spaces are kept.
        #   tr  : tabs, newlines and other whitespace     -> " "
        #   sed : 1) any char outside A-Z a-z 0-9 . _ - space -> "_"
        #         2) runs of underscores "___"            -> "_"
        #         3) "_" touching a space ("a _b", "a_ b") -> " "
        #         4) runs of spaces "a   b"               -> "a b"
        #         5) "_" or spaces before/after a dot     -> "."
        #            ("a .txt" -> "a.txt", "final_.pdf" -> "final.pdf")
        #         6) leading "-", "_" or space            -> removed
        #         7) trailing "-", "_" or space           -> removed
        name=$(printf '%s' "$name" | LC_ALL=C tr '\t\n\r\v\f' '     ' | LC_ALL=C sed \
            -e 's/[^A-Za-z0-9._ -]/_/g' \
            -e 's/__*/_/g' \
            -e 's/ _/ /g; s/_ / /g' \
            -e 's/  */ /g' \
            -e 's/[_ ]*\.[_]*/./g' \
            -e 's/^[-_ ]*//' \
            -e 's/[-_ ]*$//')
    else
        # Strict mode (-u) - no spaces at all.
        #   tr  : every whitespace character (space, tab, newline) -> "_"
        #   sed : 1) any character outside A-Z a-z 0-9 . _ -  -> "_"
        #         2) runs of underscores "___"                -> "_"
        #         3) underscores around a dot "_._"           -> "."
        #         4) leading "-" or "_"                       -> removed
        #         5) trailing "-" or "_"                      -> removed
        name=$(printf '%s' "$name" | LC_ALL=C tr '[:space:]' '_' | LC_ALL=C sed \
            -e 's/[^A-Za-z0-9._-]/_/g' \
            -e 's/__*/_/g' \
            -e 's/_*\._*/./g' \
            -e 's/^[-_]*//' \
            -e 's/[_-]*$//')
    fi

    # Step 4: safety nets for names that were cleaned away completely.
    #   - Nothing left (e.g. "!!!")                 -> "unnamed"
    #   - Only an extension left ("日本語.txt" -> ".txt") would become a
    #     hidden file by accident                   -> "unnamed.txt"
    [[ -z "$name" || "$name" == "." ]] && name="unnamed"
    [[ -z "$prefix" && "$name" == .* ]] && name="unnamed${name}"

    # Put the hidden-file dot back (if there was one) and return the result.
    printf '%s%s' "$prefix" "$name"
}

# -----------------------------------------------------------------------------
# classify NAME
#   Works out WHY a name needs renaming. Updates the issue counters and sets
#   REASON to a short comma-separated description, e.g. "spaces,special".
# -----------------------------------------------------------------------------
c_space=0; c_special=0; c_unicode=0; c_dash=0; c_other=0; c_conflict=0
REASON=""
classify() {
    local n="$1" rest
    local -a r=()

    # Whitespace problems.
    #   Default mode: only BAD whitespace counts - tabs/newlines, double
    #                 spaces, leading/trailing spaces, a space before a dot.
    #   Strict (-u) : any whitespace at all.
    if (( ALLOW_SPACE )); then
        if [[ "$n" == *[$'\t\n\r\v\f']* || "$n" == *"  "* || "$n" == " "* \
              || "$n" == *" " || "$n" == *" ."* ]]; then
            r+=("whitespace"); ((c_space++))
        fi
    elif [[ "$n" == *[[:space:]]* ]]; then
        r+=("spaces"); ((c_space++))
    fi

    # Any byte >= 0x80 means non-ASCII (accents, other scripts, emoji ...)
    if printf '%s' "$n" | LC_ALL=C grep -q $'[\x80-\xff]'; then
        r+=("non-ascii"); ((c_unicode++))
    fi

    # Remove non-ASCII bytes and whitespace; anything left outside the safe
    # set is a special character such as & ( ) [ ] ' " # ! ? : *
    rest=$(printf '%s' "$n" | LC_ALL=C tr -d '\200-\377[:space:]')
    if [[ "$rest" =~ [^${SAFE_CHARS}._-] ]]; then
        r+=("special"); ((c_special++))
    fi

    # A leading dash makes commands treat the name as an option
    if [[ "$n" == -* ]]; then
        r+=("leading-dash"); ((c_dash++))
    fi

    # None of the above: only tidy-ups (double "_", trailing "_", "_." ...)
    if (( ${#r[@]} == 0 )); then
        r+=("tidy-up"); ((c_other++))
    fi

    REASON=$(IFS=,; printf '%s' "${r[*]}")
}

# -----------------------------------------------------------------------------
# unique_name DIR NAME
#   If NAME is already used in DIR - on disk, or by another planned rename -
#   finds a free name by adding _1, _2, ... before the extension.
#   Example: "photo.jpg" taken  ->  "photo_1.jpg"
# -----------------------------------------------------------------------------
declare -A PLANNED=()     # "dir/newname" -> 1, for every planned rename

unique_name() {
    local dir="$1" new="$2"
    local stem ext candidate
    local i=1

    candidate="$new"

    # Split "name.ext" into stem ("name") and extension (".ext").
    # Hidden files and names without a dot get no extension.
    if [[ "$new" == *.* && "$new" != .* ]]; then
        stem="${new%.*}"
        ext=".${new##*.}"
    else
        stem="$new"
        ext=""
    fi

    # Keep counting up until a name that is free is found.
    while [[ -e "$dir/$candidate" || -n "${PLANNED[$dir/$candidate]+x}" ]]; do
        candidate="${stem}_${i}${ext}"
        ((i++))
    done

    printf '%s' "$candidate"
}

# =============================================================================
#  START
# =============================================================================
START_TIME=$(date '+%Y-%m-%d %H:%M:%S')
SECONDS=0   # bash built-in timer, used for the elapsed time at the end

# Describe the mode in plain words for the banner.
if (( ANALYZE && LIST )); then
    MODE_TEXT="Analyze + list (read-only, nothing will be renamed)"
elif (( ANALYZE )); then
    MODE_TEXT="Analyze (read-only, nothing will be renamed)"
elif (( LIST )); then
    MODE_TEXT="Dry run / list (read-only, nothing will be renamed)"
else
    MODE_TEXT="Rename"
fi
READ_ONLY=$(( ANALYZE || LIST ))

# ----- Banner ----------------------------------------------------------------
printf '%s%s%s\n' "$C_CYAN" "$RULE_HEAVY" "$C_RESET"
printf '  %s%s v%s%s  -  make file names safe to copy\n' "$C_BOLD" "$SCRIPT_NAME" "$VERSION" "$C_RESET"
printf '  %s(c) 2026 Jogesh S Nanda @ RIL and InSpire Lab, IISc%s\n' "$C_DIM" "$C_RESET"
printf '%s%s%s\n' "$C_CYAN" "$RULE_HEAVY" "$C_RESET"
kv "Mode"    "$MODE_TEXT"
kv "Target"  "$TARGET_ABS"
if (( ALLOW_SPACE )); then
    kv "Spaces" "single spaces kept" "${C_DIM}(use -u to replace them with _)${C_RESET}"
else
    kv "Spaces" "replaced with _" "${C_DIM}(strict mode, -u)${C_RESET}"
fi
kv "Started" "$START_TIME"
(( HAVE_ICONV )) || warn "iconv not found: accented letters will become '_' instead of plain letters."

# =============================================================================
#  PHASE 1 - Scan: collect every file and folder in the tree
# =============================================================================
section "Step 1/3  Scanning"
info "Collecting files and folders (the .git folder is skipped) ..."

# find options:
#   -mindepth 1    : skip the target directory itself, only its contents
#   -depth         : list a folder's contents BEFORE the folder itself, so
#                    renaming a parent folder never breaks its children's paths
#   -not -path/-name '.git' : leave git repositories untouched
#   -print0        : separate names with a NUL byte, the only character that
#                    can never appear in a file name (handles spaces/newlines)
# mapfile -d '' reads those NUL-separated paths into the ITEMS array.
mapfile -d '' -t ITEMS < <(find "$TARGET" -mindepth 1 -depth \
    -not -path '*/.git/*' -not -name '.git' -print0 2>/dev/null)

TOTAL=${#ITEMS[@]}
if (( TOTAL == 0 )); then
    success "The directory is empty. Nothing to do."
    exit 0
fi
info "Found $TOTAL item(s)."

# =============================================================================
#  PHASE 2 - Plan: work out the new name for every item that needs one.
#  Nothing is changed on disk here, so -n and -a are completely safe.
# =============================================================================
section "Step 2/3  Checking names"

n_files=0; n_dirs=0          # totals scanned
need_files=0; need_dirs=0    # how many of each need renaming
declare -a SRC=() DST=() WHY=() ISDIR=()

for (( i = 0; i < TOTAL; i++ )); do
    path="${ITEMS[$i]}"
    # Update the progress line every 25 items (and on the last one)
    (( i % 25 == 0 || i == TOTAL - 1 )) && progress $((i + 1)) "$TOTAL" "Checking"

    is_dir=0
    if [[ -d "$path" && ! -L "$path" ]]; then
        is_dir=1; ((n_dirs++))
    else
        ((n_files++))
    fi

    dir="${path%/*}"              # folder that contains the item
    old="${path##*/}"             # current name of the item

    # Fast path: already clean, nothing to do
    is_clean "$old" && continue

    new=$(sanitize "$old")
    [[ "$old" == "$new" ]] && continue

    classify "$old"

    # If the new name is taken by a DIFFERENT file, or by another planned
    # rename in the same folder, pick a unique name.
    # (-ef checks if both paths are the same file; this allows a case-only
    #  rename on case-insensitive filesystems instead of adding "_1".)
    if [[ ( -e "$dir/$new" && ! "$dir/$new" -ef "$path" ) || -n "${PLANNED[$dir/$new]+x}" ]]; then
        new=$(unique_name "$dir" "$new")
        REASON+=",name-conflict"
        ((c_conflict++))
    fi
    PLANNED["$dir/$new"]=1

    SRC+=("$path"); DST+=("$new"); WHY+=("$REASON"); ISDIR+=("$is_dir")
    if (( is_dir )); then ((need_dirs++)); else ((need_files++)); fi
done
progress_done

NEED=${#SRC[@]}
CLEAN=$(( TOTAL - NEED ))
info "Checked $TOTAL item(s): $NEED need renaming, $CLEAN already clean."

# ----- -a : analysis report ---------------------------------------------------
if (( ANALYZE )); then
    section "Analysis report"
    kv "Items scanned"       "$TOTAL" "($n_files files, $n_dirs folders)"
    kv "Already clean"       "$CLEAN"
    pct=$(awk -v a="$NEED" -v b="$TOTAL" 'BEGIN{printf "%.1f", (b ? a*100/b : 0)}')
    kv "Need renaming"       "$NEED" "(${pct}% - $need_files files, $need_dirs folders)"
    if (( NEED > 0 )); then
        printf '\n  %sProblems found%s %s(one name can have several)%s\n' \
            "$C_BOLD" "$C_RESET" "$C_DIM" "$C_RESET"
        if (( ALLOW_SPACE )); then
            kv "  Bad whitespace"    "$c_space"    "${C_DIM}tabs, double/leading/trailing spaces${C_RESET}"
        else
            kv "  Spaces / whitespace" "$c_space"
        fi
        kv "  Special characters"    "$c_special"  "${C_DIM}& ( ) [ ] ' # ! ? ...${C_RESET}"
        kv "  Non-ASCII characters"  "$c_unicode"  "${C_DIM}é ü 日本 emoji ...${C_RESET}"
        kv "  Leading dash '-'"      "$c_dash"
        kv "  Tidy-up only"          "$c_other"    "${C_DIM}double/trailing '_' etc.${C_RESET}"
        kv "  Name conflicts"        "$c_conflict" "${C_DIM}will get a _1, _2 suffix${C_RESET}"
    fi
fi

# ----- -n : list of planned renames -------------------------------------------
if (( LIST )) && (( NEED > 0 )); then
    section "Items to be renamed ($NEED)"
    width=${#NEED}
    for (( j = 0; j < NEED; j++ )); do
        slash=""; (( ISDIR[j] )) && slash="/"
        # Old path on one line, the new name and the reason underneath
        printf '  %s[%*d]%s %s%s\n' "$C_DIM" "$width" $((j + 1)) "$C_RESET" "$(visible "${SRC[$j]}")" "$slash"
        printf '  %*s  %s->%s %s%s%s%s  %s(%s)%s\n' "$width" "" \
            "$C_GREEN" "$C_RESET" "$C_BOLD" "${DST[$j]}" "$slash" "$C_RESET" \
            "$C_DIM" "${WHY[$j]}" "$C_RESET"
    done
fi

# ----- Read-only modes stop here ---------------------------------------------
if (( READ_ONLY )); then
    section "Summary"
    if (( NEED == 0 )); then
        success "All $TOTAL names are already clean. Nothing needs renaming."
    else
        info "$NEED of $TOTAL item(s) would be renamed. No changes were made."
        (( LIST )) || info "Run '$SCRIPT_NAME -n' to see the list."
        info "Run '$SCRIPT_NAME' without -n/-a to apply the changes."
    fi
    kv "Elapsed" "${SECONDS}s"
    exit 0
fi

# =============================================================================
#  PHASE 3 - Rename
# =============================================================================
section "Step 3/3  Renaming"

if (( NEED == 0 )); then
    success "All $TOTAL names are already clean. Nothing to do."
    kv "Elapsed" "${SECONDS}s"
    exit 0
fi

info "$NEED item(s) will be renamed ($need_files files, $need_dirs folders)."

# Ask before changing anything, unless -y was given or no one is at the
# keyboard (e.g. the script is run from another script or cron).
if (( ! ASSUME_YES )) && [[ -t 0 ]]; then
    printf '%s[ ?? ]%s  Rename %s%d%s item(s) in %s? [y/N] ' \
        "$C_YELLOW" "$C_RESET" "$C_BOLD" "$NEED" "$C_RESET" "$TARGET_ABS"
    read -r answer
    if [[ ! "$answer" =~ ^[Yy]([Ee][Ss])?$ ]]; then
        info "Aborted by user. No changes were made."
        exit 0
    fi
fi

renamed=0   # successful renames
failed=0    # renames that failed (e.g. permission denied)
width=${#NEED}

for (( j = 0; j < NEED; j++ )); do
    src="${SRC[$j]}"
    dir="${src%/*}"
    new="${DST[$j]}"

    # Re-check on disk: a file with the new name may have appeared since
    # the plan was made. Never overwrite - pick another free name instead.
    if [[ -e "$dir/$new" && ! "$dir/$new" -ef "$src" ]]; then
        unset 'PLANNED[$dir/$new]'
        new=$(unique_name "$dir" "$new")
    fi

    # "--" stops mv from reading a name that starts with "-" as an option.
    if mv -- "$src" "$dir/$new" 2>/dev/null; then
        printf '  %s[%*d/%d]%s %sOK  %s  %s  %s->%s  %s\n' \
            "$C_DIM" "$width" $((j + 1)) "$NEED" "$C_RESET" \
            "$C_GREEN" "$C_RESET" "$(visible "$src")" "$C_GREEN" "$C_RESET" "$new"
        ((renamed++))
    else
        printf '  %s[%*d/%d]%s %sFAIL%s  %s  %s(permission denied or file busy)%s\n' \
            "$C_DIM" "$width" $((j + 1)) "$NEED" "$C_RESET" \
            "$C_RED" "$C_RESET" "$(visible "$src")" "$C_DIM" "$C_RESET" >&2
        ((failed++))
    fi
done

# =============================================================================
#  Summary
# =============================================================================
section "Summary"
kv "Items scanned" "$TOTAL"
kv "Renamed"       "$renamed"
kv "Failed"        "$failed"
kv "Unchanged"     "$CLEAN"
kv "Elapsed"       "${SECONDS}s"
echo

if (( failed > 0 )); then
    error "$failed item(s) could not be renamed. Check permissions and try again."
    exit 1
fi
success "Done. All names in $TARGET_ABS are now safe to copy."
exit 0
