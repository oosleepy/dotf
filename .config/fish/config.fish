# Starship prompt
starship init fish | source
fastfetch

# Useful command-line defaults
set -g fish_greeting

# Better navigation
alias ls='ls --color=auto'
alias ll='ls -lah'
alias c='clear'

# User binaries
fish_add_path ~/.local/bin


# Modern directory listing
alias ls='eza --icons'
alias ll='eza -lah --icons'
alias tree='eza --tree --icons'

# Directory jumping
zoxide init fish | source

# Fuzzy finder
fzf --fish | source
