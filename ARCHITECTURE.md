# Architecture

The API docs are a static site. `rake build` makes it from each gem's source, using YARD and the [site kit](#the-site-kit), a shared layout from hanakai.org. 

## The build

The Rakefile has four tasks, each calling a single class:

- `rake build` calls `APIDocs::Build`, which runs the build steps.
- `rake link_check` calls `Steps::CheckLinks`. It fails on any internal link in `build/` that has no target. CI runs it after every build.
- `rake clean` calls `Steps::Clean`, which removes `build/` and `tmp/`.
- `rake serve` calls `APIDocs::PreviewServer`, a local web server for `build/`. It is for previews only.

`APIDocs::Build` runs the steps in `lib/api_docs/steps/` in order. It gets the site kit, compiles the assets, renders the pages of each gem, and then writes the landing page, the host files and the search index. 

### Strict mode

Strict mode makes the build fail when any gem fails. Set `STRICT=1` to turn it on. CI does this, so a broken gem stops the deploy.

The build still builds every other gem first, so you see all failures at once. Without strict mode, a gem that fails is reported and skipped, and the build succeeds.

## Gem pages

The build makes the pages for each gem version in four steps:

1. `Catalog` gets the list of gems from the kit, and `VersionResolver` chooses the versions to build, using the rules in `config/catalog.yml`.
2. `Checkout` clones each repo at each built tag into `tmp/checkouts/`.
3. `Extractor` parses a checkout with YARD and returns a `Doc::Library` of plain data. Only the extractor uses YARD. All code after it, including the templates, uses the `Doc` values.
4. `RenderGems` writes the pages of each version into `build/api/<gem>/<minor>/`, and the version's overview into `build/api/<gem>/<minor>.html`.

Pages link across gems and across versions, so `RenderGems` does not write pages one gem at a time. First it indexes the newest pages of every gem (`PageIndex`). Then, for each gem, it extracts all versions before it writes any page (`Doc::VersionMap`).

`Manifest` records the pages of each version, for the landing page, the sitemap and the redirects.

## Pages and templates

Each kind of page (landing, gem overview, class or module, 404) is a Hanami View in `lib/api_docs/views/`, with a template in `templates/`. `Views::Context` gives every template the kit's header and footer, and the URLs of assets and pages.

The layout, `templates/layouts/app.html.erb`, puts the kit's header and footer around each page. All pages of a gem also use `templates/_gem_page.html.erb`, which matches the site's guide pages.

Principles for the UI:

- All markup should be in ERB templates, so a designer can change it without having to dive into Ruby.
- The design comes from the site kit. No file from the site is committed here, so a change to the site's design gets to the docs at the next build.

## The site kit

The site kit is a set of files that the hanakai.org site publishes for the docs to use: its layout, assets and data. This allows the docs to look like the site, and receive each change to the site's design at the next build.

The site's CI builds the kit and commits it to the `site-kit` branch of `hanakai-rb/site`, a standalone branch that holds only the kit's files. See ["Site kit"](https://github.com/hanakai-rb/site#site-kit) in the site's README for detail.

On each build, `FetchSiteKit` clones the branch and copies the kit into `tmp/site-kit/`. To use a kit from a local site checkout, see [The site kit](README.md#the-site-kit) in our README.

The site does not start a docs build when it publishes a new kit. Each build records the kit's commit in `/api/site-kit.txt`, with `WriteSiteKitCommit`. The site kit check, `.github/workflows/site-kit-check.yml`, compares that file with the head of the branch once a day, and starts a build when they differ.

The parts of the kit, and the code that uses each one:

- `header.html`, `footer.html` and `scripts.html`: the layout.
- `css/`: `assets/css/docs.css`.
- `js/`, `fonts/` and `logos/`: `CompileAssets`.
- `projects.yml`: `Catalog`.
- The names of the JS views in `js/`: `CheckDefoViews`.
- `guides.json`: `GuideLinks`, for the "See also" box and `CheckGuideLinks`.

## Links to the site's guides

The site's guides link to the API docs, and the kit's `guides.json` lists these links. `GuideLinks` reads that list and decides which guides show in the "See also" box of each API page.

`CheckGuideLinks` warns about each guide link to an API page that does not exist. It only warns, also in strict mode, because the problem is in the site's content.

## URLs and hosting

The site proxies `hanakai.org/api/*` to the docs site at the same path. So every URL starts with `/api`, and the build writes pages to `build/api/`. If you serve `build/` locally, you get the production paths. URLs do not end with a slash, as on the main site. `Urls` gives each URL and its file. The host files are at the root of `build/`. DEPLOY.md has the hosting and caching details.

## Search

There are two client-side searches. Both use one engine, `assets/js/search-core.js`.

- The sidebar searches the gem's own `search-index.json`.
- ⌘K searches the merged `/api/search-index.json`, which has only the newest version of each gem.

The merged index also has one entry for each gem, so a search for a gem's name finds the gem's overview page. `Steps::WriteSearchIndex` adds these entries.

Both indexes hold `Doc::SearchEntry` values. The JS reads their fields, and the `data-*` attributes in the search templates, by name. If you rename one, change the code that reads it too.

The ⌘K modal has the look of the site's own search modal. `templates/_global_search.html.erb` repeats the site modal's classes, and `assets/css/docs.css` repeats the styles of its input, highlights and tags.

The site's search covers the guides, and the docs' search does not. The modal's "Search the guides" link goes to the site with the typed text in the `search` URL parameter, and the site opens its search with that text. The kit's footer file also holds the site's search modal. `SiteKit#footer_html` leaves it out, because both modals would open on ⌘K.

## Tests

The tests do not use the network.

- `spec/fixtures/gems/fixture_gem/` is a small gem with an example of each extraction rule. The specs parse it with real YARD.
- `spec/fixtures/site_kit/` is a small site kit.
- View specs render the real templates and check the HTML.
