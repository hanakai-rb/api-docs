# Hanakai API docs

This is the API docs site for every gem in the [Hanakai] ecosystem. This README describes how to build, preview and deploy the docs. See [ARCHITECTURE.md](ARCHITECTURE.md) for how the code works.

[Hanakai]: https://hanakai.org

## Setup

This is a Ruby-only project. Tailwind runs through the `tailwindcss-ruby` gem, so you do not need Node.

```sh
bundle install
```

## Building

```sh
bundle exec rake build                               # build every gem into build/
GEMS=dry-types,hanami-router bundle exec rake build  # build only some gems
bundle exec rake link_check                          # fail on internal links with no page
bundle exec rake clean                               # remove build/ and tmp/
```

To fail the build when any gem fails, set `STRICT=1`. CI does this.

## Previewing

```sh
bundle exec rake serve   # then open http://localhost:9090/api
```

This serves `build/`. The paths are the same as in production. To use another port, set `PORT`.

Links to the site's own pages, such as `/learn`, give a 404, because the build is separate to the site. To make them work, also serve a static build of the site:

```sh
(cd ../site && bin/static-build)   # writes ../site/build/
SITE_BUILD_DIR=../site/build bundle exec rake serve
```

The site is then at `/` and the docs are at `/api`, as on hanakai.org.

## The site kit

The build gets the site's header, footer, CSS, JS and list of gems from the site kit. By default, it clones the kit from the [`site-kit` branch][kit-branch] of hanakai-rb/site.

[kit-branch]: https://github.com/hanakai-rb/site/tree/site-kit

To preview a change to the site's design, build the kit in a site checkout, and point `SITE_KIT_DIR` at it:

```sh
(cd ../site && bin/build-site-kit)   # writes ../site/tmp/site-kit/
SITE_KIT_DIR=../site/tmp/site-kit bundle exec rake build
```

To use a kit from another repo or branch, set `SITE_KIT_REPO` (a URL or a local path) and `SITE_KIT_BRANCH`.

The build log names the kit's commit. If the kit is missing or fails a check, the build stops with a message.

## Tests

The tests do not use the network or the real site kit.

```sh
bundle exec rspec
bundle exec standardrb
```

## Changing the design

The markup is in the ERB templates in `templates/`, and the docs' own CSS is in `assets/css/docs.css`. The rest of the design comes from the site kit, so change it in the site. See "Pages and templates" in [ARCHITECTURE.md](ARCHITECTURE.md#pages-and-templates).

## Links to the site's guides

The site's guides can link to API pages with "See also" lists. An API page shows a "See also" box with the guides that link to it. A page that no guide names has no box.

The build warns about each guide link to an API page that does not exist, with the URL of the guide page. Fix these in the site's guides.

## Search

The docs have two searches:

- The sidebar searches the current gem.
- ⌘K or `/` searches all gems, with docstring previews. It also finds a gem by its name.

`bin/search` runs the same ranking from the terminal, after a build:

```sh
bin/search "monads::result"               # search all gems
bin/search --gem=rom-sql call             # as if searching from a rom-sql page
bin/search --sidebar=hanami-view scope    # one gem, sidebar mode
bin/search                                # interactive mode
```

## URLs

Every page is under `/api`, because the main site sends `hanakai.org/api/*` to this site.

- `/api`: the landing page, with gems grouped by family
- `/api/<gem>/<minor>`: a gem's overview, for example `/api/dry-types/1.9`
- `/api/<gem>/<minor>/<path>`: a class or module, for example `/api/dry-types/1.9/dry/types` for `Dry::Types`
- `/api/<gem>` and `/api/<gem>/latest/…`: redirect to the newest version
- `/api/<gem>/<minor>/…` for a minor that is not built: redirects to the nearest built minor
- `/api/search-index.json` and `/api/sitemap.xml`: the search index and sitemap for all gems

URLs do not end with a slash, as on the main site. A page's file is its URL with `.html` added, so the landing page is `build/api.html` and an overview is `build/api/dry-types/1.9.html`. Netlify serves each file at its URL without `.html`. A URL with a trailing slash gets a 301 redirect to the URL without one. The path of a class or module page is lowercase, because Netlify redirects a URL with upper-case letters to the same URL in lowercase.

`config/catalog.yml` sets which minors of each gem are built.

## Deployment

CI (`.github/workflows/build.yml`) lints, tests, builds in strict mode and checks the links. On `main`, it deploys `build/` to Netlify. It runs after a push, every week, and when the site publishes a new kit or a gem is released. A pull request only builds.

[DEPLOY.md](DEPLOY.md) has the setup steps, secrets and hosting details.

## Not yet included

- Full-text search of prose (Pagefind). The two symbol searches cover API lookup.
- An `edge` build from each gem's main branch.
- Guide links to methods. The site's guides can link to a class or module page, but not to a method yet. This is work on the site's side.
