# Bitbucket Comment Resolver Skill

Displays unresolved Bitbucket PR comments and provides context to help resolve them.

## Usage

```bash
python .opencode/scripts/bitbucket_comment_resolver.py
```

Auto-detects Bitbucket URL, project key, and repo slug from git origin URL.

Requires `TOKEN` environment variable set:

```bash
export TOKEN="your-bitbucket-access-token"
python .opencode/scripts/bitbucket_comment_resolver.py
```

## Requirements

- `TOKEN` environment variable with Bitbucket personal access token
- Current git branch must have an OPEN PR to main
- `requests` Python library (`pip install requests`)

## How it works

1. Gets current git branch
2. Finds OPEN PR from that branch to main
3. Fetches all unresolved PR comments
4. Displays each comment with author and code context (5 lines before/after)

## Example Output

```
Current branch: feature/my-feature

Searching for OPEN PR from 'feature/my-feature' to 'main'...
Found PR #123: Add new feature

Fetching comments for PR #123...
Found 2 comment(s)

============================================================
Comment #1 of 2
============================================================
Author: Jane Smith
Please add error handling for this function.

File: src/utils.py

Lines 15 to 25 (around line 20):

   16: def process_data(data):
   17:     return data.upper()
   18:
   19:
   20: def calculate_stats(items):
>>>   21:     return sum(items) / len(items)
   22:
   23:
   24: def format_output(result):
   25:     return f"Result: {result}"

============================================================
Comment #2 of 2
============================================================
Author: John Doe
Consider using list comprehension here for better performance.

File: src/main.py

Lines 40 to 50 (around line 45):

   41:     results = []
   42:     for item in items:
   43:         if item:
   44:             results.append(item.upper())
>>>   45:     return results

============================================================
Summary
============================================================
Total comments: 2
```

## Example Resolution

When using this skill to resolve comments, opencode should:

1. First run the script to get the comment and context
2. Analyze the comment and the surrounding code
3. Take action to resolve the comment (edit code, update docs, etc.)
4. Verify the fix addresses the issue raised in the comment

Example:

```
User: Resolve the Bitbucket comment on this branch

Assistent: [Runs bitbucket_comment_resolver.py, sees the output above]
[Edits src/utils.py to add error handling]
[pip install requests]
[git add src/utils.py]
[Comment added]: Added error handling for calculate_stats() to handle empty lists and division by zero
```

## Manual override

To manually specify Bitbucket settings:

```bash
python .opencode/scripts/bitbucket_comment_resolver.py \
    --bitbucket-url https://bitbucket.example.com \
    --project-key PROJ \
    --repo-slug my-repo \
    --token YOUR_TOKEN
```