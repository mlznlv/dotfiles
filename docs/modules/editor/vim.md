# Vim

- Status: Available for discovery, resolution, prerequisite checking,
  configuration planning, and selected apply
- Category: editor
- Supported platforms: macOS
- Documentation owner: repository maintainer

## Purpose and result

`editor.vim` gives Vim small, readable defaults for quick edits of configuration,
scripts, and documentation. It is not an IDE setup and needs no plugin.

## Dependencies and conflicts

The module is standalone. It has no dependencies, no declared conflicts, and no
exclusive group. It does not select a shell, a terminal, or a plugin.

## Prerequisites and managed configuration

The schema-1 manifest declares the `vim` command. The module alone owns
`home/dot_vimrc`, rendered as `.vimrc`. The file sets:

- syntax colors, file types, line numbers, and a stable sign column;
- search while you type, which ignores case until you type an uppercase letter;
- native completion menus for commands and text;
- a status line with the file, its type, the position, and the progress;
- a short wait after Esc, so that leaving insert mode is immediate;
- 24-bit colors, only when the terminal sets `COLORTERM` to `truecolor` or
  `24bit`.

The leader key is Space. If the `fzf.vim` plugin is installed, Space and `f`, `b`,
or `g` open its file, buffer, and text search. Dotfiles does not install plugins.

## Options

There are no module options. Put settings for one machine in
`~/.vim/plugin/local.vim`, which Vim loads after the managed file.

Vim does not load its `defaults.vim` when a `.vimrc` exists. The managed file
repeats the parts above. Mouse support stays off, so that you can select text with
the terminal. Add `set mouse=a` to your own file to turn it on.

## Plan, apply, verification, and recovery

Apply replaces an existing `.vimrc` and
[keeps a copy](../../cli/apply.md#copies-of-replaced-files) of the old file.

Vim reads only the first user vimrc that it finds. After apply, it ignores an
existing `~/.vim/vimrc` or `~/.config/vim/vimrc`, although the plan shows only a
new `.vimrc`. Move those settings to `~/.vim/plugin/local.vim`.

~~~console
./bin/dotfiles prerequisite check --modules editor.vim --platform macos
./bin/dotfiles plan --modules editor.vim --platform macos
./bin/dotfiles apply --modules editor.vim --platform macos
~~~

To verify, start Vim and run `:set number? smartcase?`. Deselecting the module
leaves `.vimrc` in place. If the file causes a problem, start `vim --clean`,
which reads no user files, and correct it.

## Platform, security, and privacy notes

This release supports macOS. The file runs no external command and contains no
private data.

## Tests and known limitations

Resolution, the standalone target, missing Vim, an existing file, and idempotency
are covered. Where Vim is installed, the tests also load the file, with and
without the fzf commands. Neovim does not read `.vimrc`.
