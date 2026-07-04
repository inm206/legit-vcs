# legit — a git-style version control system in Perl

A subset of Git implemented from scratch in ~500 lines of Perl. `legit` stores
snapshots of files in a hidden `.legit` directory and supports the core Git
workflow: staging files in an index, committing, branching, checking out, and
merging.

## Commands

```
Usage: legit.pl <command> [<args>]

   init       Create an empty legit repository
   add        Add file contents to the index
   commit     Record changes to the repository
   log        Show commit log
   show       Show file at particular state
   rm         Remove files from the current directory and from the index
   status     Show the status of files in the current directory, index, and repository
   branch     list, create or delete a branch
   checkout   Switch branches or restore current directory files
   merge      Join two development histories together
```

## Example session

```bash
$ ./legit.pl init
Initialized empty legit repository in .legit
$ echo "hello" > a.txt
$ ./legit.pl add a.txt
$ ./legit.pl commit -m "first commit"
Committed as commit 0
$ ./legit.pl log
0 first commit
$ ./legit.pl show 0:a.txt
hello
```

## How it works

- `init` creates the `.legit` store with a `master` branch, an index area and a
  working snapshot area.
- `add` copies files into the branch's index (staging area).
- `commit` (with `-a` to auto-stage tracked files) snapshots the index into a
  numbered commit directory; commits are shared across branches by number.
- `status` diffs the working directory against the index and the last commit to
  classify each file (`same as repo`, `file changed, changes staged for commit`,
  `untracked`, `file deleted`, ...).
- `branch` / `checkout` maintain independent index and working snapshots per
  branch; `merge` fast-forwards or applies changes between branches and detects
  conflicting edits.

## Requirements

Perl 5 with `File::Copy::Recursive` (`cpan File::Copy::Recursive`).

## Background

Written for a systems/software construction course assignment (UNSW COMP9041,
2018) whose spec defined the `legit` command-line contract; all implementation
is my own.
