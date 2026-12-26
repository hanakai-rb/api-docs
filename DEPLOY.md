# Deploying the API docs

The API docs are served at `https://hanakai.org/api`. This file says how they are deployed, what each secret is for, how to roll back, and what to update from time to time.

## How the docs are deployed

- **Two Netlify sites.** The main site (`hanakai.org`, repo `hanakai-rb/site`) and the docs site (this repo). The docs site publishes `build/`. GitHub Actions builds it, and deploys it with the Netlify CLI. The docs site has no custom domain.
- **The proxy.** The main site's `_redirects` sends `/api/*` to the same path on the docs site's `*.netlify.app` address, as a 200 rewrite. The browser stays on `hanakai.org`. The site's `API_DOCS_ORIGIN` variable holds that address.
- **The site kit.** The main site's header, footer, CSS, JS, fonts, logos and project list, and the links from its guides to the API docs (`guides.json`). When a push to the site's `main` changes the kit, the site's CI commits it to the `site-kit` branch of `hanakai-rb/site`. That branch holds only the kit's files, one commit for each kit. Each docs build makes a new shallow clone of it.
- **Builds.** `.github/workflows/build.yml` builds and deploys on a push to `main`, once a week, and with the "Run workflow" button. Two more triggers start it in the same way as that button, with a `reason` and a `detail`. These inputs only name the run and the Netlify deploy:
  - `gem-released`: release-machine, after it publishes a gem.
  - `new-site-kit`: the site kit check, when the site publishes a new kit.
- **The site kit check.** Each build writes the SHA of its kit's commit to `/api/site-kit.txt`. Once a day, at 06:47 UTC, `.github/workflows/site-kit-check.yml` reads that file from the docs site and compares it with the head of the `site-kit` branch. When they differ, it starts a build. The site does not know about this repo.
  - The check starts at most one build for each kit commit. If that build fails, the check prints a warning with a link to it, each day, and does not build again. Fix the cause, then start a build with the "Run workflow" button.
  - A new kit commit always gets its own build.
  - For an urgent design change, do not wait for the check. Start a build with the "Run workflow" button.

## Secrets and variables

In this repo:

- `NETLIFY_AUTH_TOKEN` (secret): a Netlify personal access token, for the deploy (Netlify: User settings → Applications → Personal access tokens).
- `NETLIFY_SITE_ID` (secret): the docs site's Site ID (Netlify: the docs site → Site configuration → Site details).
- `NETLIFY_SITE_URL` (variable): the docs site's address, `https://<name>.netlify.app`. The site kit check reads `site-kit.txt` from there. Without it, the check only prints a warning.

In other repos:

- `API_DOCS_ORIGIN` (variable, `hanakai-rb/site`): the docs site's address, for the proxy rule. A production build of the site fails when it is missing or is not an `https://` origin, because a wrong proxy target would break every `/api` URL.
- `API_DOCS_DISPATCH_TOKEN` (secret, release-machine): the token that starts a docs build after a gem release. Without it, release-machine skips that step with a warning.

**The dispatch token** is a fine-grained personal access token (GitHub: Settings → Developer settings → Fine-grained tokens):

- Resource owner: the owner of this repo
- Repository access: only this repo
- Repository permissions: "Actions: Read and write", and nothing more (GitHub adds "Metadata: Read")
- An expiry date that you will remember to renew

Do not give the token "Contents: write". That permission lets a token push code to this repo, and code on `main` deploys. With Actions only, a leaked token can start, re-run or cancel this repo's workflows, but it cannot change what they build. The workflow treats the two inputs as untrusted text: they only go into the run name and the deploy message.

To test a token: `GH_TOKEN=<token> gh workflow run build.yml --repo hanakai-rb/api-docs --ref main -f reason=gem-released -f detail=test` starts a build named "Build (gem-released test)".

## How to roll back

- **A bad docs deploy.** Netlify: the docs site → Deploys → choose the last good deploy → "Publish deploy". It is live at once. The next build publishes a new deploy again. To keep the old one, first disable the workflow (`gh workflow disable build.yml`), and enable it again when the fix is on `main`.
- **Take the docs off `hanakai.org`.** Remove the `/api/*` rule (in the site's `Content::GenerateRedirects`) and deploy the site. Then `/api/*` gets the main site's 404.
- **A bad site kit.** Publishing an earlier site deploy does not bring an earlier kit back, because the kit is on the `site-kit` branch. Revert the last commit on that branch: `git clone --branch site-kit https://github.com/hanakai-rb/site.git kit && cd kit && git revert --no-edit HEAD && git push origin site-kit`. Then start a docs build with the "Run workflow" button. Also fix the bad change on the site's `main`, because the next push that changes the kit commits a new kit on top.
- **A bad release-machine change.** Revert its docs build step. The release does not depend on it.

## Caching

The docs site's `_headers` (written by `Steps::WriteHostingFiles`) sets the cache rules:

- Hashed assets (`/api/assets/css/*`, `js/*`, `logos/*`): a year, immutable. A new build gives them new names.
- Fonts (`/api/assets/fonts/*`, names without a hash): a week.
- All other files (pages, search indexes, `sitemap.xml`, `site-kit.txt`): no rule, so Netlify's default applies, `public, max-age=0, must-revalidate`, with an ETag. A deploy shows at once.

The main site's own `_headers` do not apply to proxied responses, so each header for `/api/*` comes from this repo's `_headers`. Do not add a long `max-age` or `s-maxage` for HTML. The rules must not overlap, so there is no catch-all rule.

## Search engines

- On `hanakai.org`, `/robots.txt` is the main site's file. It lists `https://hanakai.org/api/sitemap.xml`.
- The docs site's own `robots.txt` (`Disallow: /`) is served only on its `*.netlify.app` address, so crawlers do not index that copy.
- Each page names its canonical URL on `hanakai.org`. `SITE_ORIGIN` changes the origin of canonical and sitemap URLs (default `https://hanakai.org`), for example for a staging host.

## Pinned versions to update from time to time

- The actions in `.github/workflows/` are pinned to commit SHAs. Update the SHA and its version comment together.
- The Netlify CLI is pinned in the "Install Netlify CLI" step (`netlify-cli@27.33.0`).
- Ruby is `4.0.10` in `mise.toml` and in the workflow. Change both together.
