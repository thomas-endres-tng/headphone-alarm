#!/usr/bin/env python3
"""
Bitbucket Comment Resolver
Reads all comments from DataCenter Bitbucket for the current branch from UNMERGED PRs
and displays them with code context.
"""

import json
import os
import sys
import subprocess
from typing import Dict, List, Optional

try:
    import requests
except ImportError:
    print(
        "Error: requests library not found. Install with: pip install requests",
        file=sys.stderr,
    )
    sys.exit(1)


class BitbucketCommentResolver:
    def __init__(
        self, bitbucket_url: str, project_key: str, repo_slug: str, token: str
    ):
        """
        Initialize the Bitbucket comment viewer.

        Args:
            bitbucket_url: Base URL of the Bitbucket DataCenter instance
            project_key: Project key (e.g., "PROJ") or user repo indicator (e.g., "~username")
            repo_slug: Repository slug (e.g., "my-repo")
            token: Personal access token for authentication
        """
        self.bitbucket_url = bitbucket_url.rstrip("/")
        self.project_key = project_key
        self.repo_slug = repo_slug
        self.token = token
        # Detect if this is a user repo (starts with ~)
        self.is_user_repo = project_key.startswith("~")

    def _get_current_branch(self) -> str:
        """
        Get the current git branch name.

        Returns:
            Current branch name

        Raises:
            subprocess.CalledProcessError: If git command fails
        """
        result = subprocess.run(
            ["git", "rev-parse", "--abbrev-ref", "HEAD"],
            capture_output=True,
            text=True,
            check=True,
        )
        return result.stdout.strip()

    def _find_pull_request(self, branch_name: str) -> Optional[Dict]:
        """
        Find the pull request for the current branch.

        Args:
            branch_name: Name of the source branch

        Returns:
            Dict: Pull request data or None if not found
        """
        # Adjust API path based on whether it's a user repo
        if self.is_user_repo:
            # Strip the leading ~ from project_key for user repos in API URLs
            project_key = self.project_key.lstrip("~") if self.project_key else ""
            api_url = f"{self.bitbucket_url}/rest/api/latest/users/{project_key}/repos/{self.repo_slug}/pull-requests"
        else:
            api_url = f"{self.bitbucket_url}/rest/api/latest/projects/{self.project_key}/repos/{self.repo_slug}/pull-requests"

        import json

        print(
            f"DEBUG - Searching for PR with fromRefId=refs/heads/{branch_name}, toRefId=refs/heads/main"
        )
        print(f"DEBUG - API URL: {api_url}")

        params = {
            "state": "OPEN",
            "direction": "OUTGOING",
            "limit": 100,  # Fetch all and filter locally since fromRefId filter is ignored
        }

        response = requests.get(
            api_url,
            params=params,
            headers={
                "Content-Type": "application/json",
                "Authorization": f"Bearer {self.token}",
            },
        )

        if response.status_code != 200:
            raise RuntimeError(
                f"Failed to fetch PRs: {response.status_code} - {response.text}"
            )

        data = response.json()
        print(f"DEBUG - Response values count: {len(data.get('values', []))}")

        # Manually filter for the correct PR since fromRefId parameter is not working
        for pr in data.get("values", []):
            from_ref = pr.get("fromRef", {}).get("displayId", "")
            to_ref = pr.get("toRef", {}).get("displayId", "")
            print(f"DEBUG - Checking PR: from {from_ref} to {to_ref}")
            if from_ref == branch_name and to_ref == "main":
                print(f"DEBUG - Found matching PR!")
                return pr

        print(f"DEBUG - No matching PR found for branch {branch_name}")
        return None

    def _get_pull_request_comments(self, pull_request_id: int) -> List[Dict]:
        """
        Get all comments for a pull request using the activities endpoint.

        Args:
            pull_request_id: ID of the pull request

        Returns:
            List[Dict]: List of comment activities
        """
        comments = []
        start = 0
        limit = 100

        # Use activities endpoint to get all PR comments
        if self.is_user_repo:
            project_key = self.project_key.lstrip("~") if self.project_key else ""
            api_url = f"{self.bitbucket_url}/rest/api/latest/users/{project_key}/repos/{self.repo_slug}/pull-requests/{pull_request_id}/activities"
        else:
            api_url = f"{self.bitbucket_url}/rest/api/latest/projects/{self.project_key}/repos/{self.repo_slug}/pull-requests/{pull_request_id}/activities"

        while True:
            params = {"start": start, "limit": limit}
            response = requests.get(
                api_url,
                params=params,
                headers={
                    "Content-Type": "application/json",
                    "Authorization": f"Bearer {self.token}",
                },
            )

            if response.status_code != 200:
                raise RuntimeError(
                    f"Failed to fetch comments: {response.status_code} - {response.text}"
                )

            data = response.json()
            batch = data.get("values", [])
            # Filter for comment activities only
            batch = [a for a in batch if a.get("action") == "COMMENTED"]
            # Filter for unresolved comments only (threadResolved field in comment)
            batch = [
                a
                for a in batch
                if not a.get("comment", {}).get("threadResolved", False)
            ]

            if not batch:
                break

            comments.extend(batch)

            if len(batch) < limit:
                break

            start += limit

        return comments

    def _display_comment_summary(
        self, activity: Dict, file_path: Optional[str], line_number: Optional[int]
    ) -> None:
        """
        Display comment summary with surrounding code context.

        Args:
            activity: Activity data from Bitbucket (contains comment)
            file_path: Path to the file if available
            line_number: Line number if available
        """
        comment_data = activity.get("comment", {})
        comment_text = comment_data.get("text", "")
        print(comment_text)

        if file_path and os.path.exists(file_path):
            print()
            print(f"File: {file_path}")

            try:
                with open(file_path, "r", encoding="utf-8") as f:
                    lines = f.readlines()

                if line_number is None:
                    line_number = len(lines) // 2

                start_line = max(0, line_number - 5)
                end_line = min(len(lines), line_number + 5)

                print(
                    f"\nLines {start_line + 1} to {end_line} (around line {line_number + 1}):"
                )
                print()
                for i in range(start_line, end_line):
                    marker = ">>> " if i == line_number else "    "
                    print(f"{marker}{i + 1:4d}: {lines[i]}", end="")
            except Exception as e:
                print(f"\nError reading file: {e}")

    def _extract_file_context(
        self, comment: Dict
    ) -> tuple[Optional[str], Optional[int]]:
        """
        Extract file path and line number from comment activity.

        Args:
            comment: Activity data from Bitbucket

        Returns:
            Tuple of (file_path, line_number) - may contain None values
        """
        path = None
        line = None

        # Get comment data from activity
        comment_data = comment.get("comment", {})

        # Check if comment has anchor data (for inline comments)
        if "anchor" in comment_data:
            anchor = comment_data["anchor"]
            path = anchor.get("path")
            line = anchor.get("line")
            if path:
                return path, line

        # Check if commentAnchor exists (alternative location)
        if "commentAnchor" in comment:
            anchor = comment["commentAnchor"]
            if anchor:
                path = anchor.get("path")
                line = anchor.get("line")
                if path:
                    return path, line

        return None, None

    def resolve_comments(self, auto_confirm: bool = False) -> None:
        """
        Main method to display all comments for the current branch.

        Args:
            auto_confirm: If True, automatically display without confirmation prompts
        """
        try:
            branch_name = self._get_current_branch()
            print(f"Current branch: {branch_name}")

            if branch_name == "main":
                print(
                    "Warning: Already on main branch. Please checkout a different branch."
                )
                return

            print(f"\nSearching for OPEN PR from '{branch_name}' to 'main'...")
            pull_request = self._find_pull_request(branch_name)

            if not pull_request:
                print(f"No OPEN PR found for branch '{branch_name}' to 'main'")
                return

            pr_id = pull_request.get("id")
            if not pr_id:
                print("PR ID not found")
                return
            pr_title = pull_request.get("title")
            print(f"Found PR #{pr_id}: {pr_title}")

            print(f"\nFetching comments for PR #{pr_id}...")
            comments = self._get_pull_request_comments(pr_id)

            if not comments:
                print("No comments found")
                return

            print(f"Found {len(comments)} comment(s)")

            for i, activity in enumerate(comments, 1):
                print(f"\n{'=' * 60}")
                print(f"Comment #{i} of {len(comments)}")
                print(f"{'=' * 60}")

                file_path, line_number = self._extract_file_context(activity)
                comment_data = activity.get("comment", {})
                author = comment_data.get("author", {}).get(
                    "displayName",
                    activity.get("user", {}).get("displayName", "Unknown"),
                )

                print(f"Author: {author}")
                self._display_comment_summary(activity, file_path, line_number)

            print(f"\n{'=' * 60}")
            print(f"Summary")
            print(f"{'=' * 60}")
            print(f"Total comments: {len(comments)}")

        except Exception as e:
            print(f"Error: {e}", file=sys.stderr)
            sys.exit(1)


def main():
    import argparse

    parser = argparse.ArgumentParser(
        description="Display Bitbucket comments for OPEN (unmerged) PRs with context"
    )
    parser.add_argument(
        "--bitbucket-url",
        required=False,
        help="DataCenter Bitbucket base URL (e.g., https://bitbucket.example.com). Auto-detected from git origin if not provided.",
    )
    parser.add_argument(
        "--project-key",
        required=False,
        help="Project key (e.g., PROJ). Auto-detected from git origin if not provided.",
    )
    parser.add_argument(
        "--repo-slug",
        required=False,
        help="Repository slug (e.g., my-repo). Auto-detected from git origin if not provided.",
    )
    parser.add_argument(
        "--token",
        required=False,
        help="Personal access token. Uses TOKEN environment variable if not provided.",
    )
    args = parser.parse_args()

    # Check environment variable for token
    token = args.token or os.environ.get("TOKEN")
    if not token:
        print(
            "Error: TOKEN environment variable or --token argument is required",
            file=sys.stderr,
        )
        sys.exit(1)

    # Auto-detect Bitbucket configuration from git origin URL if not provided
    bitbucket_url = args.bitbucket_url
    project_key = args.project_key
    repo_slug = args.repo_slug

    if not (bitbucket_url and project_key and repo_slug):
        try:
            git_origin = subprocess.run(
                ["git", "config", "--get", "remote.origin.url"],
                capture_output=True,
                text=True,
                check=True,
            ).stdout.strip()

            import urllib.parse
            # Parse git origin URL to extract Bitbucket info
            # Expected formats:
            #   ssh://git@bitbucket.example.com:122/projects/PROJ/repos/my-repo.git
            #   ssh://git@bitbucket.example.com:122/users/~username/repos/my-repo.git
            #   ssh://git@bitbucket.example.com:122/~username/my-repo.git

            if not bitbucket_url and "bitbucket" in git_origin:
                # Extract base URL (https://bitbucket.example.com)
                parts = git_origin.split("@")
                if len(parts) > 1:
                    # Remove port and path from host
                    host_part = parts[1].split(":")[0] if ":" in parts[1] else parts[1]
                    host_part = host_part.split("/")[0]
                    bitbucket_url = f"https://{host_part}"

            if not project_key or not repo_slug:
                # Extract project key or user repo indicator
                if "/projects/" in git_origin and "/repos/" in git_origin:
                    # Format: /projects/PROJ/repos/my-repo.git
                    project_part = git_origin.split("/projects/")[1]
                    project_key = project_part.split("/repos/")[0]
                    if not repo_slug:
                        repo_part = git_origin.split("/repos/")[1]
                        repo_slug = repo_part.rstrip(".git")
                elif "/users/" in git_origin and "/repos/" in git_origin:
                    # Format: /users/~username/repos/my-repo.git
                    users_part = git_origin.split("/users/")[1]
                    project_key = "~" + users_part.split("/repos/")[0]
                    if not repo_slug:
                        repo_part = git_origin.split("/repos/")[1]
                        repo_slug = repo_part.rstrip(".git")
                elif git_origin.startswith("ssh://"):
                    # Format: ssh://git@host:port/~username/my-repo.git
                    path_part = urllib.parse.urlparse(git_origin).path.lstrip("/")
                    if path_part.startswith("~"):
                        parts = path_part.split("/")
                        if len(parts) >= 2:
                            project_key = parts[0] if not project_key else project_key
                            repo_slug = (
                                parts[1].rstrip(".git") if len(parts) > 1 else ""
                            )

        except subprocess.CalledProcessError:
            pass

    # Verify all required parameters are set
    if not bitbucket_url:
        print(
            "Error: Could not auto-detect Bitbucket URL. Use --bitbucket-url argument.",
            file=sys.stderr,
        )
        sys.exit(1)
    if not project_key:
        print(
            "Error: Could not auto-detect project key. Use --project-key argument.",
            file=sys.stderr,
        )
        sys.exit(1)
    if not repo_slug:
        print(
            "Error: Could not auto-detect repo slug. Use --repo-slug argument.",
            file=sys.stderr,
        )
        sys.exit(1)

    resolver = BitbucketCommentResolver(bitbucket_url, project_key, repo_slug, token)
    resolver.resolve_comments(auto_confirm=True)


if __name__ == "__main__":
    main()
