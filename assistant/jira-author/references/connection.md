# Connection, transitions and connector gotchas

Read from `jira-author` before the first Jira call of a session, and whenever a call returns something unexpected.

## Connection

Use the Jira connection and project the context file names. Check the project's issue-type metadata for the issue type name before creating rather than guessing it. An empty search result is not
evidence a ticket is absent until you know you are querying the right site.

## Transitions and connection gotchas

Look up transition ids with the issue's list of available transitions rather than guessing, unless the context file lists them.

The Jira connector can return an AWS WAF human-verification HTML page instead of JSON. That is not a permissions problem and not evidence the ticket is missing; retry once, then tell the user the
site is challenging the connector.
