#!/bin/bash

set -e

print_help() {
    cat <<EOF
Usage:
  bash bash/setup.sh                  # install bash env + prompt + vim
  bash bash/setup.sh env              # install Bash env block only
  bash bash/setup.sh path             # alias for env
  bash bash/setup.sh prompt           # install Bash prompt config only
  bash bash/setup.sh vim              # install vim config only
  bash bash/setup.sh uninstall-env    # remove the env block
  bash bash/setup.sh uninstall-path   # alias for uninstall-env
  bash bash/setup.sh uninstall-prompt
  bash bash/setup.sh env prompt vim   # run multiple modes in order
  bash bash/setup.sh [--help|-h]

Description:
  Installs managed Bash environment, prompt, and Vim configuration.

Env behavior:
  Adds a managed block to ~/.bashrc that prepends ~/.local/bin when it is
  not already present in PATH, sets EDITOR and VISUAL to vim, and sets
  LS_COLORS.

Prompt behavior:
  Adds a managed block to ~/.bashrc with a green powerline-style prompt:
  background-colored segments for user@host, full \$PWD, and the git
  branch (with dirty/untracked markers) joined by right-triangle
  separators, a wine-red `✘ <code>` segment at the end after a failed command, a
  right-aligned Asia/Taipei timestamp, and the command on a new line.
  The separator needs a powerline/Nerd font; set __GP_SEP to a plain
  character such as '▶' in ~/.bashrc if it renders as a box.
EOF
}

BASH_ENV_BLOCK_START="# >>> shell-env bash-env >>>"
BASH_ENV_BLOCK_END="# <<< shell-env bash-env <<<"
LEGACY_BASH_ENV_BLOCK_START="# >>> bash-env-setup bash-env >>>"
LEGACY_BASH_ENV_BLOCK_END="# <<< bash-env-setup bash-env <<<"
LEGACY_PATH_BLOCK_START="# >>> bash-env-setup path >>>"
LEGACY_PATH_BLOCK_END="# <<< bash-env-setup path <<<"
PROMPT_BLOCK_START="# >>> shell-env bash-prompt >>>"
PROMPT_BLOCK_END="# <<< shell-env bash-prompt <<<"
LEGACY_PROMPT_BLOCK_START="# >>> bash-env-setup prompt >>>"
LEGACY_PROMPT_BLOCK_END="# <<< bash-env-setup prompt <<<"

remove_env_block() {
    local config_file="$1"

    [[ -f "${config_file}" ]] || return 0
    sed -i "/${BASH_ENV_BLOCK_START}/,/${BASH_ENV_BLOCK_END}/d" "${config_file}"
    sed -i "/${LEGACY_BASH_ENV_BLOCK_START}/,/${LEGACY_BASH_ENV_BLOCK_END}/d" "${config_file}"
    sed -i "/${LEGACY_PATH_BLOCK_START}/,/${LEGACY_PATH_BLOCK_END}/d" "${config_file}"
}

write_env_block() {
    local config_file="$1"

    {
        echo "${BASH_ENV_BLOCK_START}"
        cat <<'EOF'
case ":${PATH}:" in
    *":${HOME}/.local/bin:"*) ;;
    *)
        export PATH="${HOME}/.local/bin${PATH:+:${PATH}}"
        ;;
esac

        export EDITOR="vim"
        export VISUAL="vim"

        export LESSCHARSET="utf-8"

        if [ -x /usr/bin/dircolors ]; then
            eval "$(dircolors -b)"
        fi

case ":${LS_COLORS:-}:" in
    *":di=38;5;75:ln=38;5;222:"*) ;;
    *)
        export LS_COLORS="${LS_COLORS:+${LS_COLORS}:}di=38;5;75:ln=38;5;222"
        ;;
esac
EOF
        echo "${BASH_ENV_BLOCK_END}"
    } >>"${config_file}"
}

remove_prompt_block() {
    local config_file="$1"

    [[ -f "${config_file}" ]] || return 0
    sed -i "/${PROMPT_BLOCK_START}/,/${PROMPT_BLOCK_END}/d" "${config_file}"
    sed -i "/${LEGACY_PROMPT_BLOCK_START}/,/${LEGACY_PROMPT_BLOCK_END}/d" "${config_file}"
}

remove_legacy_prompt_config() {
    local config_file="$1"
    local prompt_file="$2"

    [[ -f "${config_file}" ]] || return 0
    sed -i "\|source \"${prompt_file}\"|d" "${config_file}"
    sed -i '/^# set PS1$/d' "${config_file}"
    sed -i '/^GIT_PS1_SHOWDIRTYSTATE=/d' "${config_file}"
    sed -i '/^export GIT_PS1_SHOWDIRTYSTATE=/d' "${config_file}"
    sed -i '/^GIT_PS1_SHOWUNTRACKEDFILES=/d' "${config_file}"
    sed -i '/^export GIT_PS1_SHOWUNTRACKEDFILES=/d' "${config_file}"
    sed -i '/^PS1=.*__git_ps1/d' "${config_file}"
    sed -i '/^export PS1=.*__git_ps1/d' "${config_file}"
    sed -i '/^PROMPT_COMMAND=bash_env_setup_prompt_command$/d' "${config_file}"
    sed -i '/^PROMPT_COMMAND=shell_env_prompt_command$/d' "${config_file}"
}

write_prompt_block() {
    local config_file="$1"
    local prompt_file="$2"
    local host_token="$3"

    {
        echo "${PROMPT_BLOCK_START}"
        printf 'if [ -f %q ]; then\n' "${prompt_file}"
        printf '    source %q\n' "${prompt_file}"
        cat <<EOF
    export GIT_PS1_SHOWDIRTYSTATE=1
    export GIT_PS1_SHOWUNTRACKEDFILES=1
    export GIT_PS1_SHOWCOLORHINTS=1

    __GP_SEP=\$''
    __gp_seg() {  # usage: __gp_seg BG_RGB FG_RGB TEXT   (RGB as "r;g;b")
        if [ -n "\$__gp_prev" ]; then
            __gp_out+="\\[\\e[38;2;\${__gp_prev};48;2;\$1m\\]\${__GP_SEP}"
        fi
        __gp_out+="\\[\\e[38;2;\$2;48;2;\$1m\\] \$3 "
        __gp_prev=\$1
    }
    shell_env_prompt_command() {
        local last_status=\$?
        local title="" chroot="" branch
        case "\$TERM" in xterm*|rxvt*) title='\\[\\e]0;\\w\\a\\]' ;; esac
        [ -n "\${debian_chroot:-}" ] && chroot="(\${debian_chroot}) "

        # Plain-text branch (+ dirty markers); color hints off so they don't fight the background.
        local GIT_PS1_SHOWCOLORHINTS=
        __git_ps1 "" "" "%s"
        branch=\$PS1

        __gp_out="" __gp_prev=""
        __gp_seg "118;185;0"   "10;20;0"     "\${chroot}\\u@${host_token}"   # NVIDIA green #76B900
        __gp_seg "58;92;0"     "224;255;160" "\\w"               # deep NVIDIA green
        [ -n "\$branch" ] && __gp_seg "184;228;96"  "20;32;0"    "\$branch"   # light NVIDIA green tint
        [ "\$last_status" -ne 0 ] && __gp_seg "168;50;62" "255;230;230" "✘ \${last_status}"   # failed: wine red, last segment
        __gp_out+="\\[\\e[0m\\]\\[\\e[38;2;\${__gp_prev}m\\]\${__GP_SEP}\\[\\e[0m\\]"

        # Clock is pinned to Asia/Taipei (UTC+08:00), independent of the system timezone.
        local now; now=\$(TZ=Asia/Taipei date +%T)
        local clock='\\[\\e[s\\]\\[\\e[999C\\]\\[\\e[8D\\]\\[\\e[38;2;118;160;40m\\]'"\$now"'\\[\\e[0m\\]\\[\\e[u\\]'
        local mark='\\[\\e[1;38;2;118;185;0m\\]❯'
        [ "\$last_status" -ne 0 ] && mark='\\[\\e[1;38;2;255;85;85m\\]❯'

        PS1="\${title}\${__gp_out}\${clock}\\n\${mark}\\[\\e[0m\\] "
        return \$last_status
    }

    case ";\${PROMPT_COMMAND:-};" in
        *";shell_env_prompt_command;"*) ;;
        *)
            PROMPT_COMMAND="shell_env_prompt_command\${PROMPT_COMMAND:+;\${PROMPT_COMMAND}}"
            ;;
    esac
fi
${PROMPT_BLOCK_END}
EOF
    } >>"${config_file}"
}

install_prompt() {
    local config_file="$1"
    local prompt_file="$2"
    local host_token="$3"

    remove_prompt_block "${config_file}"
    remove_legacy_prompt_config "${config_file}" "${prompt_file}"
    write_prompt_block "${config_file}" "${prompt_file}" "${host_token}"
}

install_env() {
    local config_file="$1"

    remove_env_block "${config_file}"
    write_env_block "${config_file}"
}

copy_git_prompt() {
    local source_dir="$1"
    local target_dir="$2"

    mkdir -p "${target_dir}"

    if [[ -f "${source_dir}/git_prompt.sh" ]]; then
        cp "${source_dir}/git_prompt.sh" "${target_dir}/git_prompt.sh"
        return 0
    fi

    echo "Warning: git_prompt.sh not found in ${source_dir}"
    return 1
}

install_bash_env() {
    touch "$HOME/.bashrc"
    install_env "$HOME/.bashrc"
    echo "bash env block installed in $HOME/.bashrc"
}

uninstall_bash_env() {
    remove_env_block "$HOME/.bashrc"
    echo "bash env block removed from $HOME/.bashrc"
}

install_bash_prompt() {
    local script_dir local_dir prompt_file

    script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    local_dir="$HOME/.local"
    prompt_file="${local_dir}/git_prompt.sh"

    copy_git_prompt "${script_dir}" "${local_dir}" || return 1

    touch "$HOME/.bashrc"
    install_prompt "$HOME/.bashrc" "${prompt_file}" '\h'
    echo "bash prompt block installed in $HOME/.bashrc"
}

uninstall_bash_prompt() {
    remove_prompt_block "$HOME/.bashrc"
    remove_legacy_prompt_config "$HOME/.bashrc" "$HOME/.local/git_prompt.sh"
    echo "bash prompt block removed from $HOME/.bashrc"
}

install_vim() {
    local script_dir

    script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

    # shellcheck source=../vim_setup.sh
    source "${script_dir}/../vim_setup.sh"
    install_vim_config
}

install_all() {
    install_bash_env
    install_bash_prompt
    install_vim
}

run_mode() {
    local mode="$1"

    case "${mode}" in
        -h | --help | help)
            print_help
            ;;
        env | path)
            install_bash_env
            ;;
        prompt)
            install_bash_prompt
            ;;
        vim)
            install_vim
            ;;
        uninstall-env | uninstall-path)
            uninstall_bash_env
            ;;
        uninstall-prompt)
            uninstall_bash_prompt
            ;;
        all | "")
            install_all
            ;;
        *)
            echo "Error: unknown mode '${mode}'" >&2
            print_help >&2
            return 1
            ;;
    esac
}

main() {
    if [[ $# -eq 0 ]]; then
        run_mode all
        return
    fi

    local mode status=0
    for mode in "$@"; do
        run_mode "${mode}" || status=$?
    done
    return "${status}"
}

main "$@"
