claude_settings() { cat "$HOME/.claude/settings.json"; }

tasks_panel() {
  "$CONFIG/panels/25-tarefas" | sed 's/\x1b\[[0-9;]*m//g'
}

# A Claude Code session of the project in ~/api, with its task list.
claude_session() {
  local id="$1" sessions
  mkdir -p "$HOME/api"
  sessions="$HOME/.claude/projects/$(cd "$HOME/api" && pwd -P | sed 's/[^A-Za-z0-9]/-/g')"
  mkdir -p "$sessions" "$HOME/.claude/tasks/$id"
  : > "$sessions/$id.jsonl"
  printf 'api|~/api\n' > "$CONFIG/projects.conf"
}

claude_task() {
  printf '{\n  "id": "%s",\n  "subject": "%s",\n  "description": "the \\"status\\": \\"pending\\" text",\n  "status": "%s",\n  "blocks": []\n}\n' "$2" "$3" "$4" \
    > "$HOME/.claude/tasks/$1/$2.json"
}

test_tasks_panel_shows_the_open_tasks_of_the_newest_session() {
  mkdir -p "$HOME/.claude"
  install_workdeck >/dev/null || fail "install exited with an error"
  claude_session old
  claude_task old 1 "Tarefa antiga" pending
  touch -t 202001010000 "$HOME/.claude/projects"/*/old.jsonl
  claude_session new
  claude_task new 1 "Ler o código" completed
  claude_task new 2 "Escrever o teste" in_progress
  claude_task new 3 'Rodar \"tudo\"' pending
  output="$(tasks_panel)"
  assert_contains "$output" "api 1 de 3 feitas"
  assert_contains "$output" "▸ Escrever o teste"
  assert_contains "$output" '○ Rodar "tudo"'
  assert_not_contains "$output" "Ler o código" "a finished task"
  assert_not_contains "$output" "Tarefa antiga" "a task of an older session"
}

test_tasks_panel_counts_the_tasks_it_does_not_show() {
  mkdir -p "$HOME/.claude"
  install_workdeck >/dev/null || fail "install exited with an error"
  claude_session new
  for n in 1 2 3 4 5 6 7 8 9 10 11; do claude_task new "$n" "Passo $n" pending; done
  output="$(tasks_panel)"
  assert_contains "$output" "api 0 de 11 feitas"
  assert_contains "$output" "○ Passo 5"
  assert_not_contains "$output" "Passo 6" "the sixth open task"
  assert_not_contains "$output" "Passo 10" "a task out of order"
  assert_contains "$output" "mais 6"
}

test_tasks_panel_says_when_nothing_is_open() {
  mkdir -p "$HOME/.claude"
  install_workdeck >/dev/null || fail "install exited with an error"
  assert_equal "$(tasks_panel)" "nenhuma tarefa aberta" "without a session"
  claude_session new
  claude_task new 1 "Ler o código" completed
  assert_equal "$(tasks_panel)" "nenhuma tarefa aberta" "with every task finished"
}

test_tasks_panel_is_installed_only_for_claude_users() {
  install_workdeck >/dev/null || fail "install without Claude"
  assert "no task panel without Claude" test ! -e "$CONFIG/panels/25-tarefas"
  mkdir -p "$HOME/.claude"
  install_workdeck >/dev/null || fail "install with Claude"
  assert "the task panel is installed" test -x "$CONFIG/panels/25-tarefas"
  output="$("$CODE/bin/work-panel" --once | sed 's/\x1b\[[0-9;]*m//g')"
  assert_contains "$output" "Tarefas"
  assert_contains "$output" "Para pôr o seu no painel" "the hint for a panel of your own"
}

test_install_turns_on_the_claude_task_tools_and_uninstall_reverts() {
  mkdir -p "$HOME/.claude"
  printf '{\n  "theme": "dark"\n}\n' > "$HOME/.claude/settings.json"
  output="$(install_workdeck 2>&1)" || fail "install exited with an error"
  assert_contains "$output" "lista de tarefas do Claude: CLAUDE_CODE_ENABLE_TODO_TOOLS ligada em ~/.claude/settings.json"
  assert_contains "$(claude_settings)" "$(printf '"env": {\n    "CLAUDE_CODE_ENABLE_TODO_TOOLS": "1"\n  }')" "the variable in env"
  install_workdeck >/dev/null || fail "second install"
  assert_equal "$(grep -c CLAUDE_CODE_ENABLE_TODO_TOOLS "$HOME/.claude/settings.json")" 1 "the variable once"
  bash "$CODE/uninstall.sh" >/dev/null || fail "uninstall exited with an error"
  assert_equal "$(claude_settings)" "$(printf '{\n  "theme": "dark"\n}')" "settings as before"
}

test_install_keeps_the_rest_of_env_in_the_claude_settings() {
  mkdir -p "$HOME/.claude"
  printf '{\n  "env": {\n    "FOO": "bar"\n  },\n  "theme": "dark"\n}\n' > "$HOME/.claude/settings.json"
  install_workdeck >/dev/null || fail "install exited with an error"
  assert_contains "$(claude_settings)" "$(printf '"env": {\n    "FOO": "bar",\n    "CLAUDE_CODE_ENABLE_TODO_TOOLS": "1"\n  }')" "env with both variables"
  bash "$CODE/uninstall.sh" >/dev/null || fail "uninstall exited with an error"
  assert_equal "$(claude_settings)" "$(printf '{\n  "env": {\n    "FOO": "bar"\n  },\n  "theme": "dark"\n}')" "settings as before"
}

test_install_keeps_the_task_tools_choice_already_in_the_claude_settings() {
  mkdir -p "$HOME/.claude"
  printf '{"env":{"CLAUDE_CODE_ENABLE_TODO_TOOLS":"0"}}\n' > "$HOME/.claude/settings.json"
  output="$(install_workdeck 2>&1)" || fail "install exited with an error"
  assert_contains "$output" "CLAUDE_CODE_ENABLE_TODO_TOOLS já escolhida nas configurações do Claude, mantida"
  assert_contains "$(claude_settings)" '"env":{"CLAUDE_CODE_ENABLE_TODO_TOOLS":"0"}' "the user's choice"
  bash "$CODE/uninstall.sh" >/dev/null || fail "uninstall exited with an error"
  assert_contains "$(claude_settings)" '"env":{"CLAUDE_CODE_ENABLE_TODO_TOOLS":"0"}' "the user's choice after uninstall"
}
