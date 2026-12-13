import { createServer } from "node:http";
import OpenAI from "openai";
import { createStreamingParser, createStore, evaluateRoot, generateSystemPrompt, mergeStatements, type ElementNode } from "@openuidev/lang-core";
import { library } from "./library";
import { EXAMPLES, INSTRUCTIONS } from "./prompt";

const port = Number(process.env.PORT ?? 8790);
const schema = library.toJSONSchema();

interface Session { parser: ReturnType<typeof createStreamingParser>; store: ReturnType<typeof createStore>; streaming: boolean; error?: string; source: string; abort: AbortController }
let session: Session | null = null;
let rev = 0;

const isNode = (x: unknown): boolean => Array.isArray(x) ? x.some(isNode) : !!x && typeof x === "object" && (x as { type?: unknown }).type === "element";
const flatNodes = (x: unknown[]): unknown[] => x.flatMap((y) => (Array.isArray(y) ? flatNodes(y) : [y]));

/** Reactive props become { value, var } so the game knows which $variable a block writes. */
function plain(v: unknown, s: Session): unknown {
  if (Array.isArray(v)) {
    // A list of components may arrive nested (the model grouped them); table rows must stay nested.
    const flat = v.flatMap((x) => (Array.isArray(x) && x.some(isNode) ? flatNodes(x) : [x]));
    return flat.filter((x) => x != null).map((x) => plain(x, s));
  }
  if (v && typeof v === "object") {
    const o = v as Record<string, unknown>;
    if (o.__reactive === "assign") return { var: o.target, value: s.store.get(o.target as string) ?? null };
    if (o.type === "element") {
      const e = o as unknown as ElementNode;
      return { id: e.componentId ?? e.statementId ?? "", type: e.typeName, partial: e.partial, props: plain(e.props, s) };
    }
    return Object.fromEntries(Object.entries(o).map(([k, x]) => [k, plain(x, s)]));
  }
  return v;
}

function tree() {
  if (!session) return { rev, streaming: false, root: null };
  const s = session;
  const result = s.parser.getResult(!s.streaming);
  s.store.initialize(result.stateDeclarations, {});
  let root: unknown = null;
  try {
    root = plain(evaluateRoot(result, { ctx: { getState: (n) => s.store.get(n), resolveRef: () => null }, library, store: s.store, errors: [] }), s);
  } catch {}
  return { rev, streaming: s.streaming, error: s.error, source: s.source, root };
}

const clean = (t: string) => t.replace(/^```\w*\n?/gm, "").replace(/```\s*$/g, "");

async function* fixture(intent: string): AsyncGenerator<string> {
  const pick = EXAMPLES.find((e) => intent && e.split("\n")[0].toLowerCase().includes(intent.toLowerCase())) ?? EXAMPLES[0];
  const text = pick.split("\n").slice(1).join("\n");
  for (let i = 0; i < text.length; i += 6) { await new Promise((r) => setTimeout(r, 40)); yield text.slice(i, i + 6); }
}

async function* gateway(user: string, signal: AbortSignal): AsyncGenerator<string> {
  const client = new OpenAI({ apiKey: process.env.THESYS_API_KEY, baseURL: process.env.OPENUI_BASE_URL ?? "https://api.thesys.dev/v1" });
  const system = generateSystemPrompt({ library: { ...library.toSpec(), schema } as never, promptOptions: { examples: EXAMPLES, bindings: true, editMode: true }, instructions: INSTRUCTIONS });
  const completion = await client.chat.completions.create(
    { model: process.env.OPENUI_MODEL ?? "google/gemini-3.6-flash-free", messages: [{ role: "system", content: system }, { role: "user", content: user }], stream: true },
    { signal },
  );
  for await (const chunk of completion) { const t = chunk.choices[0]?.delta?.content; if (t) yield t; }
}

async function ask(intent: string, change: boolean) {
  const prev = session;
  prev?.abort.abort();
  const base = change && prev?.source.trim() ? prev.source : "";
  const s: Session = { parser: createStreamingParser(schema), store: base ? prev!.store : createStore(), streaming: true, source: base, abort: new AbortController() };
  if (base) s.parser.set(base);
  session = s; rev++;
  const state = base ? Object.entries(s.store.getSnapshot()).map(([k, v]) => `${k} = ${JSON.stringify(v)}`) : [];
  const user = base
    ? ["Current program:", base.trim(), "", ...(state.length ? ["Values the player has set:", ...state, ""] : []), `User: ${intent}`].join("\n")
    : `User: ${intent}`;
  let fresh = "";
  try {
    const stream = process.env.OPENUI_FIXTURE || !process.env.THESYS_API_KEY ? fixture(intent) : gateway(user, s.abort.signal);
    for await (const text of stream) {
      if (session !== s) return;
      fresh += text;
      s.source = base ? mergeStatements(base, clean(fresh)) : clean(fresh);
      s.parser.set(s.source); rev++;
    }
  } catch (e) {
    if (session === s) s.error = e instanceof Error ? e.message : "Generation failed";
  } finally {
    if (session === s) { s.streaming = false; rev++; }
  }
}

const body = async (req: import("node:http").IncomingMessage) => {
  let raw = ""; for await (const c of req) { raw += c; if (raw.length > 16384) throw new Error("too large"); }
  return JSON.parse(raw || "{}");
};

createServer(async (req, res) => {
  const send = (code: number, data: unknown) => res.writeHead(code, { "Content-Type": "application/json" }).end(JSON.stringify(data));
  try {
    if (req.method === "GET" && req.url?.startsWith("/tree")) return send(200, tree());
    if (req.method === "POST" && req.url === "/ask") { const b = await body(req); void ask(String(b.intent ?? "").slice(0, 400), b.change === true); return send(200, { ok: true }); }
    if (req.method === "POST" && req.url === "/set") {
      const b = await body(req);
      if (session && typeof b.var === "string" && ["number", "boolean", "string"].includes(typeof b.value)) { session.store.set(b.var, b.value); rev++; }
      return send(200, { ok: true });
    }
    send(404, { error: "not found" });
  } catch (e) { send(400, { error: String(e) }); }
}).listen(port, "127.0.0.1", () => console.log(`bridge on http://127.0.0.1:${port}`));
