import { describe, expect, test } from "bun:test"
import { Effect } from "effect"
import { ACPDirectories } from "../../src/acp/directories"

// Regression: an ACP client on a Windows host (e.g. a desktop bot spawning opencode
// inside WSL) sends the bot home as a Windows path; the session must map it onto the
// native filesystem instead of rejecting it as non-absolute.
describe("acp windows cwd mapping", () => {
  test.each([
    ["C:\\Users\\vsixer\\.orca\\bots\\hermes", "/mnt/c/Users/vsixer/.orca/bots/hermes"],
    ["C:/Users/vsixer/work", "/mnt/c/Users/vsixer/work"],
    ["z:\\Data\\proj", "/mnt/z/Data/proj"],
    ["C:\\", "/mnt/c/"],
  ])("maps drive path %p to %p", async (cwd, expected) => {
    const parsed = await ACPDirectories.parseCwd(cwd).pipe(ACPDirectoriesTest.runPromise)
    expect(parsed as string).toBe(expected)
  })

  test.each([
    ["\\\\wsl.localhost\\Ubuntu\\home\\vsixer\\work", "/home/vsixer/work"],
    ["\\\\wsl$\\Ubuntu\\home\\vsixer", "/home/vsixer"],
    ["//wsl.localhost/Ubuntu/home/vsixer", "/home/vsixer"],
  ])("maps UNC WSL path %p to %p", async (cwd, expected) => {
    const parsed = await ACPDirectories.parseCwd(cwd).pipe(ACPDirectoriesTest.runPromise)
    expect(parsed as string).toBe(expected)
  })

  test("keeps posix paths untouched", async () => {
    const parsed = await ACPDirectories.parseCwd("/home/vsixer/work").pipe(ACPDirectoriesTest.runPromise)
    expect(parsed as string).toBe("/home/vsixer/work")
  })

  test("still rejects relative cwd with the original spelling", async () => {
    const error = await ACPDirectories.parseCwd("workspace").pipe(ACPDirectoriesTest.flip).pipe(ACPDirectoriesTest.runPromise)
    expect(error).toMatchObject({ field: "cwd", message: "cwd must be an absolute path: workspace" })
  })
})

const ACPDirectoriesTest = {
  runPromise: Effect.runPromise,
  flip: Effect.flip,
}
