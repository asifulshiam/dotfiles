# ============================================================================
# .p10k.zsh - Powerlevel10k Prompt Configuration
# ============================================================================
# This is a TRIMMED + ANNOTATED version of what `p10k configure` generates.
#
# The full output is ~1600 lines covering every conceivable language version
# manager (asdf, rbenv, pyenv, nodenv, goenv, jenv, luaenv, plenv, perlbrew,
# phpenv, scalaenv, haskell_stack, rvm, fvm), every cloud CLI (aws, gcloud,
# azure), every shell-within-shell tool (ranger, nnn, xplr, midnight_commander,
# vim_shell), and segments most people never see. ~95% of those segments are
# guarded by `_SHOW_ON_COMMAND` so they only appear when you invoke the
# relevant tool — they're dormant on your system but still parsed on every
# shell startup.
#
# This file keeps ONLY the segments and styling that actually fire on a
# standard macOS/Linux dev setup. If you want the rest, run:
#
#   p10k configure
#
# and answer the wizard. Then copy this file's structure into the generated
# output to preserve the opinionated bits (lean style, transient prompt,
# custom git formatter).
#
# Style choices baked in: lean (no filled segments), compact (no newline
# between prompts), 12-hour time, transient prompts, instant prompt verbose,
# nerdfont-complete icons. Change `POWERLEVEL9K_MODE` below if you don't
# have a Nerd Font installed (icons will render as boxes otherwise).
# ============================================================================

# Temporarily change options. Restored at the end of this file.
'builtin' 'local' '-a' 'p10k_config_opts'
[[ ! -o 'aliases'         ]] || p10k_config_opts+=('aliases')
[[ ! -o 'sh_glob'         ]] || p10k_config_opts+=('sh_glob')
[[ ! -o 'no_brace_expand' ]] || p10k_config_opts+=('no_brace_expand')
'builtin' 'setopt' 'no_aliases' 'no_sh_glob' 'brace_expand'

() {
  emulate -L zsh -o extended_glob

  # Reset all configuration options so you can `source ~/.p10k.zsh` after
  # edits without restarting your shell.
  unset -m '(POWERLEVEL9K_*|DEFAULT_USER)~POWERLEVEL9K_GITSTATUS_DIR'

  # zsh 5.1+ required.
  autoload -Uz is-at-least && is-at-least 5.1 || return

  # ==========================================================================
  # Prompt Segments
  # ==========================================================================
  # The left side shows what you need every time: where you are, git state,
  # and a prompt symbol. Keep this list short — every segment costs paint time.
  typeset -g POWERLEVEL9K_LEFT_PROMPT_ELEMENTS=(
    dir                     # current directory
    vcs                     # git status
    prompt_char             # prompt symbol (❯ green = ok, ❯ red = error)
  )

  # The right side hides until invoked. Most segments below are guarded by
  # _SHOW_ON_COMMAND, _PROJECT_ONLY, or are inherently dormant until relevant
  # (no python venv active = no virtualenv segment shown).
  typeset -g POWERLEVEL9K_RIGHT_PROMPT_ELEMENTS=(
    status                  # exit code of the last command (non-zero only)
    command_execution_time  # duration of the last command (only if >3s)
    background_jobs         # presence of background jobs (& at end)
    direnv                  # direnv status (when .envrc is loaded)
    virtualenv              # python venv name
    anaconda                # conda env name
    nvm                     # node version from nvm
    nix_shell               # nix shell indicator
    context                 # user@hostname (SSH/sudo only)
    battery                 # internal battery (laptops, color-coded)
    time                    # current time (12-hour, far right)
  )

  # ==========================================================================
  # Visual Style
  # ==========================================================================
  # `nerdfont-complete` means: assume Nerd Fonts are installed. If your
  # terminal shows boxes instead of icons, install a Nerd Font from
  # https://www.nerdfonts.com/font-downloads — MesloLGS NF is the default.
  typeset -g POWERLEVEL9K_MODE=nerdfont-complete
  typeset -g POWERLEVEL9K_ICON_PADDING=none

  # Lean style: transparent background, no filled segments, just colored text.
  typeset -g POWERLEVEL9K_BACKGROUND=
  typeset -g POWERLEVEL9K_{LEFT,RIGHT}_{LEFT,RIGHT}_WHITESPACE=
  typeset -g POWERLEVEL9K_{LEFT,RIGHT}_SUBSEGMENT_SEPARATOR=' '
  typeset -g POWERLEVEL9K_{LEFT,RIGHT}_SEGMENT_SEPARATOR=
  typeset -g POWERLEVEL9K_ICON_BEFORE_CONTENT=true

  # No empty line before the prompt. Compact mode.
  typeset -g POWERLEVEL9K_PROMPT_ADD_NEWLINE=false

  # No multi-line prompt connectors.
  typeset -g POWERLEVEL9K_MULTILINE_FIRST_PROMPT_PREFIX=
  typeset -g POWERLEVEL9K_MULTILINE_NEWLINE_PROMPT_PREFIX=
  typeset -g POWERLEVEL9K_MULTILINE_LAST_PROMPT_PREFIX=
  typeset -g POWERLEVEL9K_MULTILINE_FIRST_PROMPT_SUFFIX=
  typeset -g POWERLEVEL9K_MULTILINE_NEWLINE_PROMPT_SUFFIX=
  typeset -g POWERLEVEL9K_MULTILINE_LAST_PROMPT_SUFFIX=

  typeset -g POWERLEVEL9K_LEFT_PROMPT_FIRST_SEGMENT_START_SYMBOL=
  typeset -g POWERLEVEL9K_RIGHT_PROMPT_LAST_SEGMENT_END_SYMBOL=

  # No horizontal ruler between prompts.
  typeset -g POWERLEVEL9K_SHOW_RULER=false
  typeset -g POWERLEVEL9K_MULTILINE_FIRST_PROMPT_GAP_CHAR=' '

  # ==========================================================================
  # prompt_char: the trailing ❯
  # ==========================================================================
  # Green when last command succeeded, red when it failed. The exit-status
  # signal lives here rather than in a dedicated icon — keeps the prompt clean.
  typeset -g POWERLEVEL9K_PROMPT_CHAR_OK_{VIINS,VICMD,VIVIS,VIOWR}_FOREGROUND=76    # green
  typeset -g POWERLEVEL9K_PROMPT_CHAR_ERROR_{VIINS,VICMD,VIVIS,VIOWR}_FOREGROUND=196 # red
  typeset -g POWERLEVEL9K_PROMPT_CHAR_{OK,ERROR}_VIINS_CONTENT_EXPANSION='❯'
  typeset -g POWERLEVEL9K_PROMPT_CHAR_{OK,ERROR}_VICMD_CONTENT_EXPANSION='❮'
  typeset -g POWERLEVEL9K_PROMPT_CHAR_{OK,ERROR}_VIVIS_CONTENT_EXPANSION='V'
  typeset -g POWERLEVEL9K_PROMPT_CHAR_{OK,ERROR}_VIOWR_CONTENT_EXPANSION='▶'
  typeset -g POWERLEVEL9K_PROMPT_CHAR_OVERWRITE_STATE=true
  typeset -g POWERLEVEL9K_PROMPT_CHAR_LEFT_PROMPT_LAST_SEGMENT_END_SYMBOL=''
  typeset -g POWERLEVEL9K_PROMPT_CHAR_LEFT_PROMPT_FIRST_SEGMENT_START_SYMBOL=

  # ==========================================================================
  # dir: current directory — the killer p10k feature
  # ==========================================================================
  # Smart shortening: when the path is too long, it shortens INTERIOR segments
  # to their shortest unique prefix while keeping anchor segments (git repos,
  # python projects, node projects, etc.) full-length and bold.
  #
  # Example: in /Users/you/Projects/myrepo/src/components/Button
  # Shows as:    /U/y/P/myrepo/s/c/Button  (with `myrepo` bold + colored)
  # Tab-completable to the original — the shortening is purely visual.
  typeset -g POWERLEVEL9K_DIR_FOREGROUND=31
  typeset -g POWERLEVEL9K_SHORTEN_STRATEGY=truncate_to_unique
  typeset -g POWERLEVEL9K_SHORTEN_DELIMITER=
  typeset -g POWERLEVEL9K_DIR_SHORTENED_FOREGROUND=103
  typeset -g POWERLEVEL9K_DIR_ANCHOR_FOREGROUND=39
  typeset -g POWERLEVEL9K_DIR_ANCHOR_BOLD=true

  # Files that mark a directory as an anchor (never shortened, displayed bold).
  # Edit this list to add markers for your own project types.
  local anchor_files=(
    .bzr
    .citc
    .git
    .hg
    .node-version
    .python-version
    .go-version
    .ruby-version
    .lua-version
    .java-version
    .perl-version
    .php-version
    .tool-version
    .shorten_folder_marker
    .svn
    .terraform
    CVS
    Cargo.toml
    composer.json
    go.mod
    package.json
    stack.yaml
  )
  typeset -g POWERLEVEL9K_SHORTEN_FOLDER_MARKER="(${(j:|:)anchor_files})"
  typeset -g POWERLEVEL9K_DIR_TRUNCATE_BEFORE_MARKER=false
  typeset -g POWERLEVEL9K_SHORTEN_DIR_LENGTH=1
  typeset -g POWERLEVEL9K_DIR_MAX_LENGTH=80
  typeset -g POWERLEVEL9K_DIR_MIN_COMMAND_COLUMNS=40
  typeset -g POWERLEVEL9K_DIR_MIN_COMMAND_COLUMNS_PCT=50
  typeset -g POWERLEVEL9K_DIR_HYPERLINK=false
  typeset -g POWERLEVEL9K_DIR_SHOW_WRITABLE=v3
  typeset -g POWERLEVEL9K_DIR_CLASSES=()

  # ==========================================================================
  # vcs: git status — the OTHER killer feature
  # ==========================================================================
  # Default p10k git formatting is fine but generic. The custom formatter
  # below produces tight, color-coded output like:
  #
  #   main ⇡2 *3 +1 !2 ?4
  #
  # Reading: on `main`, 2 commits ahead of remote, 3 stashes, 1 staged change,
  # 2 unstaged changes, 4 untracked files. Each count has its own color so
  # the meaning is obvious at a glance.
  typeset -g POWERLEVEL9K_VCS_BRANCH_ICON=
  typeset -g POWERLEVEL9K_VCS_UNTRACKED_ICON='?'

  function my_git_formatter() {
    emulate -L zsh

    if [[ -n $P9K_CONTENT ]]; then
      typeset -g my_git_format=$P9K_CONTENT
      return
    fi

    if (( $1 )); then
      # Up-to-date status: full color palette
      local       meta='%f'     # default foreground
      local      clean='%76F'   # green
      local   modified='%178F'  # yellow
      local  untracked='%39F'   # blue
      local conflicted='%196F'  # red
    else
      # Loading/stale status: everything grey to signal "thinking"
      local       meta='%244F'
      local      clean='%244F'
      local   modified='%244F'
      local  untracked='%244F'
      local conflicted='%244F'
    fi

    local res

    # Branch name (truncate with … if longer than 32 chars)
    if [[ -n $VCS_STATUS_LOCAL_BRANCH ]]; then
      local branch=${(V)VCS_STATUS_LOCAL_BRANCH}
      (( $#branch > 32 )) && branch[13,-13]="…"
      res+="${clean}${(g::)POWERLEVEL9K_VCS_BRANCH_ICON}${branch//\%/%%}"
    fi

    # Tag (only shown when not on a branch)
    if [[ -n $VCS_STATUS_TAG && -z $VCS_STATUS_LOCAL_BRANCH ]]; then
      local tag=${(V)VCS_STATUS_TAG}
      (( $#tag > 32 )) && tag[13,-13]="…"
      res+="${meta}#${clean}${tag//\%/%%}"
    fi

    # Detached HEAD (commit hash, first 8 chars)
    [[ -z $VCS_STATUS_LOCAL_BRANCH && -z $VCS_STATUS_TAG ]] && \
      res+="${meta}@${clean}${VCS_STATUS_COMMIT[1,8]}"

    # Tracking branch (when local differs from remote)
    if [[ -n ${VCS_STATUS_REMOTE_BRANCH:#$VCS_STATUS_LOCAL_BRANCH} ]]; then
      res+="${meta}:${clean}${(V)VCS_STATUS_REMOTE_BRANCH//\%/%%}"
    fi

    # "wip" indicator if HEAD commit mentions wip
    if [[ $VCS_STATUS_COMMIT_SUMMARY == (|*[^[:alnum:]])(wip|WIP)(|[^[:alnum:]]*) ]]; then
      res+=" ${modified}wip"
    fi

    # ⇣N = N commits behind remote; ⇡N = ahead; ⇣N⇡N = both (diverged)
    (( VCS_STATUS_COMMITS_BEHIND )) && res+=" ${clean}⇣${VCS_STATUS_COMMITS_BEHIND}"
    (( VCS_STATUS_COMMITS_AHEAD && !VCS_STATUS_COMMITS_BEHIND )) && res+=" "
    (( VCS_STATUS_COMMITS_AHEAD  )) && res+="${clean}⇡${VCS_STATUS_COMMITS_AHEAD}"

    # ⇠N / ⇢N = behind/ahead the push remote (different from upstream)
    (( VCS_STATUS_PUSH_COMMITS_BEHIND )) && res+=" ${clean}⇠${VCS_STATUS_PUSH_COMMITS_BEHIND}"
    (( VCS_STATUS_PUSH_COMMITS_AHEAD && !VCS_STATUS_PUSH_COMMITS_BEHIND )) && res+=" "
    (( VCS_STATUS_PUSH_COMMITS_AHEAD  )) && res+="${clean}⇢${VCS_STATUS_PUSH_COMMITS_AHEAD}"

    # *N = stashes; merge/rebase state; ~N = conflicts; +N = staged; !N = unstaged; ?N = untracked
    (( VCS_STATUS_STASHES        )) && res+=" ${clean}*${VCS_STATUS_STASHES}"
    [[ -n $VCS_STATUS_ACTION     ]] && res+=" ${conflicted}${VCS_STATUS_ACTION}"
    (( VCS_STATUS_NUM_CONFLICTED )) && res+=" ${conflicted}~${VCS_STATUS_NUM_CONFLICTED}"
    (( VCS_STATUS_NUM_STAGED     )) && res+=" ${modified}+${VCS_STATUS_NUM_STAGED}"
    (( VCS_STATUS_NUM_UNSTAGED   )) && res+=" ${modified}!${VCS_STATUS_NUM_UNSTAGED}"
    (( VCS_STATUS_NUM_UNTRACKED  )) && res+=" ${untracked}${(g::)POWERLEVEL9K_VCS_UNTRACKED_ICON}${VCS_STATUS_NUM_UNTRACKED}"
    (( VCS_STATUS_HAS_UNSTAGED == -1 )) && res+=" ${modified}─"

    typeset -g my_git_format=$res
  }
  functions -M my_git_formatter 2>/dev/null

  # Don't count files in huge repos (>infinity here = no limit; set to a
  # positive number if you work in repos with millions of files).
  typeset -g POWERLEVEL9K_VCS_MAX_INDEX_SIZE_DIRTY=-1

  # Don't show git status in $HOME (the repo at ~/.git, if any, is noise).
  typeset -g POWERLEVEL9K_VCS_DISABLED_WORKDIR_PATTERN='~'

  # Wire up the custom formatter.
  typeset -g POWERLEVEL9K_VCS_DISABLE_GITSTATUS_FORMATTING=true
  typeset -g POWERLEVEL9K_VCS_CONTENT_EXPANSION='${$((my_git_formatter(1)))+${my_git_format}}'
  typeset -g POWERLEVEL9K_VCS_LOADING_CONTENT_EXPANSION='${$((my_git_formatter(0)))+${my_git_format}}'
  typeset -g POWERLEVEL9K_VCS_{STAGED,UNSTAGED,UNTRACKED,CONFLICTED,COMMITS_AHEAD,COMMITS_BEHIND}_MAX_NUM=-1

  typeset -g POWERLEVEL9K_VCS_VISUAL_IDENTIFIER_COLOR=76
  typeset -g POWERLEVEL9K_VCS_LOADING_VISUAL_IDENTIFIER_COLOR=244
  typeset -g POWERLEVEL9K_VCS_VISUAL_IDENTIFIER_EXPANSION=
  typeset -g POWERLEVEL9K_VCS_BACKENDS=(git)
  typeset -g POWERLEVEL9K_VCS_CLEAN_FOREGROUND=76
  typeset -g POWERLEVEL9K_VCS_UNTRACKED_FOREGROUND=76
  typeset -g POWERLEVEL9K_VCS_MODIFIED_FOREGROUND=178

  # ==========================================================================
  # status: exit code (shown only on error or pipe-failure)
  # ==========================================================================
  # Success suppressed — prompt_char already turns green on success.
  # Error suppressed — prompt_char already turns red on error.
  # Pipe failures and signals DO show, because the exit code is informative.
  typeset -g POWERLEVEL9K_STATUS_EXTENDED_STATES=true
  typeset -g POWERLEVEL9K_STATUS_OK=false
  typeset -g POWERLEVEL9K_STATUS_OK_PIPE=true
  typeset -g POWERLEVEL9K_STATUS_OK_PIPE_FOREGROUND=70
  typeset -g POWERLEVEL9K_STATUS_OK_PIPE_VISUAL_IDENTIFIER_EXPANSION='✔'
  typeset -g POWERLEVEL9K_STATUS_ERROR=false
  typeset -g POWERLEVEL9K_STATUS_ERROR_SIGNAL=true
  typeset -g POWERLEVEL9K_STATUS_ERROR_SIGNAL_FOREGROUND=160
  typeset -g POWERLEVEL9K_STATUS_VERBOSE_SIGNAME=false
  typeset -g POWERLEVEL9K_STATUS_ERROR_SIGNAL_VISUAL_IDENTIFIER_EXPANSION='✘'
  typeset -g POWERLEVEL9K_STATUS_ERROR_PIPE=true
  typeset -g POWERLEVEL9K_STATUS_ERROR_PIPE_FOREGROUND=160
  typeset -g POWERLEVEL9K_STATUS_ERROR_PIPE_VISUAL_IDENTIFIER_EXPANSION='✘'

  # ==========================================================================
  # command_execution_time
  # ==========================================================================
  # Only show duration for commands that took >3s. Stops noise from fast
  # commands; keeps signal for long-running ones (builds, tests, downloads).
  typeset -g POWERLEVEL9K_COMMAND_EXECUTION_TIME_THRESHOLD=3
  typeset -g POWERLEVEL9K_COMMAND_EXECUTION_TIME_PRECISION=0
  typeset -g POWERLEVEL9K_COMMAND_EXECUTION_TIME_FOREGROUND=101
  typeset -g POWERLEVEL9K_COMMAND_EXECUTION_TIME_FORMAT='d h m s'

  # ==========================================================================
  # background_jobs
  # ==========================================================================
  typeset -g POWERLEVEL9K_BACKGROUND_JOBS_VERBOSE=false
  typeset -g POWERLEVEL9K_BACKGROUND_JOBS_FOREGROUND=70

  # ==========================================================================
  # direnv (shows ENV when .envrc is loaded)
  # ==========================================================================
  typeset -g POWERLEVEL9K_DIRENV_FOREGROUND=178

  # ==========================================================================
  # virtualenv (python venv name when active)
  # ==========================================================================
  typeset -g POWERLEVEL9K_VIRTUALENV_FOREGROUND=37
  typeset -g POWERLEVEL9K_VIRTUALENV_SHOW_PYTHON_VERSION=false
  typeset -g POWERLEVEL9K_VIRTUALENV_SHOW_WITH_PYENV=false
  typeset -g POWERLEVEL9K_VIRTUALENV_{LEFT,RIGHT}_DELIMITER=

  # ==========================================================================
  # anaconda (conda env name when active)
  # ==========================================================================
  # The content expansion below extracts just the env name from
  # CONDA_PROMPT_MODIFIER, dropping the surrounding parentheses that conda
  # adds by default. Looks like `myenv` instead of `(myenv) `.
  typeset -g POWERLEVEL9K_ANACONDA_FOREGROUND=37
  typeset -g POWERLEVEL9K_ANACONDA_CONTENT_EXPANSION='${${${${CONDA_PROMPT_MODIFIER#\(}% }%\)}:-${CONDA_PREFIX:t}}'

  # ==========================================================================
  # nvm (node version)
  # ==========================================================================
  typeset -g POWERLEVEL9K_NVM_FOREGROUND=70

  # ==========================================================================
  # nix_shell
  # ==========================================================================
  typeset -g POWERLEVEL9K_NIX_SHELL_FOREGROUND=74

  # ==========================================================================
  # context: user@hostname
  # ==========================================================================
  # Hidden by default. Shown only in SSH (you might be on a remote machine)
  # or with sudo (you have escalated privileges — visual warning).
  typeset -g POWERLEVEL9K_CONTEXT_ROOT_FOREGROUND=178
  typeset -g POWERLEVEL9K_CONTEXT_{REMOTE,REMOTE_SUDO}_FOREGROUND=180
  typeset -g POWERLEVEL9K_CONTEXT_FOREGROUND=180
  typeset -g POWERLEVEL9K_CONTEXT_ROOT_TEMPLATE='%B%n@%m'
  typeset -g POWERLEVEL9K_CONTEXT_{REMOTE,REMOTE_SUDO}_TEMPLATE='%n@%m'
  typeset -g POWERLEVEL9K_CONTEXT_TEMPLATE='%n@%m'
  typeset -g POWERLEVEL9K_CONTEXT_{DEFAULT,SUDO}_{CONTENT,VISUAL_IDENTIFIER}_EXPANSION=

  # ==========================================================================
  # battery
  # ==========================================================================
  # Red below 20% when discharging; green when charging or charged; yellow
  # when discharging. The pictograms below are Nerd Font glyphs that change
  # with charge level.
  typeset -g POWERLEVEL9K_BATTERY_LOW_THRESHOLD=20
  typeset -g POWERLEVEL9K_BATTERY_LOW_FOREGROUND=160
  typeset -g POWERLEVEL9K_BATTERY_{CHARGING,CHARGED}_FOREGROUND=70
  typeset -g POWERLEVEL9K_BATTERY_DISCONNECTED_FOREGROUND=178
  typeset -g POWERLEVEL9K_BATTERY_STAGES='\uf58d\uf579\uf57a\uf57b\uf57c\uf57d\uf57e\uf57f\uf580\uf581\uf578'
  typeset -g POWERLEVEL9K_BATTERY_VERBOSE=false

  # ==========================================================================
  # time
  # ==========================================================================
  # 12-hour format with AM/PM. Switch to %H:%M:%S for 24-hour.
  typeset -g POWERLEVEL9K_TIME_FOREGROUND=66
  typeset -g POWERLEVEL9K_TIME_FORMAT='%D{%I:%M:%S %p}'
  typeset -g POWERLEVEL9K_TIME_UPDATE_ON_COMMAND=false
  typeset -g POWERLEVEL9K_TIME_VISUAL_IDENTIFIER_EXPANSION=

  # ==========================================================================
  # Transient Prompt
  # ==========================================================================
  # When you accept a command (hit Enter), past prompts collapse to a single
  # line — clean scrollback. The CURRENT prompt always shows full detail;
  # only past prompts simplify.
  typeset -g POWERLEVEL9K_TRANSIENT_PROMPT=always

  # ==========================================================================
  # Instant Prompt
  # ==========================================================================
  # `verbose` enables instant prompt and warns if your shell init code
  # prints output to stdout during startup (which conflicts with instant
  # prompt's cached display). If you've never seen this warning, leave it
  # verbose so you'll know to fix issues. Once you've audited your config,
  # switch to `quiet`.
  typeset -g POWERLEVEL9K_INSTANT_PROMPT=verbose

  # Disable hot reload — slight performance gain. Re-source ~/.p10k.zsh
  # manually after edits.
  typeset -g POWERLEVEL9K_DISABLE_HOT_RELOAD=true

  # If p10k is already loaded, apply the new config.
  (( ! $+functions[p10k] )) || p10k reload
}

# Tell `p10k configure` to write back to THIS file.
typeset -g POWERLEVEL9K_CONFIG_FILE=${${(%):-%x}:a}

# Restore the options we changed at the top of this file.
(( ${#p10k_config_opts} )) && setopt ${p10k_config_opts[@]}
'builtin' 'unset' 'p10k_config_opts'
