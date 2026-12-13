import { spawn, type ChildProcess } from "node:child_process";
import { afterAll, beforeAll, expect, test } from "vitest";

const port = 8799;
const url = `http://127.0.0.1:${port}`;
let server: ChildProcess;

const post = (route: string, body: unknown) => fetch(url + route, { method: "POST", body: JSON.stringify(body) });
const tree = async () => (await fetch(url + "/tree")).json() as Promise<any>;
const settled = async () => {
  for (let i = 0; i < 100; i++) {
    const t = await tree();
    if (t.root && !t.streaming) return t;
    await new Promise((r) => setTimeout(r, 100));
  }
  throw new Error("stream never finished");
};
const item = (t: any, id: string) => t.root.props.items.find((i: any) => i.id === id);

beforeAll(async () => {
  server = spawn(process.execPath, ["--import", "tsx", "server.ts"], { env: { ...process.env, PORT: String(port), OPENUI_FIXTURE: "1" }, stdio: "pipe" });
  await new Promise<void>((resolve) => server.stdout!.on("data", (d) => String(d).includes("bridge on") && resolve()));
}, 30000);
afterAll(() => void server.kill());

test("streams a program into a growing tree", async () => {
  await post("/ask", { intent: "tokyo" });
  await new Promise((r) => setTimeout(r, 600));
  const early = await tree();
  expect(early.streaming).toBe(true);
  const done = await settled();
  expect(done.root.type).toBe("World");
  expect(done.root.props.items.map((i: any) => i.type)).toEqual(["Plates", "Plates", "Lever", "Towers", "Stat", "Sign"]);
  expect((early.root?.props.items ?? []).length).toBeLessThan(6);
}, 20000);

test("inputs carry their variable and outputs are evaluated", async () => {
  const t = await settled();
  expect(item(t, "days").props.value).toEqual({ var: "$days", value: 7 });
  expect(item(t, "total").props.value).toBe(1555);
  expect(item(t, "costs").props.towers.map((x: any) => x.props.value)).toEqual([910, 315, 330]);
});

test("setting a variable recalculates without a new generation", async () => {
  const before = await settled();
  await post("/set", { var: "$days", value: 4 });
  await post("/set", { var: "$rail", value: false });
  const t = await tree();
  expect(t.source).toBe(before.source);
  expect(item(t, "total").props.value).toBe(4 * 175 + 240);
  expect(item(t, "rail").props.value.value).toBe(false);
});

test("evaluates sections, choices and conditional props", async () => {
  await post("/ask", { intent: "pizza" });
  const t = await settled();
  expect(t.root.props.items.map((i: any) => i.type)).toEqual(["Counter", "Pick", "Section", "Alert", "Button"]);
  expect(item(t, "order").props.items.map((i: any) => i.type)).toEqual(["Stat", "Stat", "Meter"]);
  expect(item(t, "hunger").props.options.map((o: any) => o.props.value)).toEqual(["light", "normal", "big"]);
  await post("/set", { var: "$guests", value: 30 });
  expect(item(await tree(), "verdict").props.kind).toBe("warn");
}, 20000);

test("keeps table rows nested and unwraps grouped components", async () => {
  await post("/ask", { intent: "laptop" });
  const t = await settled();
  expect(item(t, "compare").props.rows).toEqual([["Air 13", "16 GB", 1099], ["Pro 14", "24 GB", 1999], ["ThinkPad T14", "32 GB", 1450]]);
  expect(t.root.props.items.map((i: any) => i.type)).toEqual(["Plates", "Table", "List", "Sign"]);
}, 20000);

test("rejects unknown routes and bad values", async () => {
  expect((await fetch(url + "/nope")).status).toBe(404);
  const before = await tree();
  await post("/set", { var: "$budget", value: { evil: true } });
  expect((await tree()).rev).toBe(before.rev);
});
