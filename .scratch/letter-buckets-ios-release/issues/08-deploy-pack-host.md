# 08: Deploy the EN/IT world 2–3 pack host

**What to build:** The 12 EN/IT packs are served live from Cloudflare Pages `letter-buckets-packs` at `https://packs.letter-buckets.aiu-media.com/v1`, with working manifests and byte-identical assets.

**Blocked by:** 07 (rebuilt packs) — done.

**Status:** done

- [x] Pages project `letter-buckets-packs` created and the 12 EN/IT packs deployed (4,812 files).
- [x] Custom domain `packs.letter-buckets.aiu-media.com` attached; CNAME `packs.letter-buckets` → `letter-buckets-packs.pages.dev` (Proxied) added from the Cloudflare dashboard.
- [x] Live `manifest.json` returns 200 (400 files) and a live asset checksum matches the local pack.
- [x] Only en/it packs are live; no RO/DE/RU packs; no secrets in logs or tree.
