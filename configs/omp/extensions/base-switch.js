// One-command base switch for OMP: /openai-base and /google-base.
//
// Why this exists: OMP has no extension API to apply a whole modelPreset to a
// live session (ctx.agent is a plain descriptor; ctx.reload() re-reads config
// but does NOT re-apply the preset to the running session — verified
// 2026-12-22). What does work live is pi.setModel(model) (applies from the
// next turn) + pi.setThinkingLevel(level).
//
// So each command does two things:
//   1. Switches the session's default model live via pi.setModel(), so the
//      very next turn already runs on the new base's lead model.
//   2. Prefills the editor with the builtin `/modelpreset switch <name>` —
//      press Enter to apply the preset to ALL roles (task/smol/plan/...) in
//      this session. The preset itself lives in configs/omp/config.yml
//      (modelPresets.openai-base / modelPresets.google-base) and can always
//      be selected from launch with `omp --preset <name>`.
//
// Rate-limit prompt: native OMP fallback walks retry.fallbackChains
// automatically and has no "ask first" step. Terra is not in the chain.
// When a turn ENDS in a rate-limit error on Ember (chain exhausted), this
// extension asks (TUI only) whether to switch the default model to
// GPT-6.1 Terra. Declining leaves the session untouched.
//
// Synced to ~/.omp/agent/extensions/ by scripts/sync-configs.sh and loaded
// via the extensions list in configs/omp/settings.json.

const BASES = {
  "openai-base": {
    label: "OpenAI base (GPT-6.2 Sol lead)",
    provider: "9router",
    id: "cx/gpt-6.2-sol",
    thinking: "high",
  },
  "google-base": {
    label: "Google base (Gemini Helium lead)",
    provider: "antigravity-cli",
    id: "gemini-helium",
    thinking: "xhigh",
  },
};

const TERRA = { provider: "9router", id: "cx/gpt-6.1-terra", thinking: "high" };

function setThinking(pi, level) {
  try {
    pi.setThinkingLevel(level);
  } catch {
    // Level unsupported for this model — keep the current one.
  }
}

async function switchBase(pi, ctx, name) {
  const base = BASES[name];
  const model = ctx.modelRegistry.find(base.provider, base.id);
  if (model) {
    const ok = await pi.setModel(model);
    if (ok) {
      setThinking(pi, base.thinking);
      ctx.ui.notify(
        `${base.label} active from next turn. Press Enter to apply the full ${name} preset to all roles.`,
        "info",
      );
    } else {
      ctx.ui.notify(`setModel refused ${base.provider}/${base.id}; preset switch prefilled instead.`, "warning");
    }
  } else {
    ctx.ui.notify(
      `${base.label} not in registry (empty roster? runStep: omp models ${base.provider}). Prefilled preset switch.`,
      "warning",
    );
  }
  try {
    ctx.ui.setEditorText(`/modelpreset switch ${name}`);
  } catch {
    // No editor surface (print mode) — launch with --preset instead.
  }
}

function lastErrorMessage(event) {
  const messages = (event && event.messages) || [];
  for (let i = messages.length - 1; i >= 0; i--) {
    const m = messages[i];
    const err = m && (m.errorMessage || (m.error && m.error.message));
    if (err) return { err: String(err), modelId: typeof m.model === "string" ? m.model : m.model?.id || "" };
  }
  // Some builds put the final message directly on the event.
  const m = event && (event.message || event.error);
  return { err: m ? String(m.errorMessage || m.error || "") : "", modelId: (m && m.model && m.model.id) || "" };
}

async function promptTerraOnEmberRateLimit(pi, ctx, event) {
  try {
    if (!ctx.hasUI || typeof ctx.ui.confirm !== "function") return;
    const { err, modelId } = lastErrorMessage(event);
    if (!err || !modelId.includes("muse-ember")) return;
    if (!/RESOURCE_EXHAUSTED|rate.?limit|\b429\b/i.test(err)) return;
    const yes = await ctx.ui.confirm(
      "Ember rate-limited",
      "Chain exhausted on the free Ember model. Switch default model to GPT-6.1 Terra?",
    );
    if (!yes) return;
    const terra = ctx.modelRegistry.find(TERRA.provider, TERRA.id);
    if (terra && (await pi.setModel(terra))) {
      setThinking(pi, TERRA.thinking);
      ctx.ui.notify("GPT-6.1 Terra active from next turn.", "info");
    }
  } catch {
    // A failed prompt must never break the session.
  }
}

export default function (pi) {
  for (const name of Object.keys(BASES)) {
    pi.registerCommand(name, {
      description: `Switch to ${BASES[name].label}: live default model + prefill full preset switch`,
      handler: (_args, ctx) => switchBase(pi, ctx, name),
    });
  }
  pi.on("agent_end", (event, ctx) => promptTerraOnEmberRateLimit(pi, ctx, event));
}
