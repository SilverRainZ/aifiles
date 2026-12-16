=======
aifiles
=======

Shared instructions, agent definitions, skills and prompt templates for AI agents.
This repository is maintained as the ``agents/`` submodule of `dotfiles`_.
Application configuration, extensions, user commands and deployment belong to
dotfiles, not this repository.

Layout
======

========================== =====================================================
Path                       Contents
========================== =====================================================
``AGENTS.md``              Shared instructions used by multiple coding agents
``agents/``                Agent definitions, including pragmatic-oneshot
``skills/``                Own skills with their scripts, resources and tests
``skill-lock.json``        Manifest of third-party skills installed with npx
``prompts/pi/``            Pi prompt templates
``prompts/opencode/``      OpenCode commands, also used by Mimocode
========================== =====================================================

Agent definitions
=================

- `pragmatic-oneshot <agents/pragmatic-oneshot.md>`_: pragmatic terminal task
  executor.

Own skills
==========

- `aur-to-archlinuxcn <skills/aur-to-archlinuxcn/SKILL.md>`_: add an AUR package
  to archlinuxcn.
- `clean-comments <skills/clean-comments/SKILL.md>`_: remove redundant or
  overlong comments from the current changes without committing them.
- `disk-cleanup <skills/disk-cleanup/SKILL.md>`_: inspect disk usage and clean
  user-approved items through separate Nushell passes.
- `general-git-commit <skills/general-git-commit/SKILL.md>`_: fallback Git commit
  workflow when no more specific commit skill applies.
- `grill-me <skills/grill-me/SKILL.md>`_: interview the user to stress-test a
  plan or design.
- `mcap-merge <skills/mcap-merge/SKILL.md>`_: merge MCAP recordings by log time
  with schema and channel compatibility checks.
- `model-co-authors <skills/model-co-authors/SKILL.md>`_: model-specific
  co-author information for commit workflows.
- `proxy <skills/proxy/SKILL.md>`_: choose mirrors or the local proxy for slow
  or failing network access.
- `sphinxnotes-changelog <skills/sphinxnotes-changelog/SKILL.md>`_: maintain
  changelogs for sphinxnotes projects.
- `sphinxnotes-release <skills/sphinxnotes-release/SKILL.md>`_: release
  sphinxnotes projects.
- `sphinxnotes-template-update <skills/sphinxnotes-template-update/SKILL.md>`_:
  update projects from the sphinxnotes cookiecutter template.
- `tmux-preview <skills/tmux-preview/SKILL.md>`_: preview files and deliverables
  in tmux panes using ``la-print``.

Prompt templates
================

Pi
--

- `/ap <prompts/pi/ap.md>`_: approval limited to the current operation.
- `/ask <prompts/pi/ask.md>`_: research or answer without implementing changes.
- `/status <prompts/pi/status.md>`_: report progress, blockers and next steps.
- `/wt <prompts/pi/wt.md>`_: start a task in a new Git worktree.

OpenCode and Mimocode
---------------------

- `/commit <prompts/opencode/commit.md>`_: commit the current changes.
- `/pr <prompts/opencode/pr.md>`_: create a pull request.
- `/push <prompts/opencode/push.md>`_: push to the remote.

Dotfiles exposes these templates through relative links at
``config/pi/prompts`` and ``config/opencode/commands``. Mimocode reuses the
OpenCode commands.

Deployment
==========

Clone dotfiles with its submodule and run its deployment script::

    git clone --recurse-submodules git@github.com:SilverRainZ/dotfiles.git
    cd dotfiles
    ./deploy.sh

For an existing checkout, initialize the pinned submodule first::

    git submodule update --init --recursive

There is no separate deployment script in aifiles. Do not copy installed
third-party skills, credentials, session data, dependencies or caches here.
Only their manifest is tracked; installation is a separate, explicit operation.

Maintenance
===========

Edit these files inside ``dotfiles/agents/``. Commit the aifiles changes first,
then update the submodule pointer in dotfiles. Ensure that the aifiles commit is
available on its remote before publishing the parent commit. Updating or
running dotfiles deployment does not automatically follow the latest remote
commit.

A standalone checkout such as ``~/git/aifiles`` is independent of the submodule
working tree. Use ordinary Git synchronization to move commits between them;
uncommitted changes are not shared.

Migration history
=================

This repository was previously merged into dotfiles. The shared assets have
been brought back without rewriting either repository's history. The migration
uses the dotfiles working tree based on commit
``01f1212`` and includes its uncommitted shared instructions and new skills.
The canonical remote repository is ``SilverRainZ/aifiles``; the former
``SilverRainZ/prompts`` URL redirects there.

.. _dotfiles: https://github.com/SilverRainZ/dotfiles
