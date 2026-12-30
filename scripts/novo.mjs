import { mkdirSync, writeFileSync } from "node:fs";

const name = process.argv[2];
if (!/^[a-z][a-z0-9]*(-[a-z0-9]+)*$/.test(name ?? "")) {
  throw new Error("Uso: npm run novo -- meu-cartao");
}
const pascal = name
  .split("-")
  .map((p) => p[0].toUpperCase() + p.slice(1))
  .join("");

const code = `interface ${pascal}Props {
  title: string
}

export function ${pascal}({ title }: ${pascal}Props) {
  return <div>{title}</div>
}
`;

mkdirSync("components", { recursive: true });
writeFileSync(`components/${name}.tsx`, code, { flag: "wx" });
