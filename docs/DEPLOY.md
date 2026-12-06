# Web preview deploy (Cloudflare Pages)

Project: `point-and-pray` on Cloudflare Pages. Each week deploys as a preview branch
alias, e.g. `https://week-00.point-and-pray.pages.dev/` (never the production branch
until the owner approves a release).

1. Export: `godot --headless --path . --export-release "Web" build/web/index.html`
   (no-threads template, so no COOP/COEP headers are needed and iOS Safari works).
2. Pages caps files at 25 MiB and `index.wasm` is ~38 MiB, so:
   `gzip -9 -c build/web/index.wasm > build/web/index.wasm.gz`, delete `index.wasm`,
   and paste `web/wasm_gz_loader.html` into `index.html` right before `<script src="index.js">`.
   The loader inflates the wasm in the browser (Safari 16.4+).
3. Direct-upload the folder to Pages with branch `week-NN`.
