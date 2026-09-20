# AI Safety Guardrails & File Edit Permissions

This document defines the strict safety policies, guardrails, and file permission boundaries for AI agents (such as Antigravity and Claude Code) operating inside the `KHOZNA.COM` repository.

---

## 1. Core Safety Rules for AI Agents

To prevent accidental file modifications, broken builds, or unintended side-effects, AI agents must strictly follow these rules:

1. **Plan Before Editing**:
   - For any complex feature or refactoring task, the AI MUST first run the `/plan` workflow or create an **Implementation Plan** listing the *exact target files* to be modified.
   - The AI must NOT modify files outside the agreed scope.

2. **Scoped File Boundaries**:
   - **Allowed Application Code**: `lib/`, `admin_dashboard_web/`, `supabase/`, `khozna-mcp/`, `test/`, `assets/`, `docs/`.
   - **Protected System Files**: `pubspec.yaml`, `package.json`, `.env`, `supabase/migrations/` require explicit confirmation before structural edits.
   - **Strictly Read-Only / Auto-Generated**: `build/`, `node_modules/`, `.dart_tool/`, `.flutter-plugins`.

3. **No Unsanctioned Deletions**:
   - AI agents are strictly prohibited from deleting project source files without explicit human confirmation.

4. **Quality Gate Verification**:
   - After completing edits, the AI must verify that `flutter analyze` or relevant build checks pass without introducing new errors.

---

## 2. Recommended Guardrails Setup

### A. Using Hookify Rules
You can enforce strict pre-commit and pre-edit hooks using **Hookify**:
- Prevent editing `.env` or sensitive secret keys.
- Prevent destructive shell commands (like `git reset --hard` or deleting non-temp directories).

### B. Git Checkpoints
Always maintain clean git commits before letting AI attempt major refactors. If an AI makes an error:
```bash
# Instantly revert uncommitted AI edits:
git checkout .
git clean -fd
```

---

## 3. How to Work Safely with AI

| Practice | Purpose |
| :--- | :--- |
| **Always use `/plan`** | Forces AI to list all file edits *before* making any changes. |
| **Commit Often** | Keeps clean checkpoints so you can revert unwanted edits instantly. |
| **Use `.cursorrules` / `.agents/rules`** | Provides persistent behavioral constraints to AI. |
