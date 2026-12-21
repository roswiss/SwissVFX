import { readFileSync } from "node:fs";
import { LuauState } from "luau-web";

const vm = await LuauState.createAsync();
const read = path => readFileSync(new URL(path, import.meta.url), "utf8");
try {
  const plugins = ["SwissLoop", "SwissVFX"].map(name => {
    const src = read("../plugins/" + name + ".lua");
    vm.loadstring(src, name, true);
    return "local function load" + name + "()\n" + src + "\nend\n";
  });
  vm.loadstring(read("../examples/Pulse.luau"), "Pulse", true);
  const code = [read("studio-stub.luau"), ...plugins, "local function demo()\n" + read("../examples/Pulse.luau") + "\nend", read("exercise.luau")].join("\n");
  await vm.loadstring(code, "editor-test", true)();
  console.log("Passed editor lifecycle, native clips and IDs without Moon Animator, track validation, budget and sample checks.");
} finally {
  vm.destroy();
}
