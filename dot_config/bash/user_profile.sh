export PI_FFF_MODE="override"

export FFF_FRECENCY_DB="$HOME/.cache/fff/pi/frecency.mdb"
export FFF_HISTORY_DB="$HOME/.cache/fff/pi/history.mdb"

export FFF_ENABLE_ROOT_SCAN="0"
export FFF_ENABLE_HOME_SCAN="0"

export CC="gcc"

export PGPASSFILE="$HOME/.pgpass"

export EDITOR="nvim"

export PATH="$HOME/go/bin:$PATH"
export PATH="$HOME/.cargo/bin:$PATH"

if command -v gh >/dev/null 2>&1; then
  if __github_token="$(gh auth token 2>/dev/null)"; then
    export GITHUB_TOKEN="$__github_token"
  fi
  unset __github_token
fi

# Source local env vars (outside git tree — survives checkout)
if [[ -f ~/.exports.sh ]]; then
  source ~/.exports.sh
fi

yazi() {
  type -P yazi &>/dev/null || {
    echo "yazi not found" >&2
    return 1
  }
  if (($# == 0)); then
    command yazi "$PWD"
  else
    command yazi "$@"
  fi
}

ssh() {
  local host="$1"
  [[ -n $host ]] && printf '\033]0;ssh :: %s\007' "$host"
  command ssh "$@"
  local ret=$?
  printf '\033]0;%s\007' "$PWD"
  return $ret
}

_update_title() {
  local title="${PWD##*/} :: ${0##*/}"
  printf '\033]0;%s\007' "$title"
}

# --- Git branch in prompt (uses Fedora's built-in bash-color-prompt) ---
__git_branch_prompt() {
  local ref
  ref=$(git rev-parse --abbrev-ref HEAD 2>/dev/null)
  PROMPT_GIT_BRANCH=${ref:+($ref)}
}

PROMPT_COMMAND="__git_branch_prompt; _update_title"
if command -v mise &>/dev/null; then
  eval "$("$HOME/.local/bin/mise" activate bash)"
fi
if command -v atuin &>/dev/null; then
  eval "$(atuin init bash)"
fi
if command -v direnv &>/dev/null; then
  eval "$(direnv hook bash)"
fi

alias rpi='pi --resume'
alias cpi='pi --continue'
alias nspi='pi --no-session'
