# CachyOS's fish setup (only there; on plain Arch it is skipped)
if test -f /usr/share/cachyos-fish-config/cachyos-config.fish
    source /usr/share/cachyos-fish-config/cachyos-config.fish
end

function fish_greeting
end

# Disable Tab completion
function fish_user_key_bindings
    bind \t accept-autosuggestion
end

# overwrite greeting
# potentially disabling fastfetch
#function fish_greeting
#    # smth smth
#end

# FZF config

# Add fzf to PATH if installed in ~/.fzf
fish_add_path "$HOME/.fzf/bin"

if status is-interactive; and type -q fzf
    # FZF default options and theme
    set -gx FZF_DEFAULT_OPTS "
    --color=fg:#e6e6e6,fg+:#ffffff,bg:-1,bg+:-1
    --color=hl:#5b5b5b:bold:underline,hl+:#c3c3c3:bold:underline
    --color=prompt:#e6e6e6,pointer:#ffffff,marker:#5b5b5b
    --color=info:#636363,spinner:#5b5b5b,header:#5b5b5b
    --color=label:#ffffff,query:#c3c3c3,gutter:-1
    --prompt='❯ '
    --pointer='❯'
    --marker='✓'
    --gutter=' '
    --color=border:#c3c3c3
    --border=rounded
    --no-separator
    --no-scrollbar"

    # Key bindings and completions (Ctrl+T, Ctrl+R, Alt+C)
    fzf --fish | source

    # Ctrl+F file search (fish 4.0+ syntax; use \cf on older fish)
    bind ctrl-f fzf-file-widget
end

set -g CDPATH . ~

if status is-interactive
    # Look in the current folder first, then in home
    set -g CDPATH . ~

    # Keep fish's own cd under another name
    functions -q __cd_original; or functions --copy cd __cd_original

    # Find a folder under $argv[1] matching path $argv[2], ignoring case
    function __cd_nocase
        set -l cur $argv[1]
        for part in (string split -n / -- $argv[2])
            if test -d "$cur/$part"
                set cur "$cur/$part"
                continue
            end
            set -l found
            for dir in $cur/*/ $cur/.*/
                set -l name (path basename -- $dir)
                if test (string lower -- $name) = (string lower -- $part)
                    set found "$cur/$name"
                    break
                end
            end
            test -n "$found"; or return 1
            set cur $found
        end
        echo $cur
    end

    function cd --description 'cd that ignores capital letters'
        # Plain cd, cd -, and exact paths behave as normal
        if test (count $argv) -ne 1; or test -z "$argv[1]"; or test "$argv[1]" = -
            __cd_original $argv
            return
        end
        set -l bases $CDPATH
        if string match -q '/*' -- $argv[1]
            set bases /
        else if string match -qr '^\.\.?(/|$)' -- $argv[1]
            set bases .
        end
        for base in $bases
            if test -d "$base/$argv[1]"
                __cd_original $argv
                return
            end
        end
        for base in $bases
            set -l target (__cd_nocase $base $argv[1])
            and __cd_original $target
            and return
        end
        __cd_original $argv
    end
end

function files --description 'Open a folder in the file explorer'
    set -l dir .
    test (count $argv) -gt 0; and set dir $argv[1]
    if not test -d "$dir"
        echo "files: no such folder: $dir" >&2
        return 1
    end
    set dir (path resolve -- $dir)

    if test (uname) = Darwin
        open $dir
    else if type -q wslpath; and type -q explorer.exe
        explorer.exe (wslpath -w $dir)
        return 0 # explorer.exe reports an error even when it works
    else if type -q xdg-open
        xdg-open $dir >/dev/null 2>&1 &
        disown $last_pid 2>/dev/null
        return 0
    else
        echo "files: xdg-open not found, install xdg-utils" >&2
        return 1
    end
end

function Files --wraps files --description 'Same as files'
    files $argv
end
