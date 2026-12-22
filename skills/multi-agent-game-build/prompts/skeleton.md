# Skeleton brief

One agent, strong builder at high effort, first agent of the build. The script stops if it fails. Its report is pasted (truncated, about 9000 characters) into every stream prompt.

```text
<COMMON preamble>

YOUR STREAM: skeleton
Create the whole tree of the file contract (DESIGN.md Part B) so that everything compiles before anyone fills it in.
0. Copy the reusable prototype sources listed in the reuse table into their new places and make them compile there.
   Copy the target stills into <repo>/<reference folder>/. After this step nothing depends on scratch folders.
1. Project and package manifests, build files (<package manifests, project generator spec, Makefile targets>), app
   configuration, an asset catalogue with placeholders. Secrets and signing identities come from the environment and
   are never written into a file.
2. Every public and internal signature in the shared vocabulary and per-file sections that does not exist yet:
   write it exactly, with a minimal stub body that compiles. No crash on launch paths: harmless empty behaviour.
   Mark each stub 'TODO(<stream name>)' with the stream that owns it. Where the document's shorthand is ambiguous,
   choose the obvious form and keep it consistent everywhere.
3. Every file of the tree exists, even if it only holds a stub.
4. Strictest language and concurrency settings the document asks for.
Verify: package builds and the copied tests (tests the document says will change may carry a clear TODO for their
stream), tool builds, project generation, and a generic <simulator/target> build. Report real results.
List every signature where you had to decide something, because all other builders depend on them.
```

## Why

- Streams compile against the skeleton, not against each other, so nine streams can start in the same minute.
- "No crash on launch paths" lets the review tool and the app shell run long before the play logic is real.
- `TODO(<stream>)` markers make ownership visible in the code itself.
- The decided-signature list is the one piece of information every stream needs and the document did not contain.

In the worked example the skeleton took 18 minutes and made every later stream possible.
