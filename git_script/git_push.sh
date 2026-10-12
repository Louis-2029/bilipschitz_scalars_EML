set -u
cd "$(git rev-parse --show-toplevel)" || exit 1
 
LIMIT=104857600   # 100 MB
 
git add .
 
# Size-check ONLY the files staged as added/modified.
#    -z / xargs -0 keep odd file names safe; --no-renames makes a renamed
#    file show up as A instead of R so it is not skipped.
LARGE_FILES=$(
    git diff --cached --name-only --diff-filter=AM --no-renames -z \
    | xargs -0 -r stat -c '%s %n' -- 2>/dev/null \
    | awk -v limit="$LIMIT" '$1 > limit { sub(/^[0-9]+ /, ""); print }'
)
 
# 3. Unstage large files
if [ -n "$LARGE_FILES" ]; then
    echo "WARNING: the following files are >100MB and will NOT be committed:"
    echo "$LARGE_FILES" | sed 's/^/  /'
    while IFS= read -r file; do
        [ -n "$file" ] && git restore --staged -- "$file"
    done <<< "$LARGE_FILES"
    echo "Large files unstaged. Use git_lfs_push.sh for them."
fi
 
branch_name=$(git rev-parse --abbrev-ref HEAD)
commit_msg="${1:-update}"
 
# 4. Commit if anything is staged
if git diff --cached --quiet; then
    echo "No new changes to commit."
else
    git commit -m "$commit_msg" || exit 1
fi
 
# 5. Push if the remote is missing commits (covers the AHEAD-only case).
#    No upstream configured -> push anyway, which creates the remote branch.
ahead=$(git rev-list --count "@{u}..HEAD" 2>/dev/null || echo 1)
if [ "$ahead" -gt 0 ]; then
    git push origin "$branch_name"
else
    echo "Nothing to push."
fi
 