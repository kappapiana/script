#!/bin/bash

# red=$(tput setaf 1)
# green=$(tput setaf 76)
normal=$(tput sgr0)
bold=$(tput bold)
# underline=$(tput sgr 0 1)

repo_name=${1:-$(pwd)}
git -C "$repo_name" rev-parse --git-dir > /dev/null || exit 1
current_branch=$(git -C "$repo_name" branch --show-current) # mark what branch are we currently

printf " \n"
printf "%s\t%s\n" "${bold}operating from${normal}" "$repo_name"
printf "%s\n" "-------------------------------------------------------------------" ""

default_branch=$(git -C "$repo_name" remote show origin | grep "HEAD branch" | cut -d " " -f 3)

# checkout default branch
git -C "$repo_name" checkout "$default_branch"
git -C "$repo_name" pull origin "$default_branch"
#  fetch and pull all branches
git -C "$repo_name" fetch --all -p
git -C "$repo_name" pull --all

# delete local branches that have been deleted on remote repo
# -d refuses branches with unmerged commits; those are kept and reported
git -C "$repo_name" for-each-ref --format='%(refname:short) %(upstream:track)' refs/heads |
  awk '$2 == "[gone]" { print $1 }' |
  while read -r branch; do
    git -C "$repo_name" branch -d "$branch"
  done
# add all branches from remote
git -C "$repo_name" branch -r | grep -v '\->' | grep "origin/" | \
  while read -r remote; do
    git -C "$repo_name" show-ref --quiet "refs/heads/${remote#origin/}" ||
    git -C "$repo_name" branch --track "${remote#origin/}" "$remote"
  done

# returns to initial branch, if there was one and it still exists
if [ -n "$current_branch" ] && git -C "$repo_name" show-ref --quiet "refs/heads/$current_branch"; then
  git -C "$repo_name" checkout "$current_branch"
fi
