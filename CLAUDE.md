<!--
  TEMPLATE — copy this to a project's ./CLAUDE.md (or ./.claude/CLAUDE.md).
  The two @import lines pull in the shared standards by absolute path.

  ONE-TIME APPROVAL: ~Standards is outside each project's directory, so the
  first Claude Code session after you add these imports shows an "external
  imports" approval dialog listing the two files — accept it. It appears once
  per project. (Ref: code.claude.com/docs/en/memory → "Import additional files".)

  PRECEDENCE: imports are expanded where the @ lines sit (top), so the central
  standards load first and the project-specific sections below are read last.
  A project section may TIGHTEN a central rule; it must never silently loosen
  one. If a project truly needs to contradict a central rule, change the central
  rule instead — raise it, don't fork.

  These HTML comments are stripped before the file enters Claude's context, so
  they cost no tokens. Rename the heading and fill the two sections; delete the
  stub lines you don't use.
-->

# SCADEditor

@/Users/hasanedain/Developer/NPCDevelopment/~Standards/Engineering.md
@/Users/hasanedain/Developer/NPCDevelopment/~Standards/Swift.md
@/Users/hasanedain/Developer/NPCDevelopment/~Standards/Interaction.md
<!-- Release recipe: keep for anything that may ship to the App Store; delete for demos and tools that never will. -->
@/Users/hasanedain/Developer/NPCDevelopment/~Standards/Recipes/Release.md

## Project-specific engineering

@ENGINEERING_LOCAL.md

## Project-specific interaction

<!-- Collaboration notes unique to THIS project. -->
