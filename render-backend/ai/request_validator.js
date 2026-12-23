"use strict";

const MAX_PROMPT_CHARS = 12000;
const MAX_SYSTEM_CHARS = 8000;
const MAX_AGGREGATE_CHARS = 32000;
const MAX_HISTORY_TURNS = 20;
const ALLOWED_ROLES = new Set(["user", "model"]);

function validateAiPayload({ prompt, contents, systemInstruction } = {}) {
  const normalizedPrompt = typeof prompt === "string" ? prompt.trim() : "";
  const normalizedSystem = typeof systemInstruction === "string" ? systemInstruction.trim() : "";

  if (normalizedPrompt.length > MAX_PROMPT_CHARS || normalizedSystem.length > MAX_SYSTEM_CHARS) {
    return {
      ok: false,
      status: 400,
      code: "AI_PAYLOAD_TOO_LARGE",
      error: "AI payload exceeds maximum allowed size",
    };
  }

  const hasContents = Array.isArray(contents) && contents.length > 0;
  if (contents !== undefined && contents !== null && !Array.isArray(contents)) {
    return {
      ok: false,
      status: 400,
      code: "AI_INVALID_CONTENTS",
      error: "Conversation contents must be an array",
    };
  }

  if (!normalizedPrompt && !hasContents) {
    return {
      ok: false,
      status: 400,
      code: "AI_EMPTY_PROMPT",
      error: "Prompt or contents is required",
    };
  }

  let aggregateChars = normalizedPrompt.length + normalizedSystem.length;
  const sanitizedContents = [];

  if (hasContents) {
    if (contents.length > MAX_HISTORY_TURNS * 2) {
      return {
        ok: false,
        status: 400,
        code: "AI_HISTORY_TOO_LONG",
        error: "Conversation history exceeds maximum turn limit",
      };
    }
    const bounded = contents.slice(-MAX_HISTORY_TURNS);
    for (const turn of bounded) {
      if (!turn || typeof turn !== "object") {
        return {
          ok: false,
          status: 400,
          code: "AI_MALFORMED_TURN",
          error: "Malformed conversation turn",
        };
      }
      const role = String(turn.role || "").trim().toLowerCase();
      if (!ALLOWED_ROLES.has(role)) {
        return {
          ok: false,
          status: 400,
          code: "AI_INVALID_TURN_ROLE",
          error: `Unsupported conversation role: ${role || "missing"}`,
        };
      }
      if (!Array.isArray(turn.parts) || turn.parts.length === 0) {
        return {
          ok: false,
          status: 400,
          code: "AI_MALFORMED_PARTS",
          error: "Conversation turn parts must be a non-empty array",
        };
      }
      const cleanParts = [];
      for (const part of turn.parts) {
        if (!part || typeof part !== "object" || typeof part.text !== "string") {
          return {
            ok: false,
            status: 400,
            code: "AI_INVALID_PART_TYPE",
            error: "Only text content parts are supported",
          };
        }
        const partText = part.text.trim();
        if (!partText) continue;
        aggregateChars += partText.length;
        if (aggregateChars > MAX_AGGREGATE_CHARS) {
          return {
            ok: false,
            status: 400,
            code: "AI_AGGREGATE_LIMIT_EXCEEDED",
            error: "Aggregate conversation payload exceeds maximum allowed size",
          };
        }
        cleanParts.push({ text: partText });
      }
      if (cleanParts.length > 0) {
        sanitizedContents.push({ role, parts: cleanParts });
      }
    }
    if (sanitizedContents.length === 0 && !normalizedPrompt) {
      return {
        ok: false,
        status: 400,
        code: "AI_EMPTY_PROMPT",
        error: "Conversation contains no usable text",
      };
    }
  }

  return {
    ok: true,
    normalizedPrompt,
    normalizedSystem,
    upstreamContents:
      sanitizedContents.length > 0
        ? sanitizedContents
        : [{ role: "user", parts: [{ text: normalizedPrompt }] }],
  };
}

module.exports = {
  MAX_PROMPT_CHARS,
  MAX_SYSTEM_CHARS,
  MAX_AGGREGATE_CHARS,
  MAX_HISTORY_TURNS,
  ALLOWED_ROLES,
  validateAiPayload,
};
