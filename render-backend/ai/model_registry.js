"use strict";

const APPROVED_MODELS = Object.freeze({
  "gemini-2.5-flash": Object.freeze({
    id: "gemini-2.5-flash",
    provider: "google",
    tier: "balanced",
    supportsJson: true,
    maxOutputTokens: 4096,
    fallbackModel: "gemini-2.5-flash-lite",
  }),
  "gemini-2.5-flash-lite": Object.freeze({
    id: "gemini-2.5-flash-lite",
    provider: "google",
    tier: "fast",
    supportsJson: true,
    maxOutputTokens: 2048,
    fallbackModel: "gemini-2.0-flash",
  }),
  "gemini-2.5-pro": Object.freeze({
    id: "gemini-2.5-pro",
    provider: "google",
    tier: "reasoning",
    supportsJson: true,
    maxOutputTokens: 8192,
    fallbackModel: "gemini-2.5-flash",
  }),
  "gemini-2.0-flash": Object.freeze({
    id: "gemini-2.0-flash",
    provider: "google",
    tier: "fallback",
    supportsJson: true,
    maxOutputTokens: 2048,
    fallbackModel: null,
  }),
});

const TASK_CATEGORY_MODELS = Object.freeze({
  fast: "gemini-2.5-flash-lite",
  balanced: "gemini-2.5-flash",
  reasoning: "gemini-2.5-pro",
  forecasting: "gemini-2.5-pro",
  document: "gemini-2.5-flash",
  audit: "gemini-2.5-flash",
});

const LEGACY_MODEL_MIGRATIONS = Object.freeze({
  "gemini-3.5-flash-lite": "gemini-2.5-flash-lite",
  "gemini-3.5-pro": "gemini-2.5-pro",
});

const ALLOWED_AI_MODELS = new Set(Object.keys(APPROVED_MODELS));
const DEFAULT_MODEL = "gemini-2.5-flash";

function normalizeTenantAllowedModels(rawModels) {
  if (!Array.isArray(rawModels)) {
    return Array.from(ALLOWED_AI_MODELS);
  }
  const migrated = rawModels
    .map((m) => String(m || "").trim())
    .filter(Boolean)
    .map((m) => LEGACY_MODEL_MIGRATIONS[m] || m)
    .filter((m) => ALLOWED_AI_MODELS.has(m));
  return Array.from(new Set(migrated));
}

function validateModel(requestedModel, tenantAllowedModels = null) {
  const clean = String(requestedModel || DEFAULT_MODEL).trim() || DEFAULT_MODEL;
  if (!ALLOWED_AI_MODELS.has(clean)) {
    return {
      ok: false,
      status: 400,
      code: "AI_MODEL_UNSUPPORTED",
      error: `Disallowed AI model: ${clean}`,
      model: clean,
    };
  }
  if (Array.isArray(tenantAllowedModels)) {
    const normalizedTenantModels = normalizeTenantAllowedModels(tenantAllowedModels);
    if (normalizedTenantModels.length === 0 || !normalizedTenantModels.includes(clean)) {
      return {
        ok: false,
        status: 403,
        code: "AI_MODEL_FORBIDDEN_FOR_TENANT",
        error: `Model ${clean} is not enabled for this workspace policy`,
        model: clean,
      };
    }
  }
  return {
    ok: true,
    model: clean,
    meta: APPROVED_MODELS[clean],
  };
}

function getModelForTask(taskCategory = "balanced") {
  const key = String(taskCategory || "balanced").trim().toLowerCase();
  return TASK_CATEGORY_MODELS[key] || DEFAULT_MODEL;
}

function getPublicRegistryMetadata() {
  return {
    defaultModel: DEFAULT_MODEL,
    models: Array.from(ALLOWED_AI_MODELS),
    taskCategories: { ...TASK_CATEGORY_MODELS },
  };
}

module.exports = {
  APPROVED_MODELS,
  ALLOWED_AI_MODELS,
  DEFAULT_MODEL,
  TASK_CATEGORY_MODELS,
  LEGACY_MODEL_MIGRATIONS,
  normalizeTenantAllowedModels,
  validateModel,
  getModelForTask,
  getPublicRegistryMetadata,
};
