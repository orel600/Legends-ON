# ניר: מתחילים כאן

כל מה שצריך כדי להצטרף לעבודה. (מעודכן: 13.11.2026)

## 1. מה לקרוא

- `docs/concept/options-v1-for-nir.md`: שלוש אפשרויות למשחק. אתה ואוראל בוחרים ביחד אחת מהן, ועונים על שתי השאלות שבסוף.
- `docs/project-state.md`: מה כבר נעשה ומה פתוח (הרשומות העליונות).
- `CLAUDE.md`: הכללים שה-Claude שלך צריך לעבוד לפיהם.

## 2. כלי הבנייה (קודם כל): תדביק ל-Claude שלך את הטקסט הזה

(בלי זה אי אפשר לבנות את המשחק. הוא ישאל אותך לפני כל התקנה.)

```
Set up the roblox-game dev toolchain in my clone of github.com/orel600/roblox-game, matching Orel's machine. Ask me before every install step and show the exact command first. Use the versions pinned in rokit.toml exactly; do not upgrade anything.

1. Update the repo: git pull on main.
2. Install Rokit (toolchain manager) if missing, following the official steps at github.com/rojo-rbx/rokit. Open a NEW terminal afterward so rokit is on PATH.
3. From the repo folder run: rokit install. It installs rojo 7.7.1, StyLua 2.6.0 and selene 0.32.0 from rokit.toml. Confirm rojo --version, stylua --version and selene --version work (if not found, open a fresh terminal).
4. VS Code: install the extensions "Luau Language Server" (JohnnyMorganz.luau-lsp) and "StyLua" (JohnnyMorganz.stylua). If VS Code says "Rojo not found", first restart VS Code. If it still fails, add "luau-lsp.sourcemap.rojoPath" with MY rojo path (usually ~/.rokit/bin/rojo.exe) to .vscode/settings.json, and never commit that line: it is machine-specific.
5. Build check: rojo build -o roblox-game.rbxl (it is git-ignored). It must succeed with no errors.
6. Before any commit (CLAUDE.md rule 6): stylua src, then stylua --check src and selene src must be clean.
7. Report back: tool versions, whether the build succeeded, and any step that failed. Do not push or commit anything.
```

## 3. כלי עזר ל-Claude: תדביק ל-Claude שלך את הטקסט הזה

(באנגלית, כי Claude קורא אותו. הוא ישאל אותך לפני כל התקנה.)

```
Set up two tools in my clone of github.com/orel600/roblox-game, matching Orel's setup. Ask me before every install step and show me what you will run.

1. Update the repo: git pull on main.

2. find-skills (already in the repo, nothing to install):
   - It lives in .claude/skills/find-skills/SKILL.md, with skills-lock.json (source vercel-labs/skills, copy mode).
   - Restart Claude Code in the repo folder and confirm "find-skills" shows in the skills list.
   - Rule (CLAUDE.md rule 12): find-skills only searches and proposes. Installing any other skill needs my approval after its content is reviewed. Never use its -g -y global-install example.

3. Serena 2.1.0 (read-only code navigation for Luau):
   - Install with uv (install uv first if missing; Python 3.12). Check the exact package name and install command on Serena's official GitHub (oraios/serena) before installing.
   - The project config is already in the repo: .serena/project.yml (language_servers: luau, read_only: true).
   - In ~/.serena/serena_config.yml (back it up first), set:
     excluded_tools: [create_text_file, replace_content, replace_in_files, replace_symbol_body, insert_after_symbol, insert_before_symbol, rename_symbol, safe_delete_symbol, write_memory, delete_memory, rename_memory, edit_memory, execute_shell_command, onboarding]
   - Register it as a local-scope MCP server, from the repo folder (use my real paths):
     claude mcp add serena -s local -- <path-to>\serena.exe start-mcp-server --context claude-code --project "<repo-path>" --open-web-dashboard false
   - Restart Claude Code, run "claude mcp get serena" and confirm "Connected". Then use Serena's find_symbol on something in src/ to confirm the Luau index works.
   - Windows note: if Smart App Control blocks serena.exe ("Failed to connect"), stop and tell me. Do not work around it.

4. Report back: what was installed, versions, and whether both tools work. Do not push or commit anything.
```

## 4. איך עובדים ביחד

- אתה עובד על ענף משלך ועל מקום פיתוח (dev place) משלך ב-Roblox. לא עובדים ישירות על main.
- איך מאחדים את העבודה שלנו ב-GitHub עוד לא הוחלט. אוראל וניר יחליטו ביחד.
