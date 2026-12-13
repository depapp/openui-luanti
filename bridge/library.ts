import { createLibrary, defineComponent, markReactive } from "@openuidev/lang-core";
import { z } from "zod/v4";

const reactive = <T extends z.ZodType>(s: T) => { markReactive(s as never); return s; };
const scalar = z.union([z.number(), z.string()]);
const none = null as never;

const Sign = defineComponent({ name: "Sign", description: "A wall sign with one or two short sentences.", props: z.object({ text: z.string() }), component: none });
const Alert = defineComponent({ name: "Alert", description: "A coloured banner with a beacon for a warning or a verdict.", props: z.object({ kind: z.enum(["info", "good", "warn", "bad"]), text: z.string() }), component: none });
const Stat = defineComponent({ name: "Stat", description: "One big number on a monolith.", props: z.object({ label: z.string(), value: scalar, unit: z.string().optional() }), component: none });
const Meter = defineComponent({ name: "Meter", description: "A progress bar of lamps, lit up to value out of max.", props: z.object({ label: z.string(), value: z.number(), max: z.number(), unit: z.string().optional() }), component: none });
const Tower = defineComponent({ name: "Tower", description: "One tower in a Towers chart.", props: z.object({ label: z.string(), value: z.number() }), component: none });
const Towers = defineComponent({ name: "Towers", description: "A bar chart built as block towers.", props: z.object({ title: z.string(), towers: z.array(Tower.ref), unit: z.string().optional() }), component: none });
const Table = defineComponent({ name: "Table", description: "A wall with a small table: at most 4 columns and 6 rows.", props: z.object({ title: z.string(), columns: z.array(z.string()), rows: z.array(z.array(scalar)) }), component: none });
const List = defineComponent({ name: "List", description: "A wall with a numbered list of up to 6 short lines.", props: z.object({ title: z.string(), items: z.array(z.string()) }), component: none });
const Plates = defineComponent({ name: "Plates", description: "A slider: a row of pressure plates; standing on one sets the number.", props: z.object({ label: z.string(), value: reactive(z.number()), min: z.number(), max: z.number(), step: z.number().optional(), unit: z.string().optional() }), component: none });
const Counter = defineComponent({ name: "Counter", description: "A stepper: a minus block and a plus block around a number.", props: z.object({ label: z.string(), value: reactive(z.number()), min: z.number().optional(), max: z.number().optional(), step: z.number().optional(), unit: z.string().optional() }), component: none });
const Lever = defineComponent({ name: "Lever", description: "A toggle: a lever the player flips.", props: z.object({ label: z.string(), value: reactive(z.boolean()) }), component: none });
const Option = defineComponent({ name: "Option", description: "One choice in a Pick.", props: z.object({ value: scalar, label: z.string() }), component: none });
const Pick = defineComponent({ name: "Pick", description: "A single choice: one pedestal per Option; punching one selects it.", props: z.object({ label: z.string(), value: reactive(scalar), options: z.array(Option.ref) }), component: none });
const Button = defineComponent({ name: "Button", description: "A block that, when punched, sends prompt back to you as a follow-up request.", props: z.object({ label: z.string(), prompt: z.string() }), component: none });
const leaf = z.union([Sign.ref, Alert.ref, Stat.ref, Meter.ref, Towers.ref, Table.ref, List.ref, Plates.ref, Counter.ref, Lever.ref, Pick.ref, Button.ref]);
const Section = defineComponent({ name: "Section", description: "A walled district with a title that groups 2 to 4 related items.", props: z.object({ title: z.string(), items: z.array(leaf) }), component: none });
const World = defineComponent({ name: "World", description: "The root: a plaza holding every structure.", props: z.object({ title: z.string(), items: z.array(z.union([leaf, Section.ref])) }), component: none });

export const library = createLibrary({ root: "World", components: [World, Section, Sign, Alert, Stat, Meter, Towers, Tower, Table, List, Plates, Counter, Lever, Pick, Option, Button] });
